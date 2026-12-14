package com.omninest.modules.file.repository;

import com.omninest.modules.file.domain.FileObject;
import com.omninest.modules.file.domain.SpaceType;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

/**
 * 文件存储指标仓储，负责文件节点和对象的聚合查询。
 *
 * @author OmniNest
 */
@Repository
public interface FileMetricsRepository extends JpaRepository<FileObject, UUID> {

    /**
     * 按当前用户个人空间中活动文件的服务端 SHA-256 摘要统计重复副本。
     *
     * <p>共享空间、回收站、历史版本、派生资源和本地只读索引不属于设置页的个人云盘扫描范围。
     * 未写入有效 SHA-256 的文件单独计数，使调用方不会把部分扫描结果描述为完整结果。</p>
     *
     * @param ownerUserId 当前用户 ID
     * @return 重复文件数、重复组数、可释放字节及未核对文件数
     */
    @Query(value = """
            with active_files as (
                select n.size_bytes, f.sha256
                from omni.file_nodes n
                left join omni.file_objects f on f.id = n.current_object_id
                where n.owner_user_id = :ownerUserId
                  and n.space_type = 'PERSONAL'
                  and n.is_deleted = false
                  and n.node_type = 'FILE'
                  and n.current_object_id is not null
                  and (n.source_type is null
                       or n.source_type not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))
            ),
            duplicate_groups as (
                select sha256,
                       count(*) - 1 as duplicate_file_count,
                       sum(size_bytes) - max(size_bytes) as reclaimable_bytes
                from active_files
                where sha256 is not null and trim(sha256) <> ''
                group by sha256
                having count(*) > 1
            )
            select coalesce((select sum(duplicate_file_count) from duplicate_groups), 0)
                       as "duplicateFileCount",
                   coalesce((select count(*) from duplicate_groups), 0)
                       as "duplicateGroupCount",
                   coalesce((select sum(reclaimable_bytes) from duplicate_groups), 0)
                       as "reclaimableBytes",
                   coalesce((select count(*) from active_files
                             where sha256 is null or trim(sha256) = ''), 0)
                       as "filesWithoutVerifiedHash"
            """, nativeQuery = true)
    FileDuplicateSummaryProjection summarizePersonalDuplicates(
            @Param("ownerUserId") UUID ownerUserId
    );

    /**
     * 统计当前用户个人空间的重复文件分组总数（与 {@link #summarizePersonalDuplicates} 同口径）。
     *
     * @param ownerUserId 当前用户 ID
     * @return 重复文件分组总数
     */
    @Query(value = """
            select count(*)
            from (
                select f.sha256
                from omni.file_nodes n
                join omni.file_objects f on f.id = n.current_object_id
                where n.owner_user_id = :ownerUserId
                  and n.space_type = 'PERSONAL'
                  and n.is_deleted = false
                  and n.node_type = 'FILE'
                  and n.current_object_id is not null
                  and (n.source_type is null
                       or n.source_type not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))
                  and f.sha256 is not null
                  and trim(f.sha256) <> ''
                group by f.sha256
                having count(*) > 1
            ) duplicate_groups
            """, nativeQuery = true)
    long countPersonalDuplicateGroups(@Param("ownerUserId") UUID ownerUserId);

    /**
     * 按可释放字节降序、SHA-256 升序分页查询当前用户个人空间的重复文件分组。
     *
     * @param ownerUserId 当前用户 ID
     * @param limit 每页数量
     * @param offset 偏移量
     * @return 重复文件分组列表
     */
    @Query(value = """
            select f.sha256 as "sha256",
                   count(*) as "fileCount",
                   max(n.size_bytes) as "singleFileBytes",
                   sum(n.size_bytes) - max(n.size_bytes) as "reclaimableBytes"
            from omni.file_nodes n
            join omni.file_objects f on f.id = n.current_object_id
            where n.owner_user_id = :ownerUserId
              and n.space_type = 'PERSONAL'
              and n.is_deleted = false
              and n.node_type = 'FILE'
              and n.current_object_id is not null
              and (n.source_type is null
                   or n.source_type not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))
              and f.sha256 is not null
              and trim(f.sha256) <> ''
            group by f.sha256
            having count(*) > 1
            order by sum(n.size_bytes) - max(n.size_bytes) desc, f.sha256 asc
            limit :limit offset :offset
            """, nativeQuery = true)
    List<DuplicateGroupProjection> findPersonalDuplicateGroups(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("limit") int limit,
            @Param("offset") long offset
    );

