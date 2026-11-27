-- V006: 上传会话共享配额释放防重标记 + 高增长表缺失部分索引补齐与冗余前缀索引清理

-- 1. 共享空间上传预留单次释放守卫：终态已完成/已取消/已拒绝/已过期的历史共享会话回填为 TRUE
ALTER TABLE omni.file_upload_sessions
    ADD COLUMN IF NOT EXISTS shared_quota_released BOOLEAN NOT NULL DEFAULT FALSE;

UPDATE omni.file_upload_sessions
   SET shared_quota_released = TRUE
 WHERE space_type = 'SHARED'
   AND status IN ('COMPLETED', 'REJECTED', 'CANCELLED', 'EXPIRED');

-- 2. sys_task_dispatches 轮询索引收敛为部分索引（保持原名兼容基线守卫），并补齐已发布记录归档清理索引
DROP INDEX IF EXISTS omni.idx_sys_task_dispatches_available;
CREATE INDEX IF NOT EXISTS idx_sys_task_dispatches_available
    ON omni.sys_task_dispatches (status, next_attempt_at)
    WHERE status IN ('PENDING', 'PUBLISHING');

CREATE INDEX IF NOT EXISTS idx_sys_task_dispatches_published_at
    ON omni.sys_task_dispatches (published_at, id)
    WHERE status = 'PUBLISHED';

-- 3. notification_messages 已读留存清理部分索引
CREATE INDEX IF NOT EXISTS idx_notification_messages_read_created_at
    ON omni.notification_messages (created_at, id)
    WHERE read_at IS NOT NULL;

-- 4. 清理被复合索引前缀完全覆盖的 3 个冗余单列索引
DROP INDEX IF EXISTS omni.idx_sys_tasks_owner;
DROP INDEX IF EXISTS omni.idx_sys_tasks_status;
DROP INDEX IF EXISTS omni.idx_user_prefs_owner;
