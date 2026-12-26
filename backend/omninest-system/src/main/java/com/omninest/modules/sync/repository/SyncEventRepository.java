package com.omninest.modules.sync.repository;

import com.omninest.modules.sync.domain.SyncEvent;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * 用户同步事件仓储。
 *
 * @author OmniNest
 */
public interface SyncEventRepository extends JpaRepository<SyncEvent, UUID> {

    /**
     * 查询指定全局游标区间内当前用户可见的事件。
     *
     * @param recipientUserId 接收用户标识
     * @param after 起始游标，不包含
     * @param latest 截止游标，包含
     * @param pageable 分页限制
     * @return 按全局序号升序排列的事件
     */
    @Query("""
            select event from SyncEvent event
            where event.recipientUserId = :recipientUserId
            and event.sequenceNo > :after
            and event.sequenceNo <= :latest
            order by event.sequenceNo asc
            """)
    List<SyncEvent> findVisibleEvents(
            @Param("recipientUserId") UUID recipientUserId,
            @Param("after") long after,
            @Param("latest") long latest,
            Pageable pageable
    );

    /**
     * 查询当前同步事件全局高水位。
     *
     * @return 全局最新序号，无事件时为零
     */
    @Query("select coalesce(max(event.sequenceNo), 0) from SyncEvent event")
    long findLatestSequenceNo();

    /**
     * 查询 PostgreSQL MVCC 视角下已无在途前序写入事务的安全最大序号，防止序列空洞被静默跳过。
     *
     * <p>使用 {@code pg_snapshot_xmin(pg_current_snapshot())} 配合 32 位模运算过滤掉可能排在未提交低序号之后的已提交行；
     * 使用标准 {@code CAST} 语法避免双冒号触发 Hibernate 命名参数解析歧义。非 PostgreSQL 环境或未打桩单测会回退。</p>
     *
     * @return 安全最大序号，无安全行时返回 0
     */
    @Query(value = """
            SELECT COALESCE((
                SELECT event.sequence_no
                FROM omni.sync_events event
                WHERE CAST(CAST(event.xmin AS text) AS bigint) < 3
                   OR (
                        (
                            (CAST(CAST(pg_snapshot_xmin(pg_current_snapshot()) AS text) AS bigint) % 4294967296)
                            - CAST(CAST(event.xmin AS text) AS bigint)
                            + 4294967296
                        ) % 4294967296
                   ) BETWEEN 1 AND 2147483647
                ORDER BY event.sequence_no DESC
                LIMIT 1
            ), 0)
            """, nativeQuery = true)
    Optional<Long> findMvccSafeLatestSequenceNo();

    /**
     * 跳过其他实例已锁定的记录，获取当前可认领的待发布事件。
     *
     * @param now 当前时间
     * @param limit 批次限制
     * @return 可认领事件
     */
    @Query(value = """
            SELECT event.id,
                   event.sequence_no,
                   event.recipient_user_id,
                   event.scope,
                   event.resource_type,
                   event.resource_id,
                   event.action,
                   event.resource_version,
                   event.payload,
                   event.publish_status,
                   event.publish_attempts,
                   event.available_at,
                   event.locked_by,
                   event.locked_until,
                   event.published_at,
                   event.created_at,
                   event.updated_at,
                   event.version
            FROM omni.sync_events event
            WHERE (event.publish_status = 'PENDING' AND event.available_at <= :now)
               OR (event.publish_status = 'PUBLISHING' AND event.locked_until < :now)
            ORDER BY event.sequence_no ASC
            LIMIT :limit
            FOR UPDATE SKIP LOCKED
            """, nativeQuery = true)
    List<SyncEvent> findClaimableEvents(@Param("now") Instant now, @Param("limit") int limit);

    /**
     * 将指定实例持有租约的一批事件标记为已发布。
     *
     * <p>整批共用一次事务：逐条更新会让一批消息产生等量的连接获取与提交。</p>
     *
     * @param eventIds 事件标识集合
     * @param instanceId 实例标识
     * @param publishedAt 发布时间
     * @return 更新行数
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("""
            update SyncEvent event
            set event.publishStatus = 'PUBLISHED',
                event.publishedAt = :publishedAt,
                event.lockedBy = null,
                event.lockedUntil = null,
                event.updatedAt = :publishedAt,
                event.version = event.version + 1
            where event.id in :eventIds
            and event.publishStatus = 'PUBLISHING'
            and event.lockedBy = :instanceId
            """)
    int markPublishedBatch(
            @Param("eventIds") Collection<UUID> eventIds,
            @Param("instanceId") String instanceId,
            @Param("publishedAt") Instant publishedAt
    );

    /**
     * 将发布失败事件恢复为待发布状态并设置退避时间。
     *
     * @param eventId 事件标识
     * @param instanceId 实例标识
     * @param attempts 发布尝试次数
     * @param availableAt 下次可发布时间
     * @param updatedAt 更新时间
     * @return 更新行数
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("""
            update SyncEvent event
            set event.publishStatus = 'PENDING',
                event.publishAttempts = :attempts,
                event.availableAt = :availableAt,
                event.lockedBy = null,
                event.lockedUntil = null,
                event.updatedAt = :updatedAt,
                event.version = event.version + 1
            where event.id = :eventId
            and event.publishStatus = 'PUBLISHING'
            and event.lockedBy = :instanceId
            """)
    int markPublishFailed(
            @Param("eventId") UUID eventId,
            @Param("instanceId") String instanceId,
            @Param("attempts") int attempts,
            @Param("availableAt") Instant availableAt,
            @Param("updatedAt") Instant updatedAt
    );

    /**
     * 查询首个尚未发布完成的事件序号（拆开 OR 条件以便走部分索引）。
     *
     * @return 首个未发布序号，无记录时为空
     */
    @Query("""
            select min(event.sequenceNo) from SyncEvent event
            where event.publishStatus <> 'PUBLISHED'
            """)
    Long findFirstUnpublishedSequence();