    /**
     * 按 SHA-256 集合查询当前用户个人空间的活跃重复文件明细（按创建时间升序、节点 ID 升序）。
     *
     * @param ownerUserId 当前用户 ID
     * @param sha256List SHA-256 摘要集合
     * @return 组内文件节点投影列表
     */
    @Query(value = """
            select n.id as "id",
                   n.parent_id as "parentId",
                   n.name as "name",
                   n.normalized_path as "normalizedPath",
                   n.mime_type as "mimeType",
                   n.size_bytes as "sizeBytes",
                   n.created_at as "createdAt",
                   n.updated_at as "updatedAt",
                   f.sha256 as "sha256"
            from omni.file_nodes n
            join omni.file_objects f on f.id = n.current_object_id
            where n.owner_user_id = :ownerUserId
              and n.space_type = 'PERSONAL'
              and n.is_deleted = false
              and n.node_type = 'FILE'
              and n.current_object_id is not null
              and (n.source_type is null
                   or n.source_type not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))
              and f.sha256 in (:sha256List)
            order by n.created_at asc, n.id asc
            """, nativeQuery = true)
    List<DuplicateFileNodeProjection> findPersonalDuplicateFilesBySha256In(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("sha256List") Collection<String> sha256List
    );

    /**
     * 按节点 ID 集合查询当前用户个人空间中具服务端 SHA-256 的活跃非派生文件，用于安全清理校验。
     *
     * @param ownerUserId 当前用户 ID
     * @param fileIds 文件节点 ID 集合
     * @return 符合重复清理口径的文件节点列表
     */
    @Query(value = """
            select n.id as "id",
                   n.parent_id as "parentId",
                   n.name as "name",
                   n.normalized_path as "normalizedPath",
                   n.mime_type as "mimeType",
                   n.size_bytes as "sizeBytes",
                   n.created_at as "createdAt",
                   n.updated_at as "updatedAt",
                   f.sha256 as "sha256"
            from omni.file_nodes n
            join omni.file_objects f on f.id = n.current_object_id
            where n.owner_user_id = :ownerUserId
              and n.space_type = 'PERSONAL'
              and n.is_deleted = false
              and n.node_type = 'FILE'
              and n.current_object_id is not null
              and (n.source_type is null
                   or n.source_type not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))
              and f.sha256 is not null
              and trim(f.sha256) <> ''
              and n.id in (:fileIds)
            """, nativeQuery = true)
    List<DuplicateFileNodeProjection> findActivePersonalHashedFilesByIds(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("fileIds") Collection<UUID> fileIds
    );

    /**
     * 统计指定 SHA-256 集合在当前用户个人空间中的活跃非派生文件总数。
     *
     * @param ownerUserId 当前用户 ID
     * @param sha256List SHA-256 摘要集合
     * @return 各 SHA-256 的活跃文件数
     */
    @Query(value = """
            select f.sha256 as "sha256",
                   count(*) as "totalCount"
            from omni.file_nodes n
            join omni.file_objects f on f.id = n.current_object_id
            where n.owner_user_id = :ownerUserId
              and n.space_type = 'PERSONAL'
              and n.is_deleted = false
              and n.node_type = 'FILE'
              and n.current_object_id is not null
              and (n.source_type is null
                   or n.source_type not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))
              and f.sha256 in (:sha256List)
            group by f.sha256
            """, nativeQuery = true)
    List<DuplicateShaCountProjection> countActivePersonalFilesBySha256In(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("sha256List") Collection<String> sha256List
    );

    /**
     * 对重复文件分组加 PostgreSQL 事务级咨询锁，串行化同一用户同一内容摘要的并发清理请求。
     *
     * @param lockKey 锁键（格式为 {@code ownerUserId + ":" + sha256}）
     */
    @Query(value = "SELECT pg_advisory_xact_lock(hashtextextended(CAST(:lockKey AS text), 0))", nativeQuery = true)
    void lockDuplicateGroup(@Param("lockKey") String lockKey);

    /**
     * 按节点类型统计未删除节点数。
     *
     * @param nodeType 节点类型
     * @return 节点数
     */
    @Query("select count(n) from FileNode n where n.nodeType = :nodeType and n.deleted = false "
            + "and (n.sourceType is null or n.sourceType not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))")
    long countFileNodesByType(@Param("nodeType") String nodeType);

