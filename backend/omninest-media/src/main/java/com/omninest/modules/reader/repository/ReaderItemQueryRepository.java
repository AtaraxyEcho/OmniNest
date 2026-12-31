package com.omninest.modules.reader.repository;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.domain.ReaderReadingStatus;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import jakarta.persistence.Query;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Repository;

/**
 * 阅读条目的服务端动态多维筛选、白名单排序与分面统计仓储。
 *
 * <p>所有用户输入仅通过命名参数绑定，ORDER BY 严格经白名单 switch 映射为常量 SQL 片段，
 * 避免字符串拼接注入风险并充分利用 PostgreSQL 的 pg_trgm 与 JSONB GIN 索引。
 */
@Repository
public class ReaderItemQueryRepository {

    public static final Set<String> ALLOWED_SORT_BY = Set.of(
            "recent_read",
            "updated_at",
            "created_at",
            "title",
            "author",
            "release_date",
            "rating",
            "progress",
            "collection_order"
    );

    @PersistenceContext
    private EntityManager entityManager;

    /**
     * 条目分页筛选参数。
     */
    public record QueryCriteria(
            UUID userId,
            boolean sharedVisible,
            String itemType,
            String contentKind,
            String readerType,
            String escapedQuery,
            boolean bookshelfOnly,
            String readingStatus,
            UUID collectionId,
            String genre,
            String seriesName,
            String spaceType,
            String sortBy,
            String sortDir
    ) {
    }

    /**
     * 分面统计聚合结果。
     */
    public record FacetsAggregate(
            long allCount,
            long unreadCount,
            long readingCount,
            long completedCount,
            List<FacetCount> genres
    ) {
    }

    /**
     * 单项标签计数。
     */
    public record FacetCount(String label, long count) {
    }

    /**
     * 按多维条件与白名单排序分页查询用户可见阅读条目。
     */
    @SuppressWarnings("unchecked")
    public Page<ReaderItem> findFilteredPage(QueryCriteria criteria, Pageable pageable) {
        Map<String, Object> params = new LinkedHashMap<>();
        String fromAndWhere = buildFromAndWhere(criteria, params, true);
        String orderBy = resolveOrderBy(criteria.sortBy(), criteria.sortDir(), criteria.collectionId() != null);

        Query countQuery = entityManager.createNativeQuery("SELECT COUNT(ri.id) " + fromAndWhere);
        bindParams(countQuery, params);
        long total = ((Number) countQuery.getSingleResult()).longValue();
        if (total == 0L) {
            return new PageImpl<>(List.of(), pageable, 0L);
        }

        String selectSql = "SELECT ri.* " + fromAndWhere + " ORDER BY " + orderBy;
        Query dataQuery = entityManager.createNativeQuery(selectSql, ReaderItem.class);
        bindParams(dataQuery, params);
        dataQuery.setFirstResult((int) pageable.getOffset());
        dataQuery.setMaxResults(pageable.getPageSize());
        List<ReaderItem> items = dataQuery.getResultList();
        return new PageImpl<>(items, pageable, total);
    }

    /**
     * 在当前空间/展示类型/书架/书单维度下统计各阅读状态数量与 Top 24 高频标签。
     */
    @SuppressWarnings("unchecked")
    public FacetsAggregate aggregateFacets(
            UUID userId,
            boolean sharedVisible,
            String readerType,
            boolean bookshelfOnly,
            UUID collectionId,
            String spaceType
    ) {
        QueryCriteria baseCriteria = new QueryCriteria(
                userId,
                sharedVisible,
                null,
                null,
                readerType,
                null,
                bookshelfOnly,
                null,
                collectionId,
                null,
                null,
                spaceType,
                null,
                null
        );
        Map<String, Object> params = new LinkedHashMap<>();
        String fromAndWhere = buildFromAndWhere(baseCriteria, params, true);

        String statusSql = """
                SELECT COUNT(ri.id) AS all_cnt,
                       COUNT(CASE WHEN p.id IS NULL OR p.reading_status = 'UNREAD' THEN 1 END) AS unread_cnt,
                       COUNT(CASE WHEN p.reading_status = 'READING' THEN 1 END) AS reading_cnt,
                       COUNT(CASE WHEN p.reading_status = 'COMPLETED' THEN 1 END) AS completed_cnt
                """ + fromAndWhere;
        Query statusQuery = entityManager.createNativeQuery(statusSql);
        bindParams(statusQuery, params);
        Object[] row = (Object[]) statusQuery.getSingleResult();
        long allCount = ((Number) row[0]).longValue();
        long unreadCount = ((Number) row[1]).longValue();
        long readingCount = ((Number) row[2]).longValue();
        long completedCount = ((Number) row[3]).longValue();

        Map<String, Object> genreParams = new LinkedHashMap<>();
        String genreSqlBuilt = buildGenreFacetSql(baseCriteria, genreParams);
        Query genreQuery = entityManager.createNativeQuery(genreSqlBuilt);
        bindParams(genreQuery, genreParams);
        List<Object[]> genreRows = genreQuery.getResultList();
        List<FacetCount> genres = new ArrayList<>(genreRows.size());
        for (Object[] gr : genreRows) {
            String label = gr[0] == null ? "" : gr[0].toString();
            long cnt = ((Number) gr[1]).longValue();
            if (!label.isEmpty() && cnt > 0) {
                genres.add(new FacetCount(label, cnt));
            }
        }
        return new FacetsAggregate(allCount, unreadCount, readingCount, completedCount, genres);
    }

