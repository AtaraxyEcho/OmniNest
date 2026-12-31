package com.omninest.modules.reader.repository;

import com.omninest.modules.reader.domain.ReaderItem;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import jakarta.persistence.Query;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Repository;

/**
 * 阅读系列聚合与分卷查询仓储。
 */
@Repository
public class ReaderSeriesQueryRepository {

    @PersistenceContext
    private EntityManager entityManager;

    /**
     * 查询当前用户可见且归属某一系列的全部阅读条目（按系列名与卷号排序）。
     */
    @SuppressWarnings("unchecked")
    public List<ReaderItem> findVisibleSeriesItems(UUID userId, boolean sharedVisible) {
        String visibility = sharedVisible
                ? "(ri.owner_user_id = :userId OR f.space_type = 'SHARED')"
                : "ri.owner_user_id = :userId";
        String sql = """
                SELECT ri.*
                FROM omni.reader_items ri
                JOIN omni.file_nodes f ON ri.file_node_id = f.id
                WHERE f.is_deleted = false
                  AND """ + visibility + """
                  AND ri.external_ids ? 'seriesName'
                  AND trim(COALESCE(ri.external_ids ->> 'seriesName', '')) <> ''
                ORDER BY LOWER(ri.external_ids ->> 'seriesName') ASC,
                         CASE WHEN (ri.external_ids ->> 'volumeNumber') ~ '^[0-9]+$'
                              THEN CAST(ri.external_ids ->> 'volumeNumber' AS integer)
                              ELSE 2147483647 END ASC,
                         ri.release_date ASC NULLS LAST,
                         LOWER(ri.title) ASC,
                         ri.id ASC
                """;
        Query query = entityManager.createNativeQuery(sql, ReaderItem.class);
        query.setParameter("userId", userId);
        return query.getResultList();
    }

    /**
     * 按精确系列名（忽略大小写）查询可见分卷列表。
     */
    @SuppressWarnings("unchecked")
    public List<ReaderItem> findVisibleVolumesBySeriesName(
            UUID userId,
            boolean sharedVisible,
            String seriesName
    ) {
        String visibility = sharedVisible
                ? "(ri.owner_user_id = :userId OR f.space_type = 'SHARED')"
                : "ri.owner_user_id = :userId";
        String sql = """
                SELECT ri.*
                FROM omni.reader_items ri
                JOIN omni.file_nodes f ON ri.file_node_id = f.id
                WHERE f.is_deleted = false
                  AND """ + visibility + """
                  AND LOWER(trim(ri.external_ids ->> 'seriesName')) = LOWER(:seriesName)
                ORDER BY CASE WHEN (ri.external_ids ->> 'volumeNumber') ~ '^[0-9]+$'
                              THEN CAST(ri.external_ids ->> 'volumeNumber' AS integer)
                              ELSE 2147483647 END ASC,
                         ri.release_date ASC NULLS LAST,
                         LOWER(ri.title) ASC,
                         ri.id ASC
                """;
        Query query = entityManager.createNativeQuery(sql, ReaderItem.class);
        query.setParameter("userId", userId);
        query.setParameter("seriesName", seriesName.trim());
        return query.getResultList();
    }
}
