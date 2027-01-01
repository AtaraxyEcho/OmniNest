package com.omninest.common.security;

import java.util.UUID;

/**
 * 管理端写操作的实时撤权复核端口。
 *
 * <p>控制器与跨模块写入口只依赖本端口，具体实现由用户模块提供；这样既能在
 * 每次敏感写入前复核数据库中的当前角色，又不会让各业务 Feature 反向依赖 user
 * 模块形成依赖环。</p>
 *
 * @author OmniNest
 */
public interface FreshAdminActorVerifier {

    /**
     * 校验操作者当前仍是可用的管理员。
     *
     * @param actorUserId 操作者用户标识
     */
    void requireFreshAdminActor(UUID actorUserId);

    /**
     * 校验操作者当前仍具备指定管理权限（超级管理员直接放行）。
     *
     * <p>防止只拥有局部管理权限或已被撤销单项管理权限的账号凭旧 JWT 越权写入其他管理域。</p>
     *
     * @param actorUserId 操作者用户标识
     * @param requiredPermission 所需权限编码
     */
    default void requireFreshAdminActor(UUID actorUserId, String requiredPermission) {
        requireFreshAdminActor(actorUserId);
    }

    /**
     * 校验操作者当前仍是数据库中的有效超级管理员。
     *
     * <p>用于保护配置中心集成秘钥、SMTP 测试发信等仅允许超级管理员操作的入口，
     * 避免已降权的超级管理员在访问令牌过期前继续执行高危写操作。</p>
     *
     * @param actorUserId 操作者用户标识
     */
    default void requireFreshSuperAdmin(UUID actorUserId) {
        requireFreshAdminActor(actorUserId);
    }
}