    private String buildGenreFacetSql(QueryCriteria criteria, Map<String, Object> params) {
        StringBuilder from = new StringBuilder();
        StringBuilder where = new StringBuilder();
        appendJoinsAndPredicates(criteria, params, false, from, where);
        from.append(" CROSS JOIN LATERAL jsonb_array_elements_text(")
                .append("CASE WHEN jsonb_typeof(ri.genres -> 'items') = 'array' ")
                .append("THEN ri.genres -> 'items' ELSE '[]'::jsonb END) AS tag_val ");
        where.append(" AND trim(tag_val) <> '' ");
        return "SELECT trim(tag_val) AS label, COUNT(DISTINCT ri.id) AS cnt "
                + from
                + " WHERE "
                + where
                + " GROUP BY trim(tag_val) ORDER BY cnt DESC, label ASC LIMIT 24";
    }

    private String buildFromAndWhere(QueryCriteria criteria, Map<String, Object> params, boolean joinProgress) {
        StringBuilder from = new StringBuilder();
        StringBuilder where = new StringBuilder();
        appendJoinsAndPredicates(criteria, params, joinProgress, from, where);
        return from + " WHERE " + where;
    }

    private void appendJoinsAndPredicates(
            QueryCriteria criteria,
            Map<String, Object> params,
            boolean joinProgress,
            StringBuilder from,
            StringBuilder where
    ) {
        from.append(" FROM omni.reader_items ri ");
        from.append(" JOIN omni.file_nodes f ON ri.file_node_id = f.id ");
        if (joinProgress) {
            from.append(" LEFT JOIN omni.reader_progress p ")
                    .append(" ON p.reader_item_id = ri.id AND p.owner_user_id = :userId ");
        }
        if (criteria.collectionId() != null) {
            from.append(" JOIN omni.reader_collection_items rci ")
                    .append(" ON rci.reader_item_id = ri.id ")
                    .append(" AND rci.collection_id = :collectionId ")
                    .append(" AND rci.owner_user_id = :userId ");
            params.put("collectionId", criteria.collectionId());
        }

        params.put("userId", criteria.userId());
        where.append(" f.is_deleted = false ");

        String normalizedSpace = normalizeUpper(criteria.spaceType());
        if ("PERSONAL".equals(normalizedSpace)) {
            where.append(" AND f.space_type = 'PERSONAL' AND ri.owner_user_id = :userId ");
        } else if ("SHARED".equals(normalizedSpace)) {
            if (!criteria.sharedVisible()) {
                where.append(" AND 1 = 0 ");
            } else {
                where.append(" AND f.space_type = 'SHARED' ");
            }
        } else if (!normalizedSpace.isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的空间筛选值: " + criteria.spaceType());
        } else if (criteria.sharedVisible()) {
            where.append(" AND (ri.owner_user_id = :userId OR f.space_type = 'SHARED') ");
        } else {
            where.append(" AND ri.owner_user_id = :userId ");
        }

        String itemType = normalizeUpper(criteria.itemType());
        if (!itemType.isEmpty()) {
            where.append(" AND UPPER(ri.item_type) = :itemType ");
            params.put("itemType", itemType);
        }

        String contentKind = normalizeUpper(criteria.contentKind());
        if (!contentKind.isEmpty()) {
            where.append(" AND UPPER(ri.content_kind) = :contentKind ");
            params.put("contentKind", contentKind);
        }

        String readerType = normalizeUpper(criteria.readerType());
        if (!readerType.isEmpty()) {
            if ("COMICS".equals(readerType)) {
                where.append(" AND COALESCE(ri.external_ids ->> 'readerType', ")
                        .append("CASE WHEN UPPER(ri.content_kind) = 'COMIC' THEN 'COMIC' ELSE 'BOOK' END) ")
                        .append("IN ('COMIC', 'MANGA') ");
            } else {
                where.append(" AND COALESCE(ri.external_ids ->> 'readerType', ")
                        .append("CASE WHEN UPPER(ri.content_kind) = 'COMIC' THEN 'COMIC' ELSE 'BOOK' END) ")
                        .append("= :readerType ");
                params.put("readerType", readerType);
            }
        }

        if (criteria.escapedQuery() != null && !criteria.escapedQuery().isEmpty()) {
            where.append(" AND (")
                    .append("LOWER(ri.title) LIKE LOWER(CONCAT('%', :query, '%')) ESCAPE '\\' ")
                    .append("OR LOWER(ri.author_name) LIKE LOWER(CONCAT('%', :query, '%')) ESCAPE '\\' ")
                    .append("OR LOWER(ri.publisher) LIKE LOWER(CONCAT('%', :query, '%')) ESCAPE '\\' ")
                    .append("OR LOWER(ri.external_ids ->> 'seriesName') LIKE LOWER(CONCAT('%', :query, '%')) ESCAPE '\\'")
                    .append(") ");
            params.put("query", criteria.escapedQuery());
        }

        if (criteria.bookshelfOnly()) {
            where.append(" AND EXISTS (")
                    .append("SELECT 1 FROM omni.reader_bookshelf b ")
                    .append("WHERE b.owner_user_id = :userId AND b.reader_item_id = ri.id")
                    .append(") ");
        }

        String readingStatus = ReaderReadingStatus.normalizeFilterOrNull(criteria.readingStatus());
        if (readingStatus != null) {
            if (ReaderReadingStatus.UNREAD.equals(readingStatus)) {
                where.append(" AND (p.id IS NULL OR p.reading_status = 'UNREAD') ");
            } else {
                where.append(" AND p.reading_status = :readingStatus ");
                params.put("readingStatus", readingStatus);
            }
        }

        if (criteria.genre() != null && !criteria.genre().isBlank()) {
            where.append(" AND (ri.genres -> 'items') @> CAST(:genreJson AS jsonb) ");
            params.put("genreJson", JsonSupport.toJson(List.of(criteria.genre().trim())));
        }

        if (criteria.seriesName() != null && !criteria.seriesName().isBlank()) {
            where.append(" AND LOWER(trim(ri.external_ids ->> 'seriesName')) = LOWER(:seriesName) ");
            params.put("seriesName", criteria.seriesName().trim());
        }
    }

