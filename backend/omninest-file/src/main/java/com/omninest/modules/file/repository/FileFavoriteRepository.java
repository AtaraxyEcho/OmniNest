package com.omninest.modules.file.repository;

import com.omninest.modules.file.domain.FileFavorite;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface FileFavoriteRepository extends JpaRepository<FileFavorite, UUID> {
    List<FileFavorite> findByOwnerUserIdOrderByCreatedAtDesc(UUID ownerUserId);

    /**
     * 分页查询收藏的文件节点 ID，在数据库侧过滤软删除节点及无权访问的空间节点。
     *
     * <p>删除与空间可见性过滤必须留在查询里：先分页再在内存里剔除，会让单页条数
     * 少于 size、总数虚高，翻到后面出现整页空白。</p>
     */
    @Query("""
            select f.fileNode.id from FileFavorite f
            where f.ownerUserId = :ownerUserId
              and f.fileNode.deleted = false
              and (f.fileNode.sourceType is null
                   or f.fileNode.sourceType not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))
              and ((f.fileNode.spaceType = com.omninest.modules.file.domain.SpaceType.SHARED and :includeShared = true)
                   or (f.fileNode.spaceType <> com.omninest.modules.file.domain.SpaceType.SHARED
                       and f.fileNode.ownerUserId = :ownerUserId))
            order by f.createdAt desc
            """)
    Page<UUID> findFavoriteNodeIds(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("includeShared") boolean includeShared,
            Pageable pageable);

    Optional<FileFavorite> findByOwnerUserIdAndFileNode_Id(UUID ownerUserId, UUID fileNodeId);

    boolean existsByOwnerUserIdAndFileNode_Id(UUID ownerUserId, UUID fileNodeId);

    /**
     * 一次查出给定节点中已被该用户收藏的 ID，避免批量收藏逐条 exists。
     *
     * @param ownerUserId 用户 ID
     * @param fileNodeIds 文件节点 ID
     * @return 已收藏的文件节点 ID
     */
    @Query("""
            select f.fileNode.id from FileFavorite f
            where f.ownerUserId = :ownerUserId
              and f.fileNode.id in :fileNodeIds
            """)
    List<UUID> findFavoritedNodeIds(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("fileNodeIds") Collection<UUID> fileNodeIds);

    void deleteByOwnerUserIdAndFileNode_IdIn(UUID ownerUserId, Collection<UUID> fileNodeIds);

    /**
     * 按 fileNodeId 删除所有用户的收藏（共享空间文件清理用）。
     */
    @Modifying(clearAutomatically = true)
    @Query("DELETE FROM FileFavorite f WHERE f.fileNode.id IN :fileNodeIds")
    void deleteByFileNode_IdIn(@Param("fileNodeIds") Collection<UUID> fileNodeIds);

    /**
     * 清理非文件所有者的收藏行（共享空间文件移回个人空间时避免继续泄露他人私有元数据）。
     */
    @Modifying(clearAutomatically = true)
    @Query("DELETE FROM FileFavorite f WHERE f.fileNode.id IN :fileNodeIds AND f.ownerUserId <> :ownerUserId")
    void deleteByFileNode_IdInAndOwnerUserIdNot(
            @Param("fileNodeIds") Collection<UUID> fileNodeIds,
            @Param("ownerUserId") UUID ownerUserId);
}
