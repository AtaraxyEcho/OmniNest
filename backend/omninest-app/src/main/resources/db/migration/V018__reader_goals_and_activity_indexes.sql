-- Reader Phase B: 个人阅读目标表（每日/每周/年度目标）与单书活动/年度热力图会话复合索引。

CREATE TABLE IF NOT EXISTS "omni"."reader_reading_goals" (
    "id" uuid NOT NULL DEFAULT gen_random_uuid(),
    "owner_user_id" uuid NOT NULL,
    "daily_minutes_target" int4 NOT NULL DEFAULT 30,
    "weekly_minutes_target" int4 NOT NULL DEFAULT 210,
    "yearly_books_target" int4 NOT NULL DEFAULT 12,
    "updated_at" timestamptz(6) NOT NULL DEFAULT now(),
    "version" int8 NOT NULL DEFAULT 0,
    CONSTRAINT "pk_reader_reading_goals" PRIMARY KEY ("id"),
    CONSTRAINT "chk_reader_reading_goals_daily" CHECK ("daily_minutes_target" BETWEEN 5 AND 720),
    CONSTRAINT "chk_reader_reading_goals_weekly" CHECK ("weekly_minutes_target" BETWEEN 15 AND 5040),
    CONSTRAINT "chk_reader_reading_goals_yearly" CHECK ("yearly_books_target" BETWEEN 1 AND 1000)
);

COMMENT ON TABLE "omni"."reader_reading_goals" IS '用户个人阅读目标配置表（每日分钟、每周分钟、年度完本数）';

CREATE UNIQUE INDEX IF NOT EXISTS "uk_reader_reading_goals_owner"
    ON "omni"."reader_reading_goals" ("owner_user_id");

CREATE INDEX IF NOT EXISTS "idx_reader_sessions_owner_item_started"
    ON "omni"."reader_reading_sessions" ("owner_user_id", "reader_item_id", "started_at" DESC);

CREATE INDEX IF NOT EXISTS "idx_reader_sessions_owner_started"
    ON "omni"."reader_reading_sessions" ("owner_user_id", "started_at" DESC);