    /**
     * 查询首个仍处于有效重试期内的未发布事件序号，排除超过重试上限或已超龄的毒丸行，
     * 防止单条永久失败事件无限阻塞全表保留期清理。
     *
     * @param maxPublishAttempts 毒丸判定重试上限（达到或超过即不再阻塞清理）
     * @param poisonCutoff 毒丸判定时间下限（早于该时间仍未发布即不再阻塞清理）
     * @return 首个受保护的未发布序号，无记录时为空
     */
    @Query("""
            select min(event.sequenceNo) from SyncEvent event
            where event.publishStatus <> 'PUBLISHED'
            and event.publishAttempts < :maxPublishAttempts
            and event.createdAt >= :poisonCutoff
            """)
    Long findFirstActiveUnpublishedSequence(
            @Param("maxPublishAttempts") int maxPublishAttempts,
            @Param("poisonCutoff") Instant poisonCutoff
    );

    /**
     * 查询仍在保留期内的最小事件序号（拆开 OR 条件以便走时间/序号索引）。
     *
     * @param cutoff 保留截止时间
     * @return 首个受保留期保护的序号，无记录时为空
     */
    @Query("""
            select min(event.sequenceNo) from SyncEvent event
            where event.createdAt >= :cutoff
            """)
    Long findFirstSequenceCreatedAtOrAfter(@Param("cutoff") Instant cutoff);

    /**
     * 查询首个不能清理的事件序号，用于限制连续清理前缀。
     *
     * @param cutoff 保留截止时间
     * @return 首个受保护序号，无记录时为空
     */
    @Query("""
            select min(event.sequenceNo) from SyncEvent event
            where event.publishStatus <> 'PUBLISHED'
            or event.createdAt >= :cutoff
            """)
    Long findFirstProtectedSequence(@Param("cutoff") Instant cutoff);

    /**
     * 分批删除达到保留期限的已发布事件，避免单事务无界 DELETE 长期持有表锁与膨胀 WAL。
     *
     * @param cutoff 保留截止时间
     * @param cleanupFloor 本次允许清理的最大序号
     * @param batchSize 单批最大删除行数
     * @return 本批删除行数
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = """
            DELETE FROM omni.sync_events
            WHERE id IN (
                SELECT id
                FROM omni.sync_events
                WHERE publish_status = 'PUBLISHED'
                  AND created_at < :cutoff
                  AND sequence_no <= :cleanupFloor
                ORDER BY sequence_no ASC
                LIMIT :batchSize
            )
            """, nativeQuery = true)
    int deletePublishedBatch(
            @Param("cutoff") Instant cutoff,
            @Param("cleanupFloor") long cleanupFloor,
            @Param("batchSize") int batchSize
    );

    /**
     * 分批删除达到保留期限的已发布事件以及超过重试/超龄阈值的毒丸事件，
     * 避免单事务无界 DELETE 长期持有表锁，同时防止毒丸行滞留表内。
     *
     * @param cutoff 保留截止时间
     * @param cleanupFloor 本次允许清理的最大序号
     * @param maxPublishAttempts 毒丸判定重试上限
     * @param poisonCutoff 毒丸判定时间下限
     * @param batchSize 单批最大删除行数
     * @return 本批删除行数
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = """
            DELETE FROM omni.sync_events
            WHERE id IN (
                SELECT id
                FROM omni.sync_events
                WHERE created_at < :cutoff
                  AND sequence_no <= :cleanupFloor
                  AND (
                      publish_status = 'PUBLISHED'
                      OR publish_attempts >= :maxPublishAttempts
                      OR created_at < :poisonCutoff
                  )
                ORDER BY sequence_no ASC
                LIMIT :batchSize
            )
            """, nativeQuery = true)
    int deleteExpiredBatch(
            @Param("cutoff") Instant cutoff,
            @Param("cleanupFloor") long cleanupFloor,
            @Param("maxPublishAttempts") int maxPublishAttempts,
            @Param("poisonCutoff") Instant poisonCutoff,
            @Param("batchSize") int batchSize
    );

    /**
     * 批量删除达到保留期限的已发布事件。
     *
     * @param cutoff 保留截止时间
     * @param cleanupFloor 本次允许清理的最大序号
     * @return 删除行数
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("""
            delete from SyncEvent event
            where event.publishStatus = 'PUBLISHED'
            and event.createdAt < :cutoff
            and event.sequenceNo <= :cleanupFloor
            """)
    int deletePublishedBefore(
            @Param("cutoff") Instant cutoff,
            @Param("cleanupFloor") long cleanupFloor
    );
}
