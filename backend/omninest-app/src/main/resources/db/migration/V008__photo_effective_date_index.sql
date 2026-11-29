CREATE INDEX "idx_photo_items_owner_effective_date"
    ON "omni"."photo_items" ("owner_user_id", (COALESCE("date_taken", "created_at")) DESC);
