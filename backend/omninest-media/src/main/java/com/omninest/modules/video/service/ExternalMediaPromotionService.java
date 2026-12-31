package com.omninest.modules.video.service;

import com.omninest.common.concurrency.DistributedLock;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.messaging.QueueNames;
import com.omninest.common.security.Permissions;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.file.service.FileExternalPromotionService;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.task.domain.TaskRecord;
import com.omninest.modules.task.domain.TaskStatus;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.modules.video.domain.MediaVideoItem;
import com.omninest.modules.video.dto.MovieDtos.ScrapeTaskDto;
import com.omninest.modules.video.event.ExternalMediaPromotionRequestedEvent;
import java.time.Duration;
import java.util.Collection;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 外部引用影视条目复制到 OmniNest 受管存储（原地晋升 / 另存个人网盘）编排与执行服务。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ExternalMediaPromotionService {

    public static final String TASK_TYPE = "EXTERNAL_MEDIA_PROMOTE";
    public static final String MODE_IN_PLACE = "IN_PLACE";
    public static final String MODE_PERSONAL_COPY = "PERSONAL_COPY";

    private static final Duration PROMOTION_LOCK_TTL = Duration.ofHours(6);
    private static final Set<String> ACTIVE_STATUSES = Set.of(
            TaskStatus.QUEUED.getValue(),
            TaskStatus.RETRY_WAIT.getValue(),
            TaskStatus.RUNNING.getValue()
    );

    private final MediaContentAccessService mediaContentAccessService;
    private final MediaLibraryAccessService mediaLibraryAccessService;
    private final FileExternalPromotionService fileExternalPromotionService;
    private final TaskRecordService taskRecordService;
    private final TaskDispatchService taskDispatchService;
    private final TaskHeartbeatRunner taskHeartbeatRunner;
    private final DistributedLock distributedLock;
    private final MediaSyncEventService syncEventService;
    private final PlatformTransactionManager transactionManager;

    /**
     * 创建外部影视复制到 OmniNest 的后台任务（落 Outbox 保证任务不丢失）。
     *
     * @param requesterUserId 请求用户 ID
     * @param videoItemId 视频条目 ID
     * @param requestedMode 请求模式（可为空：管理员默认原地晋升，普通成员默认另存个人网盘）
     * @return 任务回执
     */
    @Transactional(rollbackFor = Exception.class)
    public ScrapeTaskDto requestPromotion(
            UUID requesterUserId,
            UUID videoItemId,
            String requestedMode,
            Collection<String> grantedAuthorities
    ) {
        MediaVideoItem item = mediaContentAccessService.requireReadableVideo(requesterUserId, videoItemId);
        if (!mediaContentAccessService.isExternalReferenceVideo(item)) {
            throw new BusinessException(ErrorCode.CONFLICT, "该影片已位于 OmniNest 本地或受管存储中");
        }
        String effectiveMode = resolveEffectiveMode(requesterUserId, item, requestedMode);
        if (MODE_PERSONAL_COPY.equals(effectiveMode)) {
            if (grantedAuthorities == null || !grantedAuthorities.contains(Permissions.FILE_WRITE)) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "缺少个人网盘写入权限（file:write），无法另存到个人网盘");
            }
            // 非本地媒体库共享视频另存个人网盘等价于下载原片，必须校验 CAN_DOWNLOAD。
            mediaContentAccessService.requireDownloadableVideo(requesterUserId, item);
        }
        TaskRecord active = taskRecordService.findActiveResourceTask(
                        requesterUserId,
                        TASK_TYPE,
                        "FILE_NODE",
                        item.getFileNodeId(),
                        ACTIVE_STATUSES
                )
                .orElse(null);
        if (active != null) {
            return new ScrapeTaskDto(active.getId(), active.getStatus(), "该影片的复制任务已在执行队列中");
        }
        UUID taskId = UUID.randomUUID();
        taskRecordService.createQueuedTask(
                taskId,
                requesterUserId,
                TASK_TYPE,
                QueueNames.EXTERNAL_MEDIA_PROMOTE_ROUTING_KEY,
                "QUEUED",
                "FILE_NODE",
                item.getFileNodeId(),
                Map.of(
                        "videoItemId", videoItemId.toString(),
                        "requesterUserId", requesterUserId.toString(),
                        "mode", effectiveMode
                )
        );
        taskDispatchService.enqueue(
                taskId,
                QueueNames.TASK_EXCHANGE,
                QueueNames.EXTERNAL_MEDIA_PROMOTE_ROUTING_KEY,
                new ExternalMediaPromotionRequestedEvent(taskId, videoItemId, requesterUserId, effectiveMode)
        );
        String msg = MODE_IN_PLACE.equals(effectiveMode)
                ? "已加入复制到 OmniNest 受管存储队列"
                : "已加入另存到个人网盘队列";
        return new ScrapeTaskDto(taskId, TaskStatus.QUEUED.getValue(), msg);
    }

    /**
     * 兼容不传权限集合的调用重载。
     */
    @Transactional(rollbackFor = Exception.class)
    public ScrapeTaskDto requestPromotion(UUID requesterUserId, UUID videoItemId, String requestedMode) {
        return requestPromotion(requesterUserId, videoItemId, requestedMode, Set.of(Permissions.FILE_WRITE));
    }

    /**
     * Worker 消费执行外部视频复制任务；先抢锁再认领执行，防止锁冲突把任务孤儿化为 RUNNING。
     *
     * @param event 晋升任务事件
     */
    public void executePromotion(ExternalMediaPromotionRequestedEvent event) {
        String lockKey = MODE_PERSONAL_COPY.equals(event.mode())
                ? "lock:external-promote:" + event.videoItemId() + ":PERSONAL_COPY:" + event.requesterUserId()
                : "lock:external-promote:" + event.videoItemId() + ":IN_PLACE";
        String lockToken = distributedLock.newToken();
        if (!distributedLock.tryLock(lockKey, lockToken, PROMOTION_LOCK_TTL)) {
            taskRecordService.markFailed(event.taskId(), "该影片已有正在执行的复制任务");
            return;
        }
        try {
            if (!taskRecordService.claimForExecution(event.taskId(), "PROMOTING")) {
                return;
            }
            try (TaskHeartbeatRunner.Heartbeat ignored = taskHeartbeatRunner.start(event.taskId())) {
                MediaVideoItem item = mediaContentAccessService.requireReadableVideo(
                        event.requesterUserId(), event.videoItemId());
                FileExternalPromotionService.PromotionResult result;
                if (MODE_IN_PLACE.equals(event.mode())) {
                    result = fileExternalPromotionService.promoteInPlace(
                            event.taskId(),
                            item.getOwnerUserId(),
                            item.getFileNodeId(),
                            percent -> taskRecordService.updateExecution(event.taskId(), "PROMOTING", percent)
                    );
                } else {
                    mediaContentAccessService.requireDownloadableVideo(event.requesterUserId(), item);
                    result = fileExternalPromotionService.copyToPersonalDrive(
                            event.taskId(),
                            event.requesterUserId(),
                            item.getFileNodeId(),
                            percent -> taskRecordService.updateExecution(event.taskId(), "PROMOTING", percent)
                    );
                }
                taskRecordService.markCompleted(event.taskId(), Map.of(
                        "fileNodeId", result.fileNodeId().toString(),
                        "sizeBytes", result.sizeBytes(),
                        "mode", result.mode()
                ));
                if (MODE_IN_PLACE.equals(result.mode())) {
                    // SyncEventService 要求在显式事务中落库（Propagation.MANDATORY），独立 catch
                    // 防止任务已完成之后因同步事件写入抖动被误判失败或进入重试队列。
                    try {
                        TransactionTemplate syncTx = new TransactionTemplate(transactionManager);
                        syncTx.executeWithoutResult(status -> syncEventService.record(
                                item.getOwnerUserId(),
                                SyncScope.VIDEO,
                                "VIDEO_ITEM",
                                item.getId().toString(),
                                SyncAction.UPDATED,
                                item.getVersion(),
                                Map.of("promoted", true)
                        ));
                    } catch (RuntimeException syncEx) {
                        log.warn("外部视频晋升完成后记录同步事件失败（不影响已完成任务）: videoItemId={}, message={}",
                                event.videoItemId(), syncEx.getMessage());
                    }
                }
                log.info("外部视频复制完成: videoItemId={}, mode={}, targetFileNodeId={}, sizeBytes={}",
                        event.videoItemId(), result.mode(), result.fileNodeId(), result.sizeBytes());
            }
            // 不在此处提前 markFailed：异常抛给 ExternalMediaPromotionConsumer 后由
            // TaskFailureRetryService 原子裁决重试或死信；提前置终态会彻底废掉瞬态重试。
        } finally {
            distributedLock.unlock(lockKey, lockToken);
        }
    }

    private String resolveEffectiveMode(UUID requesterUserId, MediaVideoItem item, String requestedMode) {
        boolean canManage = canManageLibraryItem(requesterUserId, item);
        if (requestedMode == null || requestedMode.isBlank()) {
            return canManage ? MODE_IN_PLACE : MODE_PERSONAL_COPY;
        }
        String normalized = requestedMode.trim().toUpperCase(Locale.ROOT);
        if (MODE_IN_PLACE.equals(normalized)) {
            if (!canManage) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "仅媒体库管理员可执行原地晋升，普通成员请使用另存到个人网盘");
            }
            return MODE_IN_PLACE;
        }
        if (MODE_PERSONAL_COPY.equals(normalized)) {
            return MODE_PERSONAL_COPY;
        }
        throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的复制模式: " + requestedMode);
    }

    private boolean canManageLibraryItem(UUID requesterUserId, MediaVideoItem item) {
        if (item.getLibrarySourceId() == null) {
            return requesterUserId.equals(item.getOwnerUserId());
        }
        try {
            mediaLibraryAccessService.requireManage(requesterUserId, item.getLibrarySourceId());
            return true;
        } catch (BusinessException exception) {
            return false;
        }
    }
}
