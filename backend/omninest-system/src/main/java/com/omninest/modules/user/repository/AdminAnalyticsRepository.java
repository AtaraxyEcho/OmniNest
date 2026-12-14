package com.omninest.modules.user.repository;

import jakarta.persistence.EntityManager;
import jakarta.persistence.Query;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Repository;

/**
 * 管理后台分析数据仓库 — 时序指标查询（PostgreSQL generate_series 等特有函数，使用原生 SQL）。
 */
@Repository
@RequiredArgsConstructor
public class AdminAnalyticsRepository {
    private final EntityManager entityManager;

    /**
     * 近 N 天每日新增用户数（空日期补零）。
     *
     * <p>分桶必须按实例配置时区，与任务趋势图一致；按会话时区（UTC）切分时，
     * 东八区凌晨 0-8 点的新增用户会被算进前一日，三张图横轴错位一天。</p>
     */
    @SuppressWarnings("unchecked")
    public List<Object[]> dailyUserGrowth(int days, String zoneId) {
        Query query = entityManager.createNativeQuery("""
                select to_char(series_day, 'YYYY-MM-DD') as date, coalesce(cnt, 0) as value
                from generate_series(
                    date_trunc('day', now() AT TIME ZONE :zoneId) - make_interval(days => :days - 1),
                    date_trunc('day', now() AT TIME ZONE :zoneId),
                    interval '1 day'
                ) series_day
                left join (
                    select date_trunc('day', created_at AT TIME ZONE :zoneId) as d, count(*) as cnt
                    from omni.auth_users
                    where created_at >= now() - make_interval(days => :days)
                    group by d
                ) t on t.d = series_day
                order by series_day
                """);
        query.setParameter("days", days);
        query.setParameter("zoneId", zoneId);
        return query.getResultList();
    }

    /**
     * 近 N 个本地自然日新增的文件节点数（空日期补零）。
     *
     * <p>按文件节点统计可包含本地上传与外部导入，并排除系统生成的派生文件；
     * 不依赖不可逆的对象存储事件日志，也不会把目录计入上传量。</p>
     */
    @SuppressWarnings("unchecked")
    public List<Object[]> dailyUploads(int days, String zoneId) {
        Query query = entityManager.createNativeQuery("""
                select to_char(series_day, 'YYYY-MM-DD') as date, coalesce(cnt, 0) as value
                from generate_series(
                    date_trunc('day', now() AT TIME ZONE :zoneId) - make_interval(days => :days - 1),
                    date_trunc('day', now() AT TIME ZONE :zoneId),
                    interval '1 day'
                ) series_day
                left join (
                    select date_trunc('day', created_at AT TIME ZONE :zoneId) as d,
                           count(*) as cnt
                    from omni.file_nodes
                    where created_at >= (
                              date_trunc('day', now() AT TIME ZONE :zoneId)
                              - make_interval(days => :days - 1)
                          ) AT TIME ZONE :zoneId
                      and node_type = 'FILE'
                      and (source_type is null or source_type not in ('DERIVED', 'LOCAL_FILESYSTEM', 'EXTERNAL'))
                    group by d
                ) t on t.d = series_day
                order by series_day
                """);
        query.setParameter("days", days);
        query.setParameter("zoneId", zoneId);
        return query.getResultList();
    }

    /**
     * 近 N 天每日任务状态分布（空日期补零）。
     */
    @SuppressWarnings("unchecked")
    public List<Object[]> dailyTaskThroughput(int days, String zoneId) {
        // 分桶按实例配置时区：会话时区通常是 UTC，直接 date_trunc 会让每日边界错位。
        Query query = entityManager.createNativeQuery("""
                select to_char(series_day, 'YYYY-MM-DD') as date,
                       coalesce(completed, 0) as completed,
                       coalesce(failed, 0) as failed,
                       coalesce(running, 0) as running
                from generate_series(
                    date_trunc('day', now() AT TIME ZONE :zoneId) - make_interval(days => :days - 1),
                    date_trunc('day', now() AT TIME ZONE :zoneId),
                    interval '1 day'
                ) series_day
                left join (
                    select date_trunc('day', updated_at AT TIME ZONE :zoneId) as d,
                           count(*) filter (where status = 'COMPLETED') as completed,
                           count(*) filter (where status = 'FAILED' or status = 'DLQ') as failed,
                           count(*) filter (where status = 'RUNNING') as running
                    from omni.sys_tasks
                    where updated_at >= now() - make_interval(days => :days)
                    group by d
                ) t on t.d = series_day
                order by series_day
                """);
        query.setParameter("days", days);
        query.setParameter("zoneId", zoneId);
        return query.getResultList();
    }

    /**
     * 近 N 天每日累计存储量（字节），空日期沿用前一日值。
     *
     * <p>与新增用户、任务吞吐同口径按实例时区切分自然日。</p>
     */
    @SuppressWarnings("unchecked")
    public List<Object[]> dailyStorageGrowth(int days, String zoneId) {
        Query query = entityManager.createNativeQuery("""
                with baseline as (
                    select coalesce(sum(size_bytes), 0) as bytes
                    from omni.file_objects
                    where (created_at AT TIME ZONE :zoneId)
                          < date_trunc('day', now() AT TIME ZONE :zoneId) - make_interval(days => :days - 1)
                ),
                daily as (
                    select date_trunc('day', created_at AT TIME ZONE :zoneId) as d,
                           coalesce(sum(size_bytes), 0) as bytes
                    from omni.file_objects
                    where (created_at AT TIME ZONE :zoneId)
                          >= date_trunc('day', now() AT TIME ZONE :zoneId) - make_interval(days => :days - 1)
                    group by d
                ),
                calendar as (
                    select generate_series(
                        date_trunc('day', now() AT TIME ZONE :zoneId) - make_interval(days => :days - 1),
                        date_trunc('day', now() AT TIME ZONE :zoneId),
                        interval '1 day'
                    ) as series_day
                )
                select to_char(cal.series_day, 'YYYY-MM-DD') as date,
                       (select bytes from baseline)
                           + sum(coalesce(d.bytes, 0)) over (order by cal.series_day) as value
                from calendar cal
                left join daily d on d.d = cal.series_day
                order by cal.series_day
                """);
        query.setParameter("days", days);
        query.setParameter("zoneId", zoneId);
        return query.getResultList();
    }
}