    /**
     * 统计文件对象数。
     *
     * @return 对象数
     */
    @Query("select count(f) from FileObject f")
    long countFileObjects();

    /**
     * 汇总文件对象字节数。
     *
     * @return 总字节数
     */
    @Query("select coalesce(sum(f.sizeBytes), 0) from FileObject f")
    long sumFileObjectSizeBytes();

    /**
     * 按对象自身 MIME 类型聚合字节数，使类别总和与系统对象用量使用同一存储口径。
     *
     * @return MIME 类型与对象字节数
     */
    @Query("select f.mimeType, coalesce(sum(f.sizeBytes), 0) from FileObject f group by f.mimeType")
    List<Object[]> sumFileObjectSizeBytesByMimeType();

    /**
     * 按用户和空间类型统计文件夹数。
     *
     * @param ownerUserId 所有者用户 ID
     * @param spaceType 空间类型
     * @return 文件夹数
     */
    @Query("""
            select count(n)
            from FileNode n
            where n.ownerUserId = :ownerUserId
              and n.spaceType = :spaceType
              and n.deleted = false
              and n.nodeType = 'FOLDER'
              and (n.sourceType is null or n.sourceType not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))
            """)
    long countFoldersByOwnerUserIdAndSpaceType(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("spaceType") SpaceType spaceType
    );

    /**
     * 按用户和空间类型统计文件数。
     *
     * @param ownerUserId 所有者用户 ID
     * @param spaceType 空间类型
     * @return 文件数
     */
    @Query("""
            select count(n)
            from FileNode n
            where n.ownerUserId = :ownerUserId
              and n.spaceType = :spaceType
              and n.deleted = false
              and n.nodeType = 'FILE'
              and (n.sourceType is null or n.sourceType not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))
            """)
    long countFilesByOwnerUserIdAndSpaceType(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("spaceType") SpaceType spaceType
    );

    /**
     * 按用户和空间类型统计 MIME 类型分布。
     *
     * @param ownerUserId 所有者用户 ID
     * @param spaceType 空间类型
     * @return MIME 类型、文件数和字节数
     */
    @Query("""
            select n.mimeType, count(n), coalesce(sum(n.sizeBytes), 0)
            from FileNode n
            where n.ownerUserId = :ownerUserId
              and n.spaceType = :spaceType
              and n.deleted = false
              and n.nodeType = 'FILE'
              and (n.sourceType is null or n.sourceType not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))
            group by n.mimeType
            """)
    List<Object[]> aggregateFileStatsByMimeTypeAndSpaceType(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("spaceType") SpaceType spaceType
    );

    /**
     * 按空间类型汇总全空间活跃文件的 MIME 类型分布（用于共享空间分类占比条）。
     *
     * @param spaceType 空间类型
     * @return MIME 类型、文件数和字节数
     */
    @Query("""
            select n.mimeType, count(n), coalesce(sum(n.sizeBytes), 0)
            from FileNode n
            where n.spaceType = :spaceType
              and n.deleted = false
              and n.nodeType = 'FILE'
              and (n.sourceType is null or n.sourceType not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))
            group by n.mimeType
            """)
    List<Object[]> aggregateFileStatsByMimeTypeInSpace(@Param("spaceType") SpaceType spaceType);

