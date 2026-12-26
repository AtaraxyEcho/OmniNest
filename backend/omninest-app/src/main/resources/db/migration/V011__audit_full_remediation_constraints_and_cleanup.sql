-- 全量审查收口增量迁移（唯一约束、前缀检索索引与历史死表清理）
-- 1. 清理 storage_remote_metadata_cache 重复缓存行并建立 (external_account_id, remote_path) 唯一索引
DELETE FROM "omni"."storage_remote_metadata_cache" a
USING "omni"."storage_remote_metadata_cache" b
WHERE a.external_account_id = b.external_account_id
  AND a.remote_path = b.remote_path
  AND a.ctid < b.ctid;

CREATE UNIQUE INDEX IF NOT EXISTS "uq_storage_remote_metadata_cache_account_path"
    ON "omni"."storage_remote_metadata_cache" USING btree (
        "external_account_id" "pg_catalog"."uuid_ops" ASC NULLS LAST,
        "remote_path" "pg_catalog"."text_ops" ASC NULLS LAST
    );

-- 2. media_playback_progresses.media_key 补充 text_pattern_ops 前缀索引，避免前缀 LIKE 退化全表扫描
CREATE INDEX IF NOT EXISTS "idx_media_playback_progresses_owner_media_key_pattern"
    ON "omni"."media_playback_progresses" USING btree (
        "owner_user_id" "pg_catalog"."uuid_ops" ASC NULLS LAST,
        "media_key" "pg_catalog"."text_pattern_ops" ASC NULLS LAST
    );

-- 3. 清理已无任何生产代码或仓储引用的历史遗留死表
DROP TABLE IF EXISTS "omni"."file_move_records";
