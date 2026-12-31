package com.omninest.modules.photos.service;

import com.omninest.common.concurrency.DistributedLock;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import com.omninest.modules.photos.repository.GeocodeBackfillRow;
import com.omninest.modules.photos.repository.PhotoItemRepository;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import com.omninest.modules.task.service.TaskRecordService;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 存量照片位置回填执行服务（Worker 侧）。
 *
 * <p>以 (created_at, id) keyset 游标分批扫描"有坐标、无地名"的照片；游标与计数器
 * 保存在 sys_tasks.result，与照片更新同事务提交，失败重试后从游标续跑。
 * 写入使用条件更新（仅当照片仍无 city），绝不覆盖用户已有地点。
 * 全局并发由任务去重 + DistributedLock 双重保证，任意时刻至多一个回填在执行。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class PhotoGeoBackfillService {

    /** 执行阶段名。 */
    public static final String PHASE_BACKFILLING = "BACKFILLING";

    private static final String LOCK_KEY = "omninest:photo-geo:backfill";
    private static final Duration LOCK_TTL = Duration.ofHours(2);
    private static final int DEFAULT_BATCH_SIZE = 200;
    private static final int MAX_BATCH_SIZE = 1000;
    private static final String KEY_CURSOR = "cursor";
    private static final String KEY_CURSOR_CREATED_AT = "createdAt";
    private static final String KEY_CURSOR_ID = "id";
    private static final String KEY_UPDATED = "updated";
    private static final String KEY_SKIPPED_EXISTING = "skippedExisting";
    private static final String KEY_SKIPPED_DISTANCE = "skippedDistance";
    private static final String KEY_FAILED = "failed";
    private static final String KEY_PROCESSED = "processed";
    private static final String KEY_TOTAL = "total";

    private final PhotoItemRepository photoItemRepository;
    private final PhotoGeoService photoGeoService;
    private final TaskRecordService taskRecordService;
    private final GeoCityIndex geoCityIndex;
    private final DistributedLock distributedLock;
    private final TransactionTemplate transactionTemplate;
    private final TaskHeartbeatRunner taskHeartbeatRunner;

    @Autowired
    public PhotoGeoBackfillService(
            PhotoItemRepository photoItemRepository,
            PhotoGeoService photoGeoService,
            TaskRecordService taskRecordService,
            GeoCityIndex geoCityIndex,
            DistributedLock distributedLock,
            TransactionTemplate transactionTemplate,
            TaskHeartbeatRunner taskHeartbeatRunner
    ) {
        this.photoItemRepository = photoItemRepository;
        this.photoGeoService = photoGeoService;
        this.taskRecordService = taskRecordService;
        this.geoCityIndex = geoCityIndex;
        this.distributedLock = distributedLock;
        this.transactionTemplate = transactionTemplate;
        this.taskHeartbeatRunner = taskHeartbeatRunner;
    }

    /** 兼容既有单测的 6 参构造器。 */
    PhotoGeoBackfillService(
            PhotoItemRepository photoItemRepository,
            PhotoGeoService photoGeoService,
            TaskRecordService taskRecordService,
            GeoCityIndex geoCityIndex,
            DistributedLock distributedLock,
            TransactionTemplate transactionTemplate
    ) {
        this(
                photoItemRepository,
                photoGeoService,
                taskRecordService,
                geoCityIndex,
                distributedLock,
                transactionTemplate,
                null
        );
    }

    /**
     * 执行回填任务（由 Worker 消费者调用）。
     *
     * @param taskId 任务 ID
     */
    public void executeBackfillTask(UUID taskId) {
        String token = distributedLock.newToken();
        // 业务级互斥兜底：任务去重无法覆盖多实例同时消费的场景。
        if (!distributedLock.tryLock(LOCK_KEY, token, LOCK_TTL)) {
            throw new BusinessException(ErrorCode.CONFLICT, "已有照片位置回填任务在执行");
        }
        try {
            run(taskId);
        } finally {
            distributedLock.unlock(LOCK_KEY, token);
        }
    }

    private void run(UUID taskId) {
        Map<String, Object> payload = taskRecordService.taskPayload(taskId);
        int batchSize = payloadBatchSize(payload);
        if (!taskRecordService.claimForExecution(taskId, PHASE_BACKFILLING)) {
            return;
        }
        // 开启 Nominatim 1 req/s 兜底时单批次可达 600–1000s，必须持有独立心跳租约防止恢复调度器误判僵尸重投。
        try (TaskHeartbeatRunner.Heartbeat ignored = taskHeartbeatRunner == null
                ? null
                : taskHeartbeatRunner.start(taskId, 60)) {
            runWithHeartbeat(taskId, payload, batchSize);
        }
    }

    private void runWithHeartbeat(UUID taskId, Map<String, Object> payload, int batchSize) {
        // 整个任务绑定同一数据集版本，避免中途数据集发布导致前后批不一致。
        GeoCitySnapshot pinned = geoCityIndex.snapshotOfVersion(string(payload.get("datasetVersion")));

        Map<String, Object> state = new HashMap<>(taskRecordService.taskResult(taskId));
        long updated = longValue(state.get(KEY_UPDATED));
        long skippedExisting = longValue(state.get(KEY_SKIPPED_EXISTING));
        long skippedDistance = longValue(state.get(KEY_SKIPPED_DISTANCE));
        long failed = longValue(state.get(KEY_FAILED));
        long processed = longValue(state.get(KEY_PROCESSED));
        long total = longValue(state.get(KEY_TOTAL));
        if (total <= 0) {
            total = Math.max(photoItemRepository.countGeocodeBackfillRows(), 1);
        }
        state.put(KEY_TOTAL, total);
        Instant cursorCreatedAt = instant(state);
        UUID cursorId = cursorId(state);

        while (true) {
            if (taskRecordService.isCancelled(taskId)) {
                taskRecordService.markCancelled(taskId);
                log.info("照片位置回填任务已取消: taskId={}", taskId);
                return;
            }
            final Instant batchCursorCreatedAt = cursorCreatedAt;
            final UUID batchCursorId = cursorId;
            // 1. 仅读取待处理批次，不在数据库事务内执行外网 Nominatim 限流等待与 HTTP 请求。
            List<GeocodeBackfillRow> rows = photoItemRepository.findGeocodeBackfillBatch(
                    batchCursorCreatedAt, batchCursorId, batchSize);
            if (rows.isEmpty()) {
                break;
            }
            GeocodeBatchComputation computed = computeGeocodeBatch(pinned, rows, batchCursorCreatedAt, batchCursorId);
            BackfillBatchOutcome outcome = transactionTemplate.execute(status ->
                    persistGeocodeBatch(taskId, computed, state));
            if (outcome == null || outcome.rowCount() == 0) {
                break;
            }
            processed += outcome.rowCount();
            updated += outcome.updated();
            skippedExisting += outcome.skippedExisting();
            skippedDistance += outcome.skippedDistance();
            failed += outcome.failed();
            cursorCreatedAt = outcome.lastCreatedAt();
            cursorId = outcome.lastId();

            taskRecordService.updateExecution(
                    taskId,
                    PHASE_BACKFILLING,
                    (int) Math.min(99, processed * 100 / Math.max(total, processed)));
            if (outcome.rowCount() < batchSize) {
                break;
            }
        }

        taskRecordService.markCompleted(taskId, Map.of(
                KEY_UPDATED, updated,
                KEY_SKIPPED_EXISTING, skippedExisting,
                KEY_SKIPPED_DISTANCE, skippedDistance,
                KEY_FAILED, failed));
        log.info("照片位置回填完成: taskId={}, updated={}, skippedExisting={}, skippedDistance={}, failed={}",
                taskId, updated, skippedExisting, skippedDistance, failed);
    }

    /**
     * 事务外执行逆地理编码（可能触发 Nominatim 限流与 HTTP 请求），避免长耗时外呼占用数据库连接池。
     */
    private GeocodeBatchComputation computeGeocodeBatch(
            GeoCitySnapshot pinned,
            List<GeocodeBackfillRow> rows,
            Instant cursorCreatedAt,
            UUID cursorId
    ) {
        long skippedDistance = 0;
        long failed = 0;
        Instant lastCreatedAt = cursorCreatedAt;
        UUID lastId = cursorId;
        Map<String, List<UUID>> idsByLocation = new LinkedHashMap<>();
        for (GeocodeBackfillRow row : rows) {
            lastCreatedAt = row.getCreatedAt();
            lastId = row.getId();
            try {
                Map<String, Object> geoInfo =
                        photoGeoService.reverseGeocode(pinned, row.getGpsLatitude(), row.getGpsLongitude());
                if (geoInfo.isEmpty()) {
                    skippedDistance++;
                    continue;
                }
                idsByLocation.computeIfAbsent(JsonSupport.toJson(geoInfo), key -> new ArrayList<>())
                        .add(row.getId());
            } catch (RuntimeException rowEx) {
                failed++;
                log.warn("单张照片位置回填失败: photoId={}, error={}", row.getId(), rowEx.getMessage());
            }
        }
        return new GeocodeBatchComputation(rows.size(), skippedDistance, failed, lastCreatedAt, lastId, idsByLocation);
    }

    /**
     * 短事务内批量写回照片位置并同步推进游标，保证“照片更新成功 = 游标前进”。
     */
    private BackfillBatchOutcome persistGeocodeBatch(
            UUID taskId,
            GeocodeBatchComputation computed,
            Map<String, Object> state
    ) {
        long updated = 0;
        long skippedExisting = 0;
        Instant now = Instant.now();
        for (Map.Entry<String, List<UUID>> entry : computed.idsByLocation().entrySet()) {
            List<UUID> ids = entry.getValue();
            int affected = photoItemRepository.updateGeocodeLocationBatchIfAbsent(
                    ids, entry.getKey(), now);
            updated += affected;
            skippedExisting += ids.size() - affected;
        }
        state.put(KEY_UPDATED, longValue(state.get(KEY_UPDATED)) + updated);
        state.put(KEY_SKIPPED_EXISTING, longValue(state.get(KEY_SKIPPED_EXISTING)) + skippedExisting);
        state.put(KEY_SKIPPED_DISTANCE, longValue(state.get(KEY_SKIPPED_DISTANCE)) + computed.skippedDistance());
        state.put(KEY_FAILED, longValue(state.get(KEY_FAILED)) + computed.failed());
        state.put(KEY_PROCESSED, longValue(state.get(KEY_PROCESSED)) + computed.rowCount());
        Map<String, Object> resultState = new LinkedHashMap<>(state);
        resultState.put(KEY_CURSOR, Map.of(
                KEY_CURSOR_CREATED_AT, computed.lastCreatedAt() == null ? "" : computed.lastCreatedAt().toString(),
                KEY_CURSOR_ID, computed.lastId() == null ? "" : computed.lastId().toString()));
        taskRecordService.updateResult(taskId, resultState);
        return new BackfillBatchOutcome(
                computed.rowCount(), updated, skippedExisting, computed.skippedDistance(), computed.failed(),
                computed.lastCreatedAt(), computed.lastId());
    }

    private UUID cursorId(Map<String, Object> state) {
        Object cursor = state.get(KEY_CURSOR);
        if (cursor instanceof Map<?, ?> map) {
            UUID nested = uuid(map.get(KEY_CURSOR_ID));
            if (nested != null) {
                return nested;
            }
        }
        return uuid(state.get(KEY_CURSOR_ID));
    }

    private record GeocodeBatchComputation(
            int rowCount,
            long skippedDistance,
            long failed,
            Instant lastCreatedAt,
            UUID lastId,
            Map<String, List<UUID>> idsByLocation
    ) {
    }

    private int payloadBatchSize(Map<String, Object> payload) {
        Object value = payload.get("batchSize");
        if (value == null) {
            return DEFAULT_BATCH_SIZE;
        }
        try {
            return Math.clamp(Integer.parseInt(String.valueOf(value)), 1, MAX_BATCH_SIZE);
        } catch (NumberFormatException ex) {
            return DEFAULT_BATCH_SIZE;
        }
    }

    private static Instant instant(Map<String, Object> state) {
        Object cursor = state.get(KEY_CURSOR);
        if (!(cursor instanceof Map<?, ?> cursorMap)) {
            return null;
        }
        Object createdAt = cursorMap.get(KEY_CURSOR_CREATED_AT);
        if (createdAt == null || String.valueOf(createdAt).isBlank()) {
            return null;
        }
        try {
            return Instant.parse(String.valueOf(createdAt));
        } catch (RuntimeException ex) {
            return null;
        }
    }

    private static UUID uuid(Object value) {
        try {
            return value == null || String.valueOf(value).isBlank()
                    ? null
                    : UUID.fromString(String.valueOf(value));
        } catch (IllegalArgumentException ex) {
            return null;
        }
    }

    private static long longValue(Object value) {
        if (value instanceof Number number) {
            return number.longValue();
        }
        try {
            return value == null ? 0 : Long.parseLong(String.valueOf(value));
        } catch (NumberFormatException ex) {
            return 0;
        }
    }

    private static String string(Object value) {
        return value == null ? null : String.valueOf(value);
    }

    /** 单批处理结果。 */
    private record BackfillBatchOutcome(
            int rowCount,
            long updated,
            long skippedExisting,
            long skippedDistance,
            long failed,
            Instant lastCreatedAt,
            UUID lastId) {
    }
}
