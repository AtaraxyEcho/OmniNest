package com.omninest.modules.user.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.cache.ReadThroughCache;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.MalwareScanGateway;
import com.omninest.common.sync.UserSyncEventRecorder;
import com.omninest.common.user.UserAvatarAssetPort;
import com.omninest.modules.notification.port.NotificationPublisher;
import com.omninest.modules.user.domain.AuthUser;
import com.omninest.modules.user.repository.ActiveSessionRepository;
import com.omninest.modules.user.repository.AuthUserRepository;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.util.Base64;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.SimpleTransactionStatus;
import org.springframework.web.multipart.MultipartFile;

/**
 * 在完整应用类路径（含 TwelveMonkeys 纯 Java imageio-webp）下验证 WebP 头像上传链路。
 *
 * @author OmniNest
 */
class CurrentUserWebpAvatarTest {

    // 最小合法 1×1 VP8 WebP 图像，用于验证 CurrentUserService.inspectAvatar 对 WebP 的纯 Java 解码识别。
    private static final byte[] MINIMAL_1X1_WEBP = Base64.getDecoder().decode(
            "UklGRiQAAABXRUJQVlA4IBgAAAAwAQCdASoBAAEAAwA0JaQAA3AA/vuUAAA="
    );

    @Test
    void uploadWebpAvatarRecognizesImageWebpViaPureJavaReader() throws IOException {
        AuthUserRepository authUserRepository = mock(AuthUserRepository.class);
        ActiveSessionRepository activeSessionRepository = mock(ActiveSessionRepository.class);
        CurrentUserContext currentUserContext = mock(CurrentUserContext.class);
        PasswordEncoder passwordEncoder = mock(PasswordEncoder.class);
        PasswordPolicy passwordPolicy = mock(PasswordPolicy.class);
        UserAvatarAssetPort userAvatarAssets = mock(UserAvatarAssetPort.class);
        NotificationPublisher notificationPublisher = mock(NotificationPublisher.class);
        SessionRevocationService sessionRevocationService = mock(SessionRevocationService.class);
        UserSessionRevocationService userSessionRevocationService = mock(UserSessionRevocationService.class);
        ReadThroughCache readThroughCache = mock(ReadThroughCache.class);
        MalwareScanGateway malwareScanGateway = mock(MalwareScanGateway.class);
        UserSyncEventRecorder syncEventRecorder = mock(UserSyncEventRecorder.class);
        RateLimitService rateLimitService = mock(RateLimitService.class);
        PlatformTransactionManager transactionManager = mock(PlatformTransactionManager.class);
        when(transactionManager.getTransaction(any())).thenReturn(new SimpleTransactionStatus());

        CurrentUserService service = new CurrentUserService(
                authUserRepository,
                activeSessionRepository,
                currentUserContext,
                passwordEncoder,
                passwordPolicy,
                userAvatarAssets,
                notificationPublisher,
                sessionRevocationService,
                userSessionRevocationService,
                readThroughCache,
                malwareScanGateway,
                syncEventRecorder,
                rateLimitService,
                transactionManager
        );
        service.initTransactionTemplate();

        UUID userId = UUID.fromString("aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa");
        UUID avatarFileId = UUID.fromString("bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb");
        AuthUser user = new AuthUser();
        user.setId(userId);
        user.setUsername("webp-user");
        when(malwareScanGateway.scan(any(), anyLong()))
                .thenReturn(new MalwareScanGateway.ScanResult(MalwareScanGateway.Status.CLEAN, null));
        when(authUserRepository.findById(userId)).thenReturn(Optional.of(user));
        when(authUserRepository.save(any())).thenAnswer(invocation -> invocation.getArgument(0));
        when(userAvatarAssets.store(eq(userId), anyString(), eq("image/webp"), any()))
                .thenReturn(avatarFileId);
        when(userAvatarAssets.downloadUrls(eq(userId), eq(List.of(avatarFileId)), any()))
                .thenReturn(Map.of(avatarFileId, "https://storage.local/signed-webp-avatar"));

        MultipartFile webpFile = mock(MultipartFile.class);
        when(webpFile.isEmpty()).thenReturn(false);
        when(webpFile.getSize()).thenReturn((long) MINIMAL_1X1_WEBP.length);
        when(webpFile.getInputStream()).thenAnswer(ignored -> new ByteArrayInputStream(MINIMAL_1X1_WEBP));

        String url = service.uploadAvatar(userId, webpFile);

        assertThat(url).isEqualTo("https://storage.local/signed-webp-avatar");
        assertThat(user.getAvatarFileId()).isEqualTo(avatarFileId);
        verify(userAvatarAssets).store(eq(userId), anyString(), eq("image/webp"), any());
    }
}
