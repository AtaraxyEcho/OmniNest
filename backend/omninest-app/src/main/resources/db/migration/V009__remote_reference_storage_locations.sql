ALTER TABLE "omni"."storage_locations"
    DROP CONSTRAINT IF EXISTS "chk_storage_locations_provider";

ALTER TABLE "omni"."storage_locations"
    ADD COLUMN IF NOT EXISTS "external_account_id" uuid,
    ADD COLUMN IF NOT EXISTS "direct_accessible" bool NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS "presign_ttl_seconds" int4 NOT NULL DEFAULT 7200;

ALTER TABLE "omni"."storage_locations"
    ADD CONSTRAINT "chk_storage_locations_provider" CHECK (
        provider_type IN ('LOCAL_FILESYSTEM', 'S3_EXTERNAL', 'RCLONE_EXTERNAL')
    ),
    ADD CONSTRAINT "chk_storage_locations_remote_binding" CHECK (
        (provider_type = 'LOCAL_FILESYSTEM' AND external_account_id IS NULL)
        OR (provider_type <> 'LOCAL_FILESYSTEM' AND external_account_id IS NOT NULL)
    ),
    ADD CONSTRAINT "chk_storage_locations_presign_ttl" CHECK (
        presign_ttl_seconds BETWEEN 300 AND 21600
    );

CREATE INDEX IF NOT EXISTS "idx_storage_locations_external_account"
    ON "omni"."storage_locations" ("external_account_id")
    WHERE "external_account_id" IS NOT NULL;

ALTER TABLE "omni"."file_content_refs"
    ADD COLUMN IF NOT EXISTS "provider_object_id" varchar(256),
    ADD COLUMN IF NOT EXISTS "promoted_to_managed" bool NOT NULL DEFAULT false;

CREATE INDEX IF NOT EXISTS "idx_file_content_refs_provider_object"
    ON "omni"."file_content_refs" ("storage_location_id", "provider_object_id")
    WHERE "provider_object_id" IS NOT NULL;
