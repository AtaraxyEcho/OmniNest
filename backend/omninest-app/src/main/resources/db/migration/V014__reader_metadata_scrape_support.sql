-- 阅读条目新增元数据状态与来源列，支撑本地全量提取与多源在线刮削状态机。
ALTER TABLE "omni"."reader_items"
  ADD COLUMN IF NOT EXISTS "metadata_status" varchar(24) NOT NULL DEFAULT 'PENDING',
  ADD COLUMN IF NOT EXISTS "metadata_scraped_at" timestamptz(6),
  ADD COLUMN IF NOT EXISTS "metadata_source" varchar(64);

COMMENT ON COLUMN "omni"."reader_items"."metadata_status" IS '元数据状态：PENDING / LOCAL_EXTRACTED / MATCHED / UNMATCHED / FAILED / MANUAL';
COMMENT ON COLUMN "omni"."reader_items"."metadata_scraped_at" IS '最近一次在线刮削完成时间';
COMMENT ON COLUMN "omni"."reader_items"."metadata_source" IS '最近一次元数据来源：LOCAL_EPUB / LOCAL_COMICINFO / LOCAL_PDF / LOCAL_TXT / GOOGLE_BOOKS / BANGUMI / OPEN_LIBRARY / CUSTOM / MANUAL';

CREATE INDEX IF NOT EXISTS "idx_reader_items_owner_metadata_status"
  ON "omni"."reader_items" ("owner_user_id", "metadata_status", "updated_at" DESC);

-- 阅读本地元数据提取与多源在线刮削运行时配置项（国内直连安全默认值：Bangumi 开启，Google Books / Open Library 默认关闭按需配代理开启）。
INSERT INTO omni.config_entries (
    config_key,
    config_value,
    value_type,
    category,
    refresh_scope,
    description,
    is_sensitive
) VALUES
    ('reader.local-metadata.extract-intro-chapter', 'true', 'BOOLEAN', 'reader', 'HOT', 'EPUB OPF 缺失简介时是否扫描前3节内明确题为内容简介的页面作为兜底', false),
    ('reader.scrape.enabled', 'false', 'BOOLEAN', 'reader', 'HOT', '是否启用阅读器在线元数据刮削', false),
    ('reader.scrape.auto-on-import', 'false', 'BOOLEAN', 'reader', 'HOT', '导入并提取本地元数据后仍缺少简介时是否自动排队在线刮削', false),
    ('reader.scrape.proxy-url', '', 'STRING', 'reader', 'HOT', '阅读刮削出站代理，如 http://127.0.0.1:7897（留空直连）', false),
    ('reader.scrape.bangumi.enabled', 'true', 'BOOLEAN', 'reader', 'HOT', '是否启用 Bangumi 书籍/漫画刮削（国内直连可用）', false),
    ('reader.scrape.bangumi.url', 'https://api.bgm.tv', 'STRING', 'reader', 'HOT', 'Bangumi API 基础地址', false),
    ('reader.scrape.google-books.enabled', 'false', 'BOOLEAN', 'reader', 'HOT', '是否启用 Google Books 刮削（国内需配置代理或反代地址）', false),
    ('reader.scrape.google-books.url', 'https://www.googleapis.com/books/v1', 'STRING', 'reader', 'HOT', 'Google Books API 基础地址', false),
    ('reader.scrape.google-books.api-key', '', 'STRING', 'reader', 'HOT', 'Google Books API Key（可选）', true),
    ('reader.scrape.open-library.enabled', 'false', 'BOOLEAN', 'reader', 'HOT', '是否启用 Open Library 刮削（外版书开源兜底）', false),
    ('reader.scrape.open-library.url', 'https://openlibrary.org', 'STRING', 'reader', 'HOT', 'Open Library API 基础地址', false),
    ('reader.scrape.custom.base-url', '', 'STRING', 'reader', 'HOT', '自定义图书元数据聚合网关基础地址（可选）', false),
    ('reader.scrape.custom.api-key', '', 'STRING', 'reader', 'HOT', '自定义图书元数据聚合网关鉴权密钥（可选）', true)
ON CONFLICT (config_key) DO NOTHING;
