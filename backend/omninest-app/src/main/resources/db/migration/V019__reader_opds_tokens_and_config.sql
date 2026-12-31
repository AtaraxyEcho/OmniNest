-- Phase C: OPDS 独立作用域应用令牌表与运行时配置项（默认关闭，仅通过独立 OPDS 令牌访问，绝不放行主密码）。
CREATE TABLE IF NOT EXISTS "omni"."reader_opds_tokens" (
  "id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "owner_user_id" uuid NOT NULL,
  "label" varchar(120) NOT NULL,
  "token_prefix" varchar(24) NOT NULL,
  "token_hash" varchar(128) NOT NULL,
  "last_used_at" timestamptz(6),
  "expires_at" timestamptz(6),
  "revoked_at" timestamptz(6),
  "created_at" timestamptz(6) NOT NULL DEFAULT now(),
  CONSTRAINT "pk_reader_opds_tokens" PRIMARY KEY ("id")
);

COMMENT ON TABLE "omni"."reader_opds_tokens" IS '阅读器 OPDS 独立作用域访问令牌（仅存储前缀与 SHA-256 摘要，支持吊销与过期）';

CREATE INDEX IF NOT EXISTS "idx_reader_opds_tokens_owner_revoked"
  ON "omni"."reader_opds_tokens" ("owner_user_id", "revoked_at", "created_at" DESC);

CREATE INDEX IF NOT EXISTS "idx_reader_opds_tokens_prefix"
  ON "omni"."reader_opds_tokens" ("token_prefix");

INSERT INTO omni.config_entries (
    config_key,
    config_value,
    value_type,
    category,
    refresh_scope,
    description,
    is_sensitive
) VALUES
    ('reader.opds.enabled', 'false', 'BOOLEAN', 'reader', 'HOT', '是否启用 OPDS 1.2 / 2.0 外部电子书目录服务（默认关闭，强制使用独立 OPDS 令牌）', false),
    ('reader.opds.page-size', '50', 'NUMBER', 'reader', 'HOT', 'OPDS 目录单页返回条目数上限（10-200）', false)
ON CONFLICT (config_key) DO NOTHING;
