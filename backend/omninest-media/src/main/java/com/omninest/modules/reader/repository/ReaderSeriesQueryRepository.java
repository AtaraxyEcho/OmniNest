package com.omninest.modules.reader.repository;

import com.omninest.common.util.LikePatterns;
import com.omninest.modules.reader.domain.ReaderItem;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import jakarta.persistence.Query;
import java.util.Collection;
import java.util.List;
import java.util.Locale;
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
     * 系列分页查询结果：当前页归一化系列键与匹配系列总数。
     */
    public record PagedSeriesKeys(List<String> keys, long total) {
    }

    /**
     * 在数据库侧完成系列分组、关键词检索、按最近阅读时间倒序排序与分页，只返回当前页的归一化系列键。
     */
    @SuppressWarnings("unchecked")
    public PagedSeriesKeys findPagedSeriesKeys(
            UUID userId,
            boolean sharedVisible,
            String searchQuery,
            int page,
            int size
    ) {
        String visibility = sharedVisible
                ? "(ri.owner_user_id = :userId OR f.space_type = 'SHARED')"
                : "ri.owner_user_id = :userId";
        String needle = searchQuery == null ? "" : searchQuery.trim().toLowerCase(Locale.ROOT);
        boolean hasNeedle = !needle.isEmpty();
        String havingClause = hasNeedle
                ? """
                  HAVING LOWER(trim(ri.external_ids ->> 'seriesName')) LIKE :pattern ESCAPE '\\'
                     OR COALESCE(BOOL_OR(LOWER(ri.author_name) LIKE :pattern ESCAPE '\\'), false)
                  """
                : "";
        String groupedCte = """
                WITH grouped_series AS (
                    SELECT LOWER(trim(ri.external_ids ->> 'seriesName')) AS series_key,
                           MAX(rp.last_read_at) AS last_read_at
                    FROM omni.reader_items ri
                    JOIN omni.file_nodes f ON ri.file_node_id = f.id
                    LEFT JOIN omni.reader_progress rp
                           ON rp.reader_item_id = ri.id
                          AND rp.owner_user_id = :userId
                    WHERE f.is_deleted = false
                      AND """ + visibility + """
                      AND ri.external_ids ? 'seriesName'
                      AND trim(COALESCE(ri.external_ids ->> 'seriesName', '')) <> ''
                    GROUP BY LOWER(trim(ri.external_ids ->> 'seriesName'))
                    """ + havingClause + """
                )
                """;

        Query countQuery = entityManager.createNativeQuery(groupedCte + "SELECT COUNT(*) FROM grouped_series");
        countQuery.setParameter("userId", userId);
        if (hasNeedle) {
            countQuery.setParameter("pattern", "%" + LikePatterns.escapeSpecials(needle) + "%");
        }
        long total = ((Number) countQuery.getSingleResult()).longValue();
        if (total == 0L) {
            return new PagedSeriesKeys(List.of(), 0L);
        }

        Query pageQuery = entityManager.createNativeQuery(groupedCte + """
                SELECT series_key
                FROM grouped_series
                ORDER BY last_read_at DESC NULLS LAST, series_key ASC
                LIMIT :limit OFFSET :offset
                """);
        pageQuery.setParameter("userId", userId);
        if (hasNeedle) {
            pageQuery.setParameter("pattern", "%" + LikePatterns.escapeSpecials(needle) + "%");
        }
        pageQuery.setParameter("limit", size);
        pageQuery.setParameter("offset", (long) page * size);
        List<String> keys = pageQuery.getResultList();
        return new PagedSeriesKeys(keys, total);
    }

    /**
     * 仅加载当前分页命中系列的分卷条目，避免全库拉取与无界 IN 查询。
     */
    @SuppressWarnings("unchecked")
    public List<ReaderItem> findVisibleItemsBySeriesKeys(
            UUID userId,
            boolean sharedVisible,
            Collection<String> normalizedSeriesKeys
    ) {
        if (normalizedSeriesKeys == null || normalizedSeriesKeys.isEmpty()) {
            return List.of();
        }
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
                  AND LOWER(trim(ri.external_ids ->> 'seriesName')) IN (:seriesKeys)
                ORDER BY LOWER(trim(ri.external_ids ->> 'seriesName')) ASC,
                         CASE WHEN (ri.external_ids ->> 'volumeNumber') ~ '^[0-9]+$'
                              THEN CAST(ri.external_ids ->> 'volumeNumber' AS integer)
                              ELSE 2147483647 END ASC,
                         ri.release_date ASC NULLS LAST,
                         LOWER(ri.title) ASC,
                         ri.id ASC
                """;
        Query query = entityManager.createNativeQuery(sql, ReaderItem.class);
        query.setParameter("userId", userId);
        query.setParameter("seriesKeys", normalizedSeriesKeys);
        return query.getResultList();
    }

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
