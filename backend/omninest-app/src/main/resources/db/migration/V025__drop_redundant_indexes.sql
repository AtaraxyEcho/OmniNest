-- 删除在后续迁移中被更宽前缀索引或唯一约束完全覆盖的冗余 B-tree 索引，降低写入放大。
DROP INDEX IF EXISTS omni.idx_metadata_cache_account_path;
DROP INDEX IF EXISTS omni.idx_photo_album_items_album;
DROP INDEX IF EXISTS omni.idx_photo_favorites_owner;
DROP INDEX IF EXISTS omni.idx_photo_items_owner;
DROP INDEX IF EXISTS omni.idx_reading_sessions_item;
DROP INDEX IF EXISTS omni.idx_reading_sessions_user;
