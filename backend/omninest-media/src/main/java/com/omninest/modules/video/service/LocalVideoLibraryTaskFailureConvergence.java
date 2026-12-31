package com.omninest.modules.video.service;

import com.omninest.common.task.DomainTaskFailureConvergence;
import com.omninest.modules.task.domain.TaskRecord;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.modules.video.domain.MediaScanRun;
import com.omninest.modules.video.domain.VideoLibrarySource;
import com.omninest.modules.video.repository.MediaScanRunRepository;
import com.omninest.modules.video.repository.VideoLibrarySourceRepository;
import java.time.Instant;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 本地影视库发现/入库任务进入死信或心跳超时终态时，将扫描运行记录与来源状态收敛为 FAILED。
 *
 * <p>Worker 崩溃进 DLQ 后若仅更新 {@code sys_tasks}，{@code media_scan_runs} 与
 * {@code video_library_sources} 会永久停留在 {@code DISCOVERING/APPLYING/QUEUED}，
 * 阻塞管理员重新扫描或修改来源。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class LocalVideoLibraryTaskFailureConvergence implements DomainTaskFailureConvergence {

    private static final String TASK_TYPE_DISCOVERY = "LOCAL_VIDEO_LIBRARY_DISCOVERY";
    private static final String TASK_TYPE_APPLY = "LOCAL_VIDEO_LIBRARY_APPLY";
    private static final Set<String> TERMINAL_RUN_STATUSES = Set.of(
            "COMPLETED", "READY", "PARTIAL", "FAILED", "CANCELLED"
    );
    private static final Set<String> ACTIVE_SOURCE_STATUSES = Set.of(
            "QUEUED", "DISCOVERING", "SCANNING", "APPLYING"
    );

    private final TaskRecordService taskRecordService;
    private final MediaScanRunRepository runRepository;
    private final VideoLibrarySourceRepository sourceRepository;

    @Override
    public boolean supports(String taskType) {
        return TASK_TYPE_DISCOVERY.equals(taskType) || TASK_TYPE_APPLY.equals(taskType);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void converge(UUID taskId, String reason) {
        UUID runId = resolveRunId(taskId);
        if (runId == null) {
            return;
        }
        MediaScanRun run = runRepository.findById(runId).orElse(null);
        if (run == null || isTerminalRun(run.getStatus())) {
            return;
        }
        String errorCode = truncate(reason == null ? "TASK_FAILED" : reason, 80);
        // 保留原有 phase（DISCOVERY/APPLY），chk_media_scan_runs_phase 约束仅允许这两种值。
        run.setStatus("FAILED");
        run.setFinishedAt(Instant.now());
        runRepository.save(run);

        if (run.getLibrarySourceId() != null) {
            sourceRepository.findById(run.getLibrarySourceId())
                    .filter(source -> isActiveSourceStatus(source.getScanStatus()))
                    .ifPresent(source -> {
                        source.setScanStatus("FAILED");
                        source.setLastErrorCode(errorCode);
                        sourceRepository.save(source);
                    });
        }
        log.warn("本地媒体库任务已收敛为失败终态: taskId={}, runId={}", taskId, runId);
    }

    private UUID resolveRunId(UUID taskId) {
        TaskRecord record = taskRecordService.findTaskRecord(taskId).orElse(null);
        if (record != null && record.getResourceId() != null
                && runRepository.findById(record.getResourceId()).isPresent()) {
            return record.getResourceId();
        }
        Map<String, Object> payload = taskRecordService.taskPayload(taskId);
        Object rawRunId = payload != null
                ? (payload.get("scanRunId") != null ? payload.get("scanRunId") : payload.get("runId"))
                : null;
        if (rawRunId != null) {
            try {
                return UUID.fromString(rawRunId.toString());
            } catch (IllegalArgumentException ignored) {
                return null;
            }
        }
        return null;
    }

    private boolean isTerminalRun(String status) {
        return status != null && TERMINAL_RUN_STATUSES.contains(status.toUpperCase(Locale.ROOT));
    }

    private boolean isActiveSourceStatus(String status) {
        return status != null && ACTIVE_SOURCE_STATUSES.contains(status.toUpperCase(Locale.ROOT));
    }

    private String truncate(String message, int maxLength) {
        return message.length() <= maxLength
                ? message
                : message.substring(0, maxLength);
    }
}