    /**
     * 按指定用户汇总个人空间的实际存储用量，口径与配额写入侧一致。
     *
     * <p>写入侧只对用户内容加计配额（上传、转存、复制、背景图原片、照片编辑版本），
     * 系统可重建的派生资产与只读本地影视库索引节点从不加计，因此重算基数必须同样排除，
     * 否则一次夜间对账就会把缩略图、转码与挂载影片全额塞进个人已用配额。</p>
     *
     * <p>两个例外按派生资源路径识别，它们写入时已全额加计：背景图原片
     * {@code /.metadata/BACKDROP/{id}/ORIGINAL/...} 与照片编辑版本
     * {@code /.metadata/PHOTO_ITEM/{id}/EDIT_VERSION/...}。排除它们会让已计费字节在
     * 夜间被抹去，而淘汰/删除时还会再次扣减。谓词与
     * {@code FilePurgeStateService#isQuotaCountedNode} 必须保持同一口径。</p>
     *
     * <p>回收站节点在彻底删除前仍然占用配额，历史版本在上传时按新对象全额加计，
     * 两者都必须计入重算基数；与节点当前对象同引用的版本行不重复计，
     * 因为恢复只在当前对象与版本行之间换位，不产生新的加计。</p>
     *
     * @param ownerUserIds 用户标识集合
     * @return 用户存储用量投影列表
     */
    @Query(value = """
            with node_usage as (
                select n.owner_user_id as user_id, n.size_bytes as bytes
                from omni.file_nodes n
                where n.node_type = 'FILE'
                  and n.space_type = 'PERSONAL'
                  and n.owner_user_id in (:ownerUserIds)
                  and (n.source_type is null
                       or n.source_type not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL')
                       or (n.source_type = 'DERIVED' and (
                              n.normalized_path like '/.metadata/BACKDROP/%/ORIGINAL/%'
                           or n.normalized_path like '/.metadata/PHOTO_ITEM/%/EDIT_VERSION/%')))
            ),
            version_usage as (
                select distinct v.file_node_id as node_id, v.object_id as object_id
                from omni.file_versions v
                join omni.file_nodes n on n.id = v.file_node_id
                where n.space_type = 'PERSONAL'
                  and n.owner_user_id in (:ownerUserIds)
                  and (n.source_type is null
                       or n.source_type not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL')
                       or (n.source_type = 'DERIVED' and (
                              n.normalized_path like '/.metadata/BACKDROP/%/ORIGINAL/%'
                           or n.normalized_path like '/.metadata/PHOTO_ITEM/%/EDIT_VERSION/%')))
                  and (n.current_object_id is null or n.current_object_id <> v.object_id)
            )
            select u.user_id as "userId", coalesce(sum(u.bytes), 0) as "totalBytes"
            from (
                select user_id, bytes from node_usage
                union all
                select n.owner_user_id, coalesce(f.size_bytes, 0)
                from version_usage vu
                join omni.file_nodes n on n.id = vu.node_id
                left join omni.file_objects f on f.id = vu.object_id
            ) u
            group by u.user_id
            """, nativeQuery = true)
    List<FileUserUsageProjection> sumFileSizeForUsers(
            @Param("ownerUserIds") Collection<UUID> ownerUserIds
    );

    /**
     * 汇总共享空间账本应有的字节数与文件数，口径与个人侧重算一致。
     *
     * <p>未删除的共享文件节点按自身字节计一个文件，历史版本按新版本对象字节加计，
     * 与节点当前对象同引用的版本行不重复计；派生资产与只读本地影视库索引节点从不加计，
     * 背景图原片与照片编辑版本两类不可重建派生写入例外。</p>
     *
     * <p>与 {@code sumFileSizeForUsers} 的唯一差别是回收站：共享账本在软删除时即扣减，
     * 因此重算只看未删除节点，而个人配额在彻底删除前仍然占用。</p>
     *
     * @return 共享空间实际字节数与文件数投影
     */
    @Query(value = """
            with quota_nodes as (
                select n.id, n.size_bytes, n.current_object_id
                from omni.file_nodes n
                where n.node_type = 'FILE'
                  and n.space_type = 'SHARED'
                  and n.is_deleted = false
                  and (n.source_type is null
                       or n.source_type not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL')
                       or (n.source_type = 'DERIVED' and (
                              n.normalized_path like '/.metadata/BACKDROP/%/ORIGINAL/%'
                           or n.normalized_path like '/.metadata/PHOTO_ITEM/%/EDIT_VERSION/%')))
            ),
            version_usage as (
                select distinct v.file_node_id, v.object_id
                from omni.file_versions v
                join quota_nodes q on q.id = v.file_node_id
                where q.current_object_id is null or q.current_object_id <> v.object_id
            ),
            usage_bytes as (
                select q.size_bytes as bytes from quota_nodes q
                union all
                select coalesce(f.size_bytes, 0)
                from version_usage vu
                left join omni.file_objects f on f.id = vu.object_id
            )
            select coalesce(sum(bytes), 0) as "totalBytes",
                   (select count(*) from quota_nodes) as "totalFiles"
            from usage_bytes
            """, nativeQuery = true)
    SharedSpaceUsageProjection aggregateSharedSpaceUsage();

