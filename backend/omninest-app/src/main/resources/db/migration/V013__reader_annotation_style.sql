-- 阅读批注新增样式列：支持 highlight（荧光高亮）、underline（直线下划线）、wavy（波浪下划线），
-- 历史存量记录默认回落为 highlight，保持向后兼容。
ALTER TABLE "omni"."reader_annotations"
  ADD COLUMN IF NOT EXISTS "style" varchar(16) NOT NULL DEFAULT 'highlight';

COMMENT ON COLUMN "omni"."reader_annotations"."style" IS '批注样式：highlight / underline / wavy';
