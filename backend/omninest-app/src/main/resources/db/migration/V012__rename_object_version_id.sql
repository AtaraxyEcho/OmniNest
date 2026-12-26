-- 将 file_versions 与 file_purge_entries 中遗留的 minio_version_id 列去厂商化重命名为 object_version_id。
-- PostgreSQL 会自动同步 uq_file_purge_entries_object 表达式索引的列引用。

ALTER TABLE "omni"."file_versions"
    RENAME COLUMN "minio_version_id" TO "object_version_id";

COMMENT ON COLUMN "omni"."file_versions"."object_version_id" IS '对象存储版本ID';

ALTER TABLE "omni"."file_purge_entries"
    RENAME COLUMN "minio_version_id" TO "object_version_id";

COMMENT ON COLUMN "omni"."file_purge_entries"."object_version_id" IS '待删除的对象存储版本ID';
