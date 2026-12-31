-- ============================================================================
-- V020: Video 模块高影响索引补齐、活跃扫描唯一约束与冗余索引清理
-- ============================================================================

-- 1. 补齐非 owner 前导的播放进度清理索引（删除共享/公共视频条目时避免全表扫描）。
CREATE INDEX IF NOT EXISTS "idx_media_playback_progresses_type_key"
  ON "omni"."media_playback_progresses" USING btree ("media_type", "media_key");

-- 2. 补齐非 owner 前导的剧集分集查询索引（剧集/季详情页 OR 可见性查询走索引定位）。
CREATE INDEX IF NOT EXISTS "idx_media_video_items_series_season_ep"
  ON "omni"."media_video_items" USING btree ("series_id", "season_number", "episode_number")
  WHERE "series_id" IS NOT NULL;

-- 3. 补齐单集标题 pg_trgm 索引，与 media_movies / media_tv_series 搜索索引对齐。
CREATE INDEX IF NOT EXISTS "idx_media_tv_episodes_title_trgm"
  ON "omni"."media_tv_episodes" USING gin (lower("title") "public"."gin_trgm_ops");

-- 4. 收敛历史遗留的同来源多条活跃扫描记录，避免创建唯一部分索引时因旧脏数据失败。
WITH ranked_active_runs AS (
  SELECT
    "id",
    ROW_NUMBER() OVER (
      PARTITION BY "library_source_id"
      ORDER BY "created_at" DESC, "id" DESC
    ) AS rn
  FROM "omni"."media_scan_runs"
  WHERE "library_source_id" IS NOT NULL
    AND "status" IN ('QUEUED', 'DISCOVERING', 'APPLYING')
)
UPDATE "omni"."media_scan_runs" AS r
SET
  "status" = 'CANCELLED',
  "finished_at" = COALESCE(r."finished_at", NOW()),
  "updated_at" = NOW()
FROM ranked_active_runs AS d
WHERE r."id" = d."id"
  AND d.rn > 1;

-- 5. 防止同一影视库来源并发触发多个活跃发现/入库运行。
CREATE UNIQUE INDEX IF NOT EXISTS "uq_media_scan_runs_active_source"
  ON "omni"."media_scan_runs" ("library_source_id")
  WHERE "library_source_id" IS NOT NULL AND "status" IN ('QUEUED', 'DISCOVERING', 'APPLYING');

-- 6. 清理 V001 中已被唯一约束完全覆盖的三条冗余索引，减少写放大。
DROP INDEX IF EXISTS "omni"."idx_media_tv_seasons_series_number";
DROP INDEX IF EXISTS "omni"."idx_media_watch_history_owner_item";
DROP INDEX IF EXISTS "omni"."idx_media_library_access_source";
