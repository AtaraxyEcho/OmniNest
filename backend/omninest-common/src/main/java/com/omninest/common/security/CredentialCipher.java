package com.omninest.common.security;

/**
 * 定义业务模块使用的外部凭据加密能力。
 *
 * @author OmniNest
 */
public interface CredentialCipher {

    /**
     * 加密明文凭据。
     *
     * @param plaintext 明文凭据
     * @return 带版本信息的密文
     */
    String encrypt(String plaintext);

    /**
     * 使用域隔离关联数据（GCM AAD）加密明文凭据，防止密文在不同业务域之间跨场景重放。
     *
     * @param plaintext 明文凭据
     * @param associatedData 关联数据（如业务域标识）；为空时退化为仅绑定密钥版本前缀
     * @return 带版本信息的密文
     */
    default String encrypt(String plaintext, String associatedData) {
        return encrypt(plaintext);
    }

    /**
     * 解密外部凭据。
     *
     * @param payload 带版本信息的密文
     * @return 解密后的明文
     */
    String decrypt(String payload);

    /**
     * 使用域隔离关联数据（GCM AAD）解密外部凭据。
     *
     * @param payload 带版本信息的密文
     * @param associatedData 关联数据；非空时必须与加密时完全一致，否则拒绝解密
     * @return 解密后的明文
     */
    default String decrypt(String payload, String associatedData) {
        return decrypt(payload);
    }

    /**
     * 获取当前凭据加密密钥版本。
     *
     * @return 密钥版本
     */
    int currentKeyVersion();
}
