package com.omninest.common.security;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.omninest.common.config.SecurityProperties;
import com.omninest.common.error.BusinessException;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.Map;
import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import org.junit.jupiter.api.Test;

/**
 * 外部凭据加密组件测试。
 *
 * @author OmniNest
 */
class AesGcmCredentialCipherTest {

    @Test
    void encryptUsesRandomIvAndDecryptsAuthenticatedPayload() {
        CredentialCipher cipher = new AesGcmCredentialCipher(properties(1));

        String first = cipher.encrypt("MUSIC_U=secret-cookie");
        String second = cipher.encrypt("MUSIC_U=secret-cookie");

        assertThat(first).doesNotContain("secret-cookie");
        assertThat(second).isNotEqualTo(first);
        assertThat(cipher.decrypt(first)).isEqualTo("MUSIC_U=secret-cookie");
        assertThat(cipher.decrypt(second)).isEqualTo("MUSIC_U=secret-cookie");
    }

    @Test
    void decryptRejectsUnsupportedKeyVersion() {
        CredentialCipher versionOneCipher = new AesGcmCredentialCipher(properties(1));
        CredentialCipher versionTwoCipher = new AesGcmCredentialCipher(properties(2));
        String payload = versionOneCipher.encrypt("cookie=value");

        assertThatThrownBy(() -> versionTwoCipher.decrypt(payload))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("密钥版本");
    }

    @Test
    void decryptAcceptsPreviousKeyVersionAfterRotation() {
        SecurityProperties rotated = properties(2);
        CredentialCipher versionOneCipher = new AesGcmCredentialCipher(properties(1));
        String legacyPayload = versionOneCipher.encrypt("cookie=value");
        rotated.setCredentialEncryptionPreviousKeys(Map.of(
                1, keyBase64()
        ));

        CredentialCipher rotatedCipher = new AesGcmCredentialCipher(rotated);

        assertThat(rotatedCipher.decrypt(legacyPayload)).isEqualTo("cookie=value");
        assertThat(rotatedCipher.decrypt(rotatedCipher.encrypt("new-secret"))).isEqualTo("new-secret");
    }

    @Test
    void decryptRejectsTamperedVersionPrefixEvenWhenKeysMatch() {
        SecurityProperties rotated = properties(2);
        rotated.setCredentialEncryptionPreviousKeys(Map.of(1, keyBase64()));
        CredentialCipher cipher = new AesGcmCredentialCipher(rotated);
        String v2Payload = cipher.encrypt("sensitive-token");
        String tamperedToV1 = "v1" + v2Payload.substring(2);

        assertThatThrownBy(() -> cipher.decrypt(tamperedToV1))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("解密失败");
    }

    @Test
    void decryptRemainsBackwardCompatibleWithLegacyV1CiphertextWithoutAad() throws Exception {
        byte[] keyBytes = "0123456789abcdef0123456789abcdef".getBytes(StandardCharsets.UTF_8);
        byte[] iv = "123456789012".getBytes(StandardCharsets.UTF_8);
        Cipher rawGcm = Cipher.getInstance("AES/GCM/NoPadding");
        rawGcm.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(keyBytes, "AES"), new GCMParameterSpec(128, iv));
        byte[] encrypted = rawGcm.doFinal("legacy-plaintext".getBytes(StandardCharsets.UTF_8));
        String legacyPayload = "v1:"
                + Base64.getEncoder().encodeToString(iv)
                + ":"
                + Base64.getEncoder().encodeToString(encrypted);

        CredentialCipher cipher = new AesGcmCredentialCipher(properties(1));

        assertThat(cipher.decrypt(legacyPayload)).isEqualTo("legacy-plaintext");
    }

    @Test
    void domainAadIsolatesCiphertextsAcrossCredentialDomains() {
        CredentialCipher cipher = new AesGcmCredentialCipher(properties(1));

        String encrypted = cipher.encrypt("totp-base32-secret", "user-totp");

        assertThat(cipher.decrypt(encrypted, "user-totp")).isEqualTo("totp-base32-secret");
        assertThatThrownBy(() -> cipher.decrypt(encrypted, "external-storage"))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("解密失败");
        assertThatThrownBy(() -> cipher.decrypt(encrypted))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("解密失败");
    }

    private String keyBase64() {
        byte[] key = "0123456789abcdef0123456789abcdef".getBytes(StandardCharsets.UTF_8);
        return Base64.getEncoder().encodeToString(key);
    }

    private SecurityProperties properties(int version) {
        SecurityProperties properties = new SecurityProperties();
        byte[] key = "0123456789abcdef0123456789abcdef".getBytes(StandardCharsets.UTF_8);
        properties.setCredentialEncryptionKey(Base64.getEncoder().encodeToString(key));
        properties.setCredentialEncryptionKeyVersion(version);
        return properties;
    }
}
