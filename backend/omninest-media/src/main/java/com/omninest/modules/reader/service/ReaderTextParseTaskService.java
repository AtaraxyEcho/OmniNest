package com.omninest.modules.reader.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.reader.event.ReaderParseTaskEvent;
import com.omninest.modules.reader.service.ReaderTextParser.ParsedTextBook;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.common.util.ThrowableDescriber;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * 文本书籍解析任务用例服务。
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class ReaderTextParseTaskService {

    private final ReaderTextParser textParser;
    private final ReaderTextManifestService manifestService;
    private final ReaderTxtChapterTextService chapterTextService;
    private final TaskRecordService taskRecordService;
    private final FileLifecycleGuard fileLifecycleGuard;
    private final TaskHeartbeatRunner taskHeartbeatRunner;
    private final ReaderScrapeService readerScrapeService;

    @Autowired
    public ReaderTextParseTaskService(
            ReaderTextParser textParser,
            ReaderTextManifestService manifestService,
            ReaderTxtChapterTextService chapterTextService,
            TaskRecordService taskRecordService,
            FileLifecycleGuard fileLifecycleGuard,
            TaskHeartbeatRunner taskHeartbeatRunner,
            ReaderScrapeService readerScrapeService
    ) {
        this.textParser = textParser;
        this.manifestService = manifestService;
        this.chapterTextService = chapterTextService;
        this.taskRecordService = taskRecordService;
        this.fileLifecycleGuard = fileLifecycleGuard;
        this.taskHeartbeatRunner = taskHeartbeatRunner;
        this.readerScrapeService = readerScrapeService;
    }

    /** 兼容旧单测的六参构造。 */
    ReaderTextParseTaskService(
            ReaderTextParser textParser,
            ReaderTextManifestService manifestService,
            ReaderTxtChapterTextService chapterTextService,
            TaskRecordService taskRecordService,
            FileLifecycleGuard fileLifecycleGuard,
            TaskHeartbeatRunner taskHeartbeatRunner
    ) {
        this(textParser, manifestService, chapterTextService, taskRecordService, fileLifecycleGuard,
                taskHeartbeatRunner, null);
    }

    /** 兼容旧单测的五参构造。 */
    ReaderTextParseTaskService(
            ReaderTextParser textParser,
            ReaderTextManifestService manifestService,
            ReaderTxtChapterTextService chapterTextService,
            TaskRecordService taskRecordService,
            FileLifecycleGuard fileLifecycleGuard
    ) {
        this(textParser, manifestService, chapterTextService, taskRecordService, fileLifecycleGuard, null, null);
    }

    /**
     * 执行文本书籍解析任务。
     *
     * @param event 解析任务消息
     */
    public void process(ReaderParseTaskEvent event) {
        if (!taskRecordService.claimForExecution(event.taskId(), "PARSING_METADATA")) {
            log.debug("文本书籍解析任务未被领取，跳过重复消息: taskId={}", event.taskId());
            return;
        }
        if (!fileLifecycleGuard.isOwnedProcessable(event.ownerUserId(), event.fileNodeId())) {
            // 源文件已经没了：不回写条目状态的话，列表里会永远显示"解析中"，而任务早已取消。
            manifestService.markFailed(event.itemId(), "FILE_NOT_PROCESSABLE", "阅读源文件已删除或不可处理");
            taskRecordService.markCancelled(event.taskId());
            return;
        }
        try (TaskHeartbeatRunner.Heartbeat ignored = startHeartbeat(event.taskId())) {
            ParsedTextBook parsedBook = textParser.parse(
                    event.fileNodeId(),
                    event.fileFormat(),
                    progress -> updateProgress(event, progress)
            );
            if (taskRecordService.isCancelled(event.taskId())) {
                throw new ReaderImportCancelledException();
            }
            fileLifecycleGuard.requireOwnedWritable(event.ownerUserId(), event.fileNodeId());
            boolean preRenderedFormat = "MD".equalsIgnoreCase(event.fileFormat())
                    || "MOBI".equalsIgnoreCase(event.fileFormat())
                    || "AZW3".equalsIgnoreCase(event.fileFormat());
            // MD/MOBI/AZW3 依赖服务端派生 HTML 章节，必须待 materializePreRendered 落盘完毕后再切 READY，
            // 否则前端轮询看到 READY 立即打开会因章节派生节点尚未就绪返回 404。
            List<UUID> obsoleteChapterAssetIds = manifestService.replaceManifest(
                    event.itemId(), parsedBook, !preRenderedFormat);
            if ("TXT".equalsIgnoreCase(event.fileFormat())) {
                chapterTextService.materialize(
                        event.itemId(),
                        event.fileNodeId(),
                        obsoleteChapterAssetIds,
                        progress -> updateProgress(event, progress)
                );
            } else if (preRenderedFormat) {
                chapterTextService.materializePreRendered(
                        event.itemId(),
                        parsedBook,
                        obsoleteChapterAssetIds,
                        progress -> updateProgress(event, progress)
                );
                manifestService.markReadyAfterMaterialization(event.itemId());
            }
            taskRecordService.markCompleted(event.taskId(), Map.of(
                    "itemId", event.itemId().toString(),
                    "chapterCount", parsedBook.chapters().size(),
                    "message", "文本书籍解析完成"
            ));
            if (readerScrapeService != null) {
                try {
                    readerScrapeService.enqueueAutoScrapeIfNeeded(event.ownerUserId(), event.itemId());
                } catch (RuntimeException scrapeEx) {
                    log.debug("自动排队在线刮削失败（忽略，不影响文本解析）: itemId={}, err={}",
                            event.itemId(), scrapeEx.getMessage());
                }
            }
            log.info("文本书籍解析完成: taskId={}, itemId={}, chapterCount={}",
                    event.taskId(), event.itemId(), parsedBook.chapters().size());
        } catch (ReaderImportCancelledException exception) {
            manifestService.markFailed(event.itemId(), "IMPORT_CANCELLED", "用户已取消导入");
            taskRecordService.markCancelled(event.taskId());
            log.info("文本书籍解析任务已按用户请求中断: taskId={}, itemId={}", event.taskId(), event.itemId());
        } catch (BusinessException exception) {
            if (isLifecycleCancellation(exception)) {
                manifestService.markFailed(event.itemId(), "FILE_NOT_PROCESSABLE", "阅读源文件已删除或不可处理");
                taskRecordService.markCancelled(event.taskId());
                return;
            }
            manifestService.markFailed(event.itemId(), exception.errorCode().name(), exception.getMessage());
            taskRecordService.markFailed(event.taskId(), exception.getMessage(), ThrowableDescriber.describe(exception));
            log.warn("文本书籍解析业务失败: taskId={}, itemId={}, errorCode={}",
                    event.taskId(), event.itemId(), exception.errorCode().getCode());
        }
    }

    private void updateProgress(ReaderParseTaskEvent event, int progress) {
        if (taskRecordService.isCancelled(event.taskId())) {
            throw new ReaderImportCancelledException();
        }
        taskRecordService.updateProgressImmediately(event.taskId(), progress);
    }

    private boolean isLifecycleCancellation(BusinessException exception) {
        return ErrorCode.FILE_LIFECYCLE_CONFLICT.equals(exception.errorCode())
                || ErrorCode.FILE_NOT_FOUND.equals(exception.errorCode());
    }

    private TaskHeartbeatRunner.Heartbeat startHeartbeat(UUID taskId) {
        if (taskHeartbeatRunner == null || taskId == null) {
            return null;
        }
        return taskHeartbeatRunner.start(taskId);
    }
}
