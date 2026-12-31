-- Photos & Music 全量审查性能索引加固：
-- 1. photo_items JSONB contentHash 表达式部分索引（消除扫描/导入 O(N^2) 全表扫描）
-- 2. photo_items 活动有效日期/创建时间带 id 决胜列部分索引、相册排序索引与内容标签反查索引
-- 3. music_tracks 默认排序、共享空间专辑/歌手外键、播放历史清理与忽略大小写查找索引

CREATE INDEX IF NOT EXISTS idx_photo_items_owner_content_hash
    ON omni.photo_items (owner_user_id, lower(provider_metadata ->> 'contentHash'))
    WHERE deleted_at IS NULL AND provider_metadata ? 'contentHash';

CREATE INDEX IF NOT EXISTS idx_photo_items_owner_active_effective_id
    ON omni.photo_items (owner_user_id, COALESCE(date_taken, created_at) DESC, id ASC)
    WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_photo_items_owner_active_created_id
    ON omni.photo_items (owner_user_id, created_at DESC, id ASC)
    WHERE deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_photo_album_items_album_sort
    ON omni.photo_album_items (album_id, sort_order ASC, id ASC);

CREATE INDEX IF NOT EXISTS idx_photo_content_labels_owner_state_code
    ON omni.photo_content_labels (owner_user_id, state, label_code, photo_id);

CREATE INDEX IF NOT EXISTS idx_music_tracks_owner_created_id
    ON omni.music_tracks (owner_user_id, created_at DESC, id ASC);

CREATE INDEX IF NOT EXISTS idx_music_tracks_album_id
    ON omni.music_tracks (album_id)
    WHERE album_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_music_tracks_artist_id
    ON omni.music_tracks (artist_id)
    WHERE artist_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_music_play_history_played_at
    ON omni.music_play_history (played_at);

CREATE INDEX IF NOT EXISTS idx_music_artists_owner_lower_name
    ON omni.music_artists (owner_user_id, lower(name));

CREATE INDEX IF NOT EXISTS idx_music_albums_owner_lower_title
    ON omni.music_albums (owner_user_id, lower(title));