    /**
     * 汇总指定空间某路径前缀下历史版本对象的字节数。
     *
     * <p>配额账本按"当前对象 + 非当前版本对象"计字节，移动、删除与重算必须同一口径。
     * 回收站节点的账本已在软删除时扣减，因此这里按 deleted 参数选择活动或已删除节点。</p>
     *
     * @param spaceType 空间类型
     * @param prefix 已转义的路径前缀（含结尾分隔符）
     * @param deleted 统计已软删除还是活动节点
     * @return 历史版本对象字节数
     */
    @Query(value = """
            select coalesce(sum(f.size_bytes), 0)
            from (
                select distinct v.file_node_id, v.object_id
                from omni.file_versions v
                join omni.file_nodes n on n.id = v.file_node_id
                where n.space_type = :spaceType
                  and n.is_deleted = :deleted
                  and n.normalized_path like concat(:prefix, '%') escape '\\'
                  and (n.current_object_id is null or n.current_object_id <> v.object_id)
            ) distinct_versions
            join omni.file_objects f on f.id = distinct_versions.object_id
            """, nativeQuery = true)
    long sumVersionBytesUnderPathInSpace(
            @Param("spaceType") String spaceType,
            @Param("prefix") String prefix,
            @Param("deleted") boolean deleted);

    /**
     * 汇总指定用户个人空间某路径前缀下历史版本对象的字节数。
     *
     * @param ownerUserId 所有者用户 ID
     * @param prefix 已转义的路径前缀（含结尾分隔符）
     * @param deleted 统计已软删除还是活动节点
     * @return 历史版本对象字节数
     */
    @Query(value = """
            select coalesce(sum(f.size_bytes), 0)
            from (
                select distinct v.file_node_id, v.object_id
                from omni.file_versions v
                join omni.file_nodes n on n.id = v.file_node_id
                where n.owner_user_id = :ownerUserId
                  and n.space_type = 'PERSONAL'
                  and n.is_deleted = :deleted
                  and n.normalized_path like concat(:prefix, '%') escape '\\'
                  and (n.current_object_id is null or n.current_object_id <> v.object_id)
            ) distinct_versions
            join omni.file_objects f on f.id = distinct_versions.object_id
            """, nativeQuery = true)
    long sumVersionBytesUnderPathByOwner(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("prefix") String prefix,
            @Param("deleted") boolean deleted);

    /**
     * 汇总单个文件节点除当前对象外的历史版本字节数。
     *
     * @param fileNodeId 文件节点 ID
     * @param spaceType 空间类型
     * @param deleted 统计已软删除还是活动节点
     * @return 历史版本对象字节数
     */
    @Query(value = """
            select coalesce(sum(f.size_bytes), 0)
            from (
                select distinct v.file_node_id, v.object_id
                from omni.file_versions v
                join omni.file_nodes n on n.id = v.file_node_id
                where n.id = :fileNodeId
                  and n.space_type = :spaceType
                  and n.is_deleted = :deleted
                  and (n.current_object_id is null or n.current_object_id <> v.object_id)
            ) distinct_versions
            join omni.file_objects f on f.id = distinct_versions.object_id
            """, nativeQuery = true)
    long sumVersionBytesForNode(
            @Param("fileNodeId") UUID fileNodeId,
            @Param("spaceType") String spaceType,
            @Param("deleted") boolean deleted);

    /**
     * 汇总一批文件节点除当前对象外的历史版本字节数。
     *
     * <p>回收站恢复按实际复活的文件集合补记共享空间用量：按路径前缀汇总会把同一路径下
     * 更早期单独删除、且不会随本次恢复复活的历史文件版本一并计入，导致账本虚增。</p>
     *
     * @param fileNodeIds 文件节点 ID 集合（调用方按批切分，避免超出 JDBC 参数上限）
     * @param spaceType 空间类型
     * @param deleted 统计已软删除还是活动节点
     * @return 历史版本对象字节数
     */
    @Query(value = """
            select coalesce(sum(f.size_bytes), 0)
            from (
                select distinct v.file_node_id, v.object_id
                from omni.file_versions v
                join omni.file_nodes n on n.id = v.file_node_id
                where n.id in (:fileNodeIds)
                  and n.space_type = :spaceType
                  and n.is_deleted = :deleted
                  and (n.current_object_id is null or n.current_object_id <> v.object_id)
            ) distinct_versions
            join omni.file_objects f on f.id = distinct_versions.object_id
            """, nativeQuery = true)
    long sumVersionBytesForNodes(
            @Param("fileNodeIds") Collection<UUID> fileNodeIds,
            @Param("spaceType") String spaceType,
            @Param("deleted") boolean deleted);
}
