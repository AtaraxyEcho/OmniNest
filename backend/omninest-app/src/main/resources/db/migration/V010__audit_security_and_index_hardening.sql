-- 审计安全与索引加固增量迁移（Wave 3）
-- 1. 清理 file_node_permissions 重复全局权限行并建立唯一部分索引，防止并发写入触发单行查询 500
DELETE FROM "omni"."file_node_permissions" a
USING "omni"."file_node_permissions" b
WHERE a.grantee_user_id IS NULL
  AND b.grantee_user_id IS NULL
  AND a.file_node_id = b.file_node_id
  AND a.ctid < b.ctid;

DROP INDEX IF EXISTS "omni"."idx_file_node_permissions_node_global";

CREATE UNIQUE INDEX IF NOT EXISTS "uq_file_node_permissions_node_global"
    ON "omni"."file_node_permissions" USING btree ("file_node_id" "pg_catalog"."uuid_ops" ASC NULLS LAST)
    WHERE grantee_user_id IS NULL;

-- 2. 清理 media_subtitle_tracks 重复内嵌流索引并建立唯一部分索引
DELETE FROM "omni"."media_subtitle_tracks" a
USING "omni"."media_subtitle_tracks" b
WHERE a.stream_index IS NOT NULL
  AND b.stream_index IS NOT NULL
  AND a.video_item_id = b.video_item_id
  AND a.stream_index = b.stream_index
  AND a.ctid < b.ctid;

CREATE UNIQUE INDEX IF NOT EXISTS "uq_media_subtitle_tracks_video_stream"
    ON "omni"."media_subtitle_tracks" USING btree (
        "video_item_id" "pg_catalog"."uuid_ops" ASC NULLS LAST,
        "stream_index" "pg_catalog"."int4_ops" ASC NULLS LAST
    )
    WHERE stream_index IS NOT NULL;

-- 3. file_content_refs 路径前缀检索使用 text_pattern_ops，避免 LIKE prefix% 退化扫描
CREATE INDEX IF NOT EXISTS "idx_file_content_refs_location_owner_path_pattern"
    ON "omni"."file_content_refs" USING btree (
        "storage_location_id" "pg_catalog"."uuid_ops" ASC NULLS LAST,
        "owner_user_id" "pg_catalog"."uuid_ops" ASC NULLS LAST,
        "relative_path" "pg_catalog"."text_pattern_ops" ASC NULLS LAST
    );

-- 4. 高增长运维表清理与默认排序索引
CREATE INDEX IF NOT EXISTS "idx_file_purge_entries_status_created_at"
    ON "omni"."file_purge_entries" USING btree (
        "status" "pg_catalog"."text_ops" ASC NULLS LAST,
        "created_at" "pg_catalog"."timestamptz_ops" ASC NULLS LAST
    );

CREATE INDEX IF NOT EXISTS "idx_sys_tasks_updated_at_id"
    ON "omni"."sys_tasks" USING btree (
        "updated_at" "pg_catalog"."timestamptz_ops" DESC NULLS LAST,
        "id" "pg_catalog"."uuid_ops" DESC NULLS LAST
    );

CREATE INDEX IF NOT EXISTS "idx_audit_logs_action_created_at"
    ON "omni"."audit_logs" USING btree (
        "action" "pg_catalog"."text_ops" ASC NULLS LAST,
        "created_at" "pg_catalog"."timestamptz_ops" DESC NULLS LAST
    );

CREATE INDEX IF NOT EXISTS "idx_storage_remote_metadata_cache_expires_at"
    ON "omni"."storage_remote_metadata_cache" USING btree (
        "expires_at" "pg_catalog"."timestamptz_ops" ASC NULLS LAST
    );
