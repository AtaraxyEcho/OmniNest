package com.omninest.modules.reader.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.error.StackSummaries;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.reader.domain.ReaderItemSource;
import com.omninest.modules.reader.domain.ReaderSourceStatus;
import com.omninest.modules.reader.event.ComicParseTaskEvent;
import com.omninest.modules.reader.repository.ReaderItemSourceRepository;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import com.omninest.modules.task.service.TaskRecordService;
import java.util.Map;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * 漫画解析任务用例服务，负责解析状态机与统一任务状态回写。
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class ComicParseTaskService {

    private static final String PARSE_ERROR_CODE = "PARSE_ERROR";

    private final ReaderComicManifestService comicManifestService;
    private final ReaderItemSourceRepository sourceRepository;
    private final TaskRecordService taskRecordService;
    private final FileLifecycleGuard fileLifecycleGuard;
    private final TaskHeartbeatRunner taskHeartbeatRunner;
    private final ReaderScrapeService readerScrapeService;

    @Autowired
    public ComicParseTaskService(
            ReaderComicManifestService comicManifestService,
            ReaderItemSourceRepository sourceRepository,
            TaskRecordService taskRecordService,
            FileLifecycleGuard fileLifecycleGuard,
            TaskHeartbeatRunner taskHeartbeatRunner,
            ReaderScrapeService readerScrapeService
    ) {
        this.comicManifestService = comicManifestService;
        this.sourceRepository = sourceRepository;
        this.taskRecordService = taskRecordService;
        this.fileLifecycleGuard = fileLifecycleGuard;
        this.taskHeartbeatRunner = taskHeartbeatRunner;
        this.readerScrapeService = readerScrapeService;
    }

    /** 兼容既有单测的五参构造。 */
    ComicParseTaskService(
            ReaderComicManifestService comicManifestService,
            ReaderItemSourceRepository sourceRepository,
            TaskRecordService taskRecordService,
            FileLifecycleGuard fileLifecycleGuard,
            TaskHeartbeatRunner taskHeartbeatRunner
    ) {
        this(comicManifestService, sourceRepository, taskRecordService, fileLifecycleGuard, taskHeartbeatRunner, null);
    }

    /** 兼容旧单测的四参构造。 */
    ComicParseTaskService(
            ReaderComicManifestService comicManifestService,
            ReaderItemSourceRepository sourceRepository,
            TaskRecordService taskRecordService,
            FileLifecycleGuard fileLifecycleGuard
    ) {
        this(comicManifestService, sourceRepository, taskRecordService, fileLifecycleGuard, null, null);
    }

    /**
     * 执行漫画解析任务。
     *
     * @param event 解析任务事件
     */
    public void process(ComicParseTaskEvent event) {
        log.info("开始执行漫画解析任务: itemId={}, sourceId={}, fileFormat={}, isRetry={}",
                event.itemId(), event.sourceId(), event.fileFormat(), event.isRetry());
        if (!claimTask(event)) {
            log.debug("漫画解析任务未被领取，跳过重复消息: taskId={}", event.taskId());
            return;
        }
        if (!fileLifecycleGuard.isOwnedProcessable(event.ownerUserId(), event.fileNodeId())) {
            log.info("漫画来源文件已删除或正在永久删除，取消解析任务: taskId={}, fileNodeId={}",
                    event.taskId(), event.fileNodeId());
            markSourceUnprocessable(event);
            markCancelled(event);
            return;
        }
        ReaderItemSource source = sourceRepository.findById(event.sourceId()).orElse(null);
        if (source == null) {
            log.warn("漫画来源不存在，跳过解析任务: sourceId={}", event.sourceId());
            markTaskFailed(event, "漫画来源不存在", null);
            return;
        }
        if (source.getStatus() == ReaderSourceStatus.READY) {
            log.info("漫画来源已就绪，跳过重复解析: sourceId={}", event.sourceId());
            comicManifestService.refreshItemImportStatus(event.itemId());
            markCompleted(event, "漫画来源已就绪");
            return;
        }

        try (TaskHeartbeatRunner.Heartbeat ignored = startHeartbeat(event.taskId())) {
            comicManifestService.parseExistingSource(
                    event.itemId(),
                    event.sourceId(),
                    progress -> updateProgress(event, progress)
            );
            if (taskRecordService.isCancelled(event.taskId())) {
                throw new ReaderImportCancelledException();
            }
            fileLifecycleGuard.requireOwnedWritable(event.ownerUserId(), event.fileNodeId());
            // CBZ/ZIP 无图片时解析层只把来源置为 FAILED 并正常返回；
            // 任务必须跟随来源状态失败，否则 sys_tasks 报成功而作品停在"未找到可阅读图片"。
            ReaderItemSource refreshed = sourceRepository.findById(event.sourceId()).orElse(null);
            if (refreshed != null && refreshed.getStatus() == ReaderSourceStatus.FAILED) {
                String message = refreshed.getErrorMessage() == null || refreshed.getErrorMessage().isBlank()
                        ? "漫画解析失败"
                        : refreshed.getErrorMessage();
                log.warn("漫画解析未产出可阅读页面: itemId={}, sourceId={}, error={}",
                        event.itemId(), event.sourceId(), message);
                markTaskFailed(event, message, null);
                return;
            }
            log.info("漫画解析完成: itemId={}, sourceId={}", event.itemId(), event.sourceId());
            markCompleted(event, "漫画解析完成");
            if (readerScrapeService != null) {
                try {
                    readerScrapeService.enqueueAutoScrapeIfNeeded(event.ownerUserId(), event.itemId());
                } catch (RuntimeException scrapeEx) {
                    log.debug("漫画解析完成后自动排队在线刮削失败（忽略，不影响解析）: itemId={}, errorType={}",
                            event.itemId(), scrapeEx.getClass().getSimpleName());
                }
            }
        } catch (ReaderImportCancelledException exception) {
            markSourceCancelled(event);
            markCancelled(event);
            log.info("漫画解析任务已按用户请求中断: taskId={}, sourceId={}", event.taskId(), event.sourceId());
        } catch (BusinessException exception) {
            if (isLifecycleCancellation(exception)) {
                log.info("漫画来源文件在解析期间进入永久删除流程，取消任务: taskId={}, fileNodeId={}",
                        event.taskId(), event.fileNodeId());
                markSourceUnprocessable(event);
                markCancelled(event);
                return;
            }
            log.warn("漫画解析业务失败: itemId={}, sourceId={}, error={}",
                    event.itemId(), event.sourceId(), exception.getMessage(), exception);
            markBusinessFailure(event, exception);
        }
    }

    /**
     * 独立提交解析进度，避免长事务结束前前端始终只能看到初始进度。
     */
    private void updateProgress(ComicParseTaskEvent event, int progress) {
        try {
            if (taskRecordService.isCancelled(event.taskId())) {
                throw new ReaderImportCancelledException();
            }
            taskRecordService.updateProgressImmediately(event.taskId(), progress);
        } catch (BusinessException exception) {
            if (ErrorCode.TASK_NOT_FOUND.equals(exception.errorCode())) {
                log.debug("漫画解析任务记录不存在，跳过进度回写: taskId={}", event.taskId());
                return;
            }
            throw exception;
        }
    }

    /**
     * 回写来源与任务的业务失败状态。回写异常继续向上抛出，由消息消费者进入死信队列。
     */
    private void markBusinessFailure(ComicParseTaskEvent event, BusinessException exception) {
        ReaderItemSource failedSource = sourceRepository.findById(event.sourceId()).orElse(null);
        if (failedSource != null && failedSource.getStatus() != ReaderSourceStatus.READY) {
            failedSource.setStatus(ReaderSourceStatus.FAILED);
            failedSource.setErrorCode(PARSE_ERROR_CODE);
            failedSource.setErrorMessage(exception.getMessage());
            sourceRepository.save(failedSource);
        }
        comicManifestService.refreshItemImportStatus(event.itemId());
        markTaskFailed(event, exception.getMessage(), StackSummaries.summarize(exception));
    }

    private boolean claimTask(ComicParseTaskEvent event) {
        try {
            return taskRecordService.claimForExecution(event.taskId(), "PARSING_SOURCE");
        } catch (BusinessException exception) {
            if (ErrorCode.TASK_NOT_FOUND.equals(exception.errorCode())) {
                log.debug("漫画解析任务记录不存在，按历史消息继续处理: taskId={}", event.taskId());
                return true;
            }
            throw exception;
        }
    }

    /**
     * 标记统一任务完成，兼容历史消息没有任务记录的情况。
     */
    private void markCompleted(ComicParseTaskEvent event, String message) {
        try {
            taskRecordService.markCompleted(event.taskId(), Map.of(
                    "itemId", event.itemId().toString(),
                    "sourceId", event.sourceId().toString(),
                    "message", message
            ));
        } catch (BusinessException exception) {
            if (ErrorCode.TASK_NOT_FOUND.equals(exception.errorCode())) {
                log.debug("漫画解析任务记录不存在，跳过完成回写: taskId={}", event.taskId());
                return;
            }
            throw exception;
        }
    }

    /**
     * 标记统一任务失败，兼容历史消息没有任务记录的情况。
     */
    private void markTaskFailed(ComicParseTaskEvent event, String errorMessage, String stackSummary) {
        try {
            taskRecordService.markFailed(event.taskId(), errorMessage, stackSummary);
        } catch (BusinessException exception) {
            if (ErrorCode.TASK_NOT_FOUND.equals(exception.errorCode())) {
                log.debug("漫画解析任务记录不存在，跳过失败回写: taskId={}", event.taskId());
                return;
            }
            throw exception;
        }
    }

    private void markCancelled(ComicParseTaskEvent event) {
        try {
            taskRecordService.markCancelled(event.taskId());
        } catch (BusinessException exception) {
            if (ErrorCode.TASK_NOT_FOUND.equals(exception.errorCode())) {
                log.debug("漫画解析任务记录不存在，跳过取消回写: taskId={}", event.taskId());
                return;
            }
            throw exception;
        }
    }

    private void markSourceCancelled(ComicParseTaskEvent event) {
        ReaderItemSource source = sourceRepository.findById(event.sourceId()).orElse(null);
        // 已经 READY 的来源不得被陈旧或被取消的并发任务覆写回 FAILED。
        if (source != null && source.getStatus() != ReaderSourceStatus.READY) {
            source.setStatus(ReaderSourceStatus.FAILED);
            source.setErrorCode("IMPORT_CANCELLED");
            source.setErrorMessage("用户已取消导入");
            sourceRepository.save(source);
        }
        comicManifestService.refreshItemImportStatus(event.itemId());
    }

    /**
     * 源文件已删除或正在永久删除时把来源标记成不可处理。
     *
     * <p>只取消任务不回写业务状态，条目会永远停在 PARSING：这条路径没有用户可点的取消入口，
     * 也没有重试按钮能认出它是死的。
     */
    private void markSourceUnprocessable(ComicParseTaskEvent event) {
        ReaderItemSource source = sourceRepository.findById(event.sourceId()).orElse(null);
        if (source != null && source.getStatus() != ReaderSourceStatus.READY) {
            source.setStatus(ReaderSourceStatus.FAILED);
            source.setErrorCode("FILE_NOT_PROCESSABLE");
            source.setErrorMessage("来源文件已删除或正在永久删除");
            sourceRepository.save(source);
        }
        comicManifestService.refreshItemImportStatus(event.itemId());
    }

    private TaskHeartbeatRunner.Heartbeat startHeartbeat(UUID taskId) {
        if (taskHeartbeatRunner == null || taskId == null) {
            return null;
        }
        return taskHeartbeatRunner.start(taskId);
    }

    private boolean isLifecycleCancellation(BusinessException exception) {
        return ErrorCode.FILE_LIFECYCLE_CONFLICT.equals(exception.errorCode())
                || ErrorCode.FILE_NOT_FOUND.equals(exception.errorCode());
    }
}