    private String resolveOrderBy(String rawSortBy, String rawSortDir, boolean hasCollection) {
        String sortBy = rawSortBy == null || rawSortBy.isBlank()
                ? (hasCollection ? "collection_order" : "updated_at")
                : rawSortBy.trim().toLowerCase(Locale.ROOT);
        if (!ALLOWED_SORT_BY.contains(sortBy)) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的排序字段: " + rawSortBy);
        }
        String sortDir = rawSortDir == null || rawSortDir.isBlank()
                ? defaultSortDir(sortBy)
                : rawSortDir.trim().toLowerCase(Locale.ROOT);
        if (!"asc".equals(sortDir) && !"desc".equals(sortDir)) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的排序方向: " + rawSortDir);
        }
        boolean asc = "asc".equals(sortDir);
        return switch (sortBy) {
            case "collection_order" -> hasCollection
                    ? (asc
                    ? "rci.sort_order ASC, rci.added_at DESC, ri.id ASC"
                    : "rci.sort_order DESC, rci.added_at ASC, ri.id ASC")
                    : "ri.updated_at DESC, ri.created_at DESC, ri.id ASC";
            case "recent_read" -> asc
                    ? "COALESCE(CASE WHEN p.reading_status <> 'UNREAD' THEN p.updated_at END, ri.updated_at) ASC, ri.id ASC"
                    : "COALESCE(CASE WHEN p.reading_status <> 'UNREAD' THEN p.updated_at END, ri.updated_at) DESC, ri.id ASC";
            case "created_at" -> asc
                    ? "ri.created_at ASC, ri.id ASC"
                    : "ri.created_at DESC, ri.id ASC";
            case "title" -> asc
                    ? "LOWER(ri.title) ASC, ri.id ASC"
                    : "LOWER(ri.title) DESC, ri.id ASC";
            case "author" -> asc
                    ? "LOWER(ri.author_name) ASC NULLS LAST, LOWER(ri.title) ASC, ri.id ASC"
                    : "LOWER(ri.author_name) DESC NULLS LAST, LOWER(ri.title) DESC, ri.id ASC";
            case "release_date" -> asc
                    ? "ri.release_date ASC NULLS LAST, ri.updated_at DESC, ri.id ASC"
                    : "ri.release_date DESC NULLS LAST, ri.updated_at DESC, ri.id ASC";
            case "rating" -> asc
                    ? "ri.rating ASC NULLS LAST, ri.updated_at DESC, ri.id ASC"
                    : "ri.rating DESC NULLS LAST, ri.updated_at DESC, ri.id ASC";
            case "progress" -> asc
                    ? "COALESCE(p.progress_percent, 0) ASC, ri.updated_at DESC, ri.id ASC"
                    : "COALESCE(p.progress_percent, 0) DESC, ri.updated_at DESC, ri.id ASC";
            default -> asc
                    ? "ri.updated_at ASC, ri.created_at ASC, ri.id ASC"
                    : "ri.updated_at DESC, ri.created_at DESC, ri.id ASC";
        };
    }

    private String defaultSortDir(String sortBy) {
        return switch (sortBy) {
            case "title", "author", "collection_order" -> "asc";
            default -> "desc";
        };
    }

    private String normalizeUpper(String raw) {
        return raw == null ? "" : raw.trim().toUpperCase(Locale.ROOT);
    }

    private void bindParams(Query query, Map<String, Object> params) {
        params.forEach(query::setParameter);
    }
}
