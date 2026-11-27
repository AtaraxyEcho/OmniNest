-- V007: 为同步事件留存清理拆分后的双查询补充部分索引与时间序索引，避免全表扫描

CREATE INDEX IF NOT EXISTS idx_sync_events_unpublished_seq
    ON omni.sync_events (sequence_no)
    WHERE publish_status <> 'PUBLISHED';

CREATE INDEX IF NOT EXISTS idx_sync_events_created_seq
    ON omni.sync_events (created_at, sequence_no);
