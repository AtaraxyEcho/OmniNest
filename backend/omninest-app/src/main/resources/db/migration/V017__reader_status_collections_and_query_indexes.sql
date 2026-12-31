-- Reader Phase A: 用户级显式阅读状态、自定义书单（Collections）与服务端多维检索/筛选索引。

-- 1. 扩展 omni.reader_progress：用户级显式阅读状态（纯 3 态：UNREAD / READING / COMPLETED）与手动锁定标记。
ALTER TABLE "omni"."reader_progress"
    ADD COLUMN IF NOT EXISTS "reading_status" varchar(24) NOT NULL DEFAULT 'UNREAD',
    ADD COLUMN IF NOT EXISTS "status_manual" boolean NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS "started_at" timestamptz(6),
    ADD COLUMN IF NOT EXISTS "completed_at" timestamptz(6),
    ADD COLUMN IF NOT EXISTS "status_updated_at" timestamptz(6);

COMMENT ON COLUMN "omni"."reader_progress"."reading_status" IS '用户级阅读状态：UNREAD（未读）/ READING（在读）/ COMPLETED（已读完）';
COMMENT ON COLUMN "omni"."reader_progress"."status_manual" IS '是否为手动锁定状态，防止已读完书籍回翻参考页时被自动退回在读';
COMMENT ON COLUMN "omni"."reader_progress"."started_at" IS '首次开始阅读时刻';
COMMENT ON COLUMN "omni"."reader_progress"."completed_at" IS '标记或达到已读完的时刻';
COMMENT ON COLUMN "omni"."reader_progress"."status_updated_at" IS '阅读状态最近一次变更时刻';

-- 存量进度按统一 90% 完读口径安全回填（progress_percent 存储为 0~1 比例）。
UPDATE "omni"."reader_progress"
   SET "reading_status" = CASE
           WHEN "progress_percent" >= 0.90 THEN 'COMPLETED'
           WHEN "progress_percent" > 0     THEN 'READING'
           ELSE 'UNREAD'
       END,
       "started_at" = CASE
           WHEN "progress_percent" > 0 THEN COALESCE("started_at", "created_at")
           ELSE "started_at"
       END,
       "completed_at" = CASE
           WHEN "progress_percent" >= 0.90 THEN COALESCE("completed_at", "updated_at")
           ELSE "completed_at"
       END,
       "status_updated_at" = COALESCE("status_updated_at", "updated_at")
 WHERE "status_updated_at" IS NULL;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
          FROM pg_constraint
         WHERE conname = 'chk_reader_progress_reading_status'
           AND connamespace = 'omni'::regnamespace
    ) THEN
        ALTER TABLE "omni"."reader_progress"
            ADD CONSTRAINT "chk_reader_progress_reading_status"
            CHECK ("reading_status" IN ('UNREAD', 'READING', 'COMPLETED'));
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS "idx_reader_progress_owner_status_updated"
    ON "omni"."reader_progress" ("owner_user_id", "reading_status", "updated_at" DESC);

-- 2. 新建用户自定义书单表 omni.reader_collections。
CREATE TABLE IF NOT EXISTS "omni"."reader_collections" (
    "id" uuid NOT NULL DEFAULT gen_random_uuid(),
    "owner_user_id" uuid NOT NULL,
    "name" varchar(120) NOT NULL,
    "description" varchar(500),
    "icon" varchar(40),
    "accent_color" varchar(16),
    "sort_order" int4 NOT NULL DEFAULT 0,
    "is_pinned" boolean NOT NULL DEFAULT false,
    "created_at" timestamptz(6) NOT NULL DEFAULT now(),
    "updated_at" timestamptz(6) NOT NULL DEFAULT now(),
    "version" int8 NOT NULL DEFAULT 0,
    CONSTRAINT "pk_reader_collections" PRIMARY KEY ("id")
);

COMMENT ON TABLE "omni"."reader_collections" IS '用户自定义书单/收藏集表';
COMMENT ON COLUMN "omni"."reader_collections"."is_pinned" IS '是否置顶展示';

CREATE UNIQUE INDEX IF NOT EXISTS "uk_reader_collections_owner_lower_name"
    ON "omni"."reader_collections" ("owner_user_id", lower("name"));

CREATE INDEX IF NOT EXISTS "idx_reader_collections_owner_order"
    ON "omni"."reader_collections" ("owner_user_id", "is_pinned" DESC, "sort_order" ASC, "updated_at" DESC);

-- 3. 新建书单条目映射表 omni.reader_collection_items。
CREATE TABLE IF NOT EXISTS "omni"."reader_collection_items" (
    "id" uuid NOT NULL DEFAULT gen_random_uuid(),
    "collection_id" uuid NOT NULL,
    "owner_user_id" uuid NOT NULL,
    "reader_item_id" uuid NOT NULL,
    "sort_order" int4 NOT NULL DEFAULT 0,
    "added_at" timestamptz(6) NOT NULL DEFAULT now(),
    CONSTRAINT "pk_reader_collection_items" PRIMARY KEY ("id")
);

COMMENT ON TABLE "omni"."reader_collection_items" IS '用户自定义书单条目映射表';

CREATE UNIQUE INDEX IF NOT EXISTS "uk_reader_collection_items_collection_item"
    ON "omni"."reader_collection_items" ("collection_id", "reader_item_id");

CREATE INDEX IF NOT EXISTS "idx_reader_collection_items_owner_item"
    ON "omni"."reader_collection_items" ("owner_user_id", "reader_item_id");

CREATE INDEX IF NOT EXISTS "idx_reader_collection_items_collection_order"
    ON "omni"."reader_collection_items" ("collection_id", "sort_order" ASC, "added_at" DESC);

CREATE INDEX IF NOT EXISTS "idx_reader_collection_items_item"
    ON "omni"."reader_collection_items" ("reader_item_id");

-- 4. 阅读条目服务端标签/系列/出版社检索加速索引（title 与 author_name 的 pg_trgm 索引已在 V001 创建）。
CREATE INDEX IF NOT EXISTS "idx_reader_items_genres_items_gin"
    ON "omni"."reader_items" USING gin (("genres" -> 'items') jsonb_path_ops);

CREATE INDEX IF NOT EXISTS "idx_reader_items_series_name"
    ON "omni"."reader_items" (lower("external_ids" ->> 'seriesName'))
    WHERE "external_ids" ? 'seriesName';

CREATE INDEX IF NOT EXISTS "idx_reader_items_publisher_trgm"
    ON "omni"."reader_items" USING gin (lower("publisher") "public"."gin_trgm_ops")
    WHERE "publisher" IS NOT NULL;
