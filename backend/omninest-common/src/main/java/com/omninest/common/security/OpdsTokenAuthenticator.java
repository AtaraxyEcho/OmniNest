package com.omninest.common.security;

import java.util.Optional;
import java.util.UUID;

/**
 * OPDS 独立应用令牌认证端口。
 *
 * <p>位于 {@code omninest-common} 以隔离基础设施安全链与阅读器业务模块：
 * 基础设施仅调用此端口核验 HTTP Basic 凭据，严禁触碰主登录密码或依赖媒体模块实现。</p>
 *
 * @author OmniNest
 */
public interface OpdsTokenAuthenticator {

    /**
     * 返回 OPDS 目录服务当前是否在运行时配置中心启用。
     */
    boolean isOpdsEnabled();

    /**
     * 校验 HTTP Basic 提供的用户名与独立 OPDS 令牌。
     *
     * @param username 用户名
     * @param rawToken 用户生成的 OPDS 应用令牌明文
     * @return 校验通过返回只读 OPDS 主体，失败返回空
     */
    Optional<OpdsPrincipal> authenticate(String username, String rawToken);

    /**
     * 已认证的 OPDS 只读访问主体。
     *
     * @param userId   用户 ID
     * @param username 用户名
     * @param tokenId  命中的 OPDS 令牌 ID
     */
    record OpdsPrincipal(UUID userId, String username, UUID tokenId) {
    }
}
