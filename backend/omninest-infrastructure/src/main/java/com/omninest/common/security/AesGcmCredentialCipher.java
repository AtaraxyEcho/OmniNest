package com.omninest.common.security;

import com.omninest.common.config.SecurityProperties;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.SecureRandom;
import java.util.Base64;
import javax.crypto.AEADBadTagException;
import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * 使用 AES-GCM 加密和解密外部集成凭据。
 *
 * @author OmniNest
 */
@Component
@RequiredArgsConstructor
public class AesGcmCredentialCipher implements CredentialCipher {
    private static final String ALGORITHM = "AES/GCM/NoPadding";
    private static final String KEY_ALGORITHM = "AES";
    private static final int IV_LENGTH_BYTES = 12;
    private static final int TAG_LENGTH_BITS = 128;
    private static final int KEY_LENGTH_BYTES = 32;
    private static final String PAYLOAD_PREFIX = "v";

    private final SecurityProperties securityProperties;
    private final SecureRandom secureRandom = new SecureRandom();

    /**
     * 加密明文凭据，默认将密钥版本前缀纳入 GCM AAD 认证。
     *
     * @param plaintext 明文
     * @return 带密钥版本和随机向量的密文
     * @throws BusinessException 密钥未配置或加密失败时抛出
     */
    @Override
    public String encrypt(String plaintext) {
        return encrypt(plaintext, null);
    }

    /**
     * 使用可选业务域关联数据加密明文凭据，密钥版本前缀与关联数据共同参与 GCM AAD 认证。
     *
     * @param plaintext 明文
     * @param associatedData 业务域关联数据，可为空
     * @return 带密钥版本和随机向量的密文
     * @throws BusinessException 密钥未配置或加密失败时抛出
     */
    @Override
    public String encrypt(String plaintext, String associatedData) {
        if (plaintext == null || plaintext.isBlank()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "待加密凭据不能为空");
        }
        int keyVersion = securityProperties.getCredentialEncryptionKeyVersion();
        String versionPrefix = PAYLOAD_PREFIX + keyVersion;
        byte[] iv = new byte[IV_LENGTH_BYTES];
        secureRandom.nextBytes(iv);
        try {
            Cipher cipher = Cipher.getInstance(ALGORITHM);
            cipher.init(
                    Cipher.ENCRYPT_MODE,
                    encryptionKey(keyVersion),
                    new GCMParameterSpec(TAG_LENGTH_BITS, iv)
            );
            cipher.updateAAD(buildAad(versionPrefix, associatedData));
            byte[] encrypted = cipher.doFinal(plaintext.getBytes(StandardCharsets.UTF_8));
            return versionPrefix
                    + ":" + Base64.getEncoder().encodeToString(iv)
                    + ":" + Base64.getEncoder().encodeToString(encrypted);
        } catch (GeneralSecurityException exception) {
            throw new BusinessException(ErrorCode.INTERNAL_ERROR, "外部凭据加密失败");
        }
    }

    /**
     * 解密外部集成凭据。优先按版本前缀 AAD 验签，兼容历史未绑定 AAD 的存量密文。
     *
     * @param payload 带版本信息的密文
     * @return 解密后的明文
     * @throws BusinessException 密文格式、密钥版本或认证标签无效时抛出
     */
    @Override
    public String decrypt(String payload) {
        return decrypt(payload, null);
    }

    /**
     * 使用可选业务域关联数据解密外部集成凭据。
     *
     * @param payload 带版本信息的密文
     * @param associatedData 业务域关联数据；非空时不回退无 AAD 兼容模式
     * @return 解密后的明文
     * @throws BusinessException 密文格式、密钥版本或认证标签无效时抛出
     */
    @Override
    public String decrypt(String payload, String associatedData) {
        String[] parts = payload == null ? new String[0] : payload.split(":", 3);
        if (parts.length != 3 || !parts[0].startsWith(PAYLOAD_PREFIX)) {
            throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "外部凭据密文格式无效");
        }
        String versionPrefix = parts[0];
        int keyVersion = parseKeyVersion(versionPrefix);
        boolean hasDomainAad = associatedData != null && !associatedData.isBlank();
        try {
            byte[] iv = Base64.getDecoder().decode(parts[1]);
            byte[] encrypted = Base64.getDecoder().decode(parts[2]);
            if (iv.length != IV_LENGTH_BYTES) {
                throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "外部凭据随机向量长度无效");
            }
            SecretKeySpec key = encryptionKey(keyVersion);
            byte[] aad = buildAad(versionPrefix, associatedData);
            try {
                return decryptWithAad(key, iv, encrypted, aad);
            } catch (AEADBadTagException exception) {
                if (hasDomainAad) {
                    throw exception;
                }
                // 兼容历史未将版本前缀写入 GCM AAD 的存量密文；新版密文若篡改版本前缀，
                // 两次验签（篡改后的版本 AAD 与空 AAD）均会失败，不会破坏防篡改语义。
                return decryptWithAad(key, iv, encrypted, null);
            }
        } catch (BusinessException exception) {
            throw exception;
        } catch (IllegalArgumentException | GeneralSecurityException exception) {
            throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "外部凭据解密失败");
        }
    }

    private String decryptWithAad(
            SecretKeySpec key,
            byte[] iv,
            byte[] encrypted,
            byte[] aad
    ) throws GeneralSecurityException {
        Cipher cipher = Cipher.getInstance(ALGORITHM);
        cipher.init(Cipher.DECRYPT_MODE, key, new GCMParameterSpec(TAG_LENGTH_BITS, iv));
        if (aad != null) {
            cipher.updateAAD(aad);
        }
        return new String(cipher.doFinal(encrypted), StandardCharsets.UTF_8);
    }

    private static byte[] buildAad(String versionPrefix, String associatedData) {
        if (associatedData == null || associatedData.isBlank()) {
            return versionPrefix.getBytes(StandardCharsets.UTF_8);
        }
        return (versionPrefix + "|" + associatedData.trim()).getBytes(StandardCharsets.UTF_8);
    }

    /**
     * 解析指定版本密钥：当前版本取主密钥，历史版本取 previousKeys。
     */
    private SecretKeySpec encryptionKey(int keyVersion) {
        int currentVersion = securityProperties.getCredentialEncryptionKeyVersion();
        String configured = keyVersion == currentVersion
                ? securityProperties.getCredentialEncryptionKey()
                : securityProperties.getCredentialEncryptionPreviousKeys().get(keyVersion);
        if (configured == null || configured.isBlank()) {
            throw new BusinessException(
                    ErrorCode.CONFIG_VALUE_INVALID,
                    keyVersion == currentVersion ? "外部凭据加密密钥未配置" : "外部凭据密钥版本不受支持"
            );
        }
        try {
            byte[] decoded = Base64.getDecoder().decode(configured.trim());
            if (decoded.length != KEY_LENGTH_BYTES) {
                throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "外部凭据加密密钥必须为 32 字节");
            }
            return new SecretKeySpec(decoded, KEY_ALGORITHM);
        } catch (IllegalArgumentException exception) {
            throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "外部凭据加密密钥必须使用 Base64 编码");
        }
    }

    /**
     * 获取当前凭据加密密钥版本。
     *
     * @return 密钥版本
     */
    @Override
    public int currentKeyVersion() {
        return securityProperties.getCredentialEncryptionKeyVersion();
    }

    private int parseKeyVersion(String version) {
        try {
            return Integer.parseInt(version.substring(PAYLOAD_PREFIX.length()));
        } catch (NumberFormatException exception) {
            throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "外部凭据密钥版本无效");
        }
    }
}
