package com.omninest.modules.user.service;

import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.net.URI;
import java.util.function.Supplier;
import javax.imageio.ImageIO;
import org.mockito.ArgumentCaptor;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.when;
import static org.mockito.Mockito.inOrder;

import com.omninest.common.cache.ReadThroughCache;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.MalwareScanGateway;
import com.omninest.common.security.Permissions;
import com.omninest.common.security.Roles;
import com.omninest.common.error.BusinessException;
import com.omninest.common.sync.UserSyncEventRecorder;
import com.omninest.modules.user.domain.AuthActiveSession;
import com.omninest.modules.user.domain.AuthPermission;
import com.omninest.modules.user.domain.AuthRole;
import com.omninest.modules.user.domain.AuthUser;
import com.omninest.modules.notification.service.NotificationService;
import com.omninest.modules.user.repository.ActiveSessionRepository;
import com.omninest.modules.user.repository.AuthUserRepository;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.InOrder;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionStatus;
import org.springframework.web.multipart.MultipartFile;
import com.omninest.common.storage.ObjectStorageKey;
import com.omninest.common.user.UserAvatarAssetPort;
import java.net.URI;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import org.springframework.security.crypto.password.PasswordEncoder;

/**
 * 当前用户服务测试。
 *
 * @author OmniNest
 */
class CurrentUserServiceTest {
    private final AuthUserRepository authUserRepository = mock(AuthUserRepository.class);
    private final ActiveSessionRepository activeSessionRepository = mock(ActiveSessionRepository.class);
    private final CurrentUserContext currentUserContext = mock(CurrentUserContext.class);
    private final PasswordEncoder passwordEncoder = mock(PasswordEncoder.class);
    private final UserAvatarAssetPort userAvatarAssets = mock(UserAvatarAssetPort.class);
    private final NotificationService notificationService = mock(NotificationService.class);
    private final SessionRevocationService sessionRevocationService = mock(SessionRevocationService.class);
    private final UserSessionRevocationService userSessionRevocationService = mock(UserSessionRevocationService.class);
    private final ReadThroughCache readThroughCache = mock(ReadThroughCache.class, invocation -> {
        if ("getOrLoad".equals(invocation.getMethod().getName())) {
            Supplier<?> loader = invocation.getArgument(2);
            return loader.get();
        }
        return null;
    });
    private final MalwareScanGateway malwareScanGateway = mock(MalwareScanGateway.class);
    private final UserSyncEventRecorder syncEventRecorder = mock(UserSyncEventRecorder.class);
    private final RateLimitService rateLimitService = mock(RateLimitService.class);
    private final PlatformTransactionManager transactionManager = mock(PlatformTransactionManager.class);
    private final CurrentUserService service = new CurrentUserService(
            authUserRepository, activeSessionRepository, currentUserContext, passwordEncoder,
            new PasswordPolicy(), userAvatarAssets, notificationService, sessionRevocationService,
            userSessionRevocationService, readThroughCache, malwareScanGateway, syncEventRecorder,
            rateLimitService, transactionManager);

    @BeforeEach
    void setUpTransactionTemplate() {
        service.initTransactionTemplate();
        when(transactionManager.getTransaction(any())).thenReturn(mock(TransactionStatus.class));
        when(rateLimitService.tryAcquire(anyString(), anyInt(), any())).thenReturn(true);
    }

    @Test
    void returnsCurrentUserFromSecurityContextUserId() {
        UUID userId = UUID.fromString("aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa");
        AuthUser existing = new AuthUser();
        existing.setId(userId);
        existing.setUsername("root");
        existing.setDisplayName("Root");
        existing.setEmail("root@example.com");
        existing.getRoles().add(role("ADMIN", Permissions.SYSTEM_CONFIG_MANAGE));
        existing.setQuotaBytes(2048L);
        existing.setUsedBytes(128L);
        when(currentUserContext.requireCurrentUserId()).thenReturn(userId);
        when(authUserRepository.findWithRolesAndPermissionsById(userId)).thenReturn(Optional.of(existing));

        var profile = service.currentUser();

        assertThat(profile.id()).isEqualTo(userId);
        assertThat(profile.username()).isEqualTo("root");
        assertThat(profile.role()).isEqualTo("ADMIN");
        assertThat(profile.roles()).containsExactly("ADMIN");
        assertThat(profile.permissions()).containsExactly(Permissions.SYSTEM_CONFIG_MANAGE);
        assertThat(profile.quotaBytes()).isEqualTo(2048L);
        assertThat(profile.usedBytes()).isEqualTo(128L);
    }

    @Test
    void returnsDatabaseSuperAdmin() {
        UUID userId = UUID.fromString("00000000-0000-0000-0000-000000000001");
        AuthUser existing = new AuthUser();
        existing.setId(userId);
        existing.setUsername("root");
        existing.setDisplayName("超级管理员");
        existing.setEmail("administrator@example.com");
        existing.getRoles().add(role(Roles.SUPER_ADMIN, Permissions.SYSTEM_USER_MANAGE));
        when(currentUserContext.requireCurrentUserId()).thenReturn(userId);
        when(authUserRepository.findWithRolesAndPermissionsById(userId)).thenReturn(Optional.of(existing));

        var profile = service.currentUser();

        assertThat(profile.id()).isEqualTo(userId);
        assertThat(profile.username()).isEqualTo("root");
        assertThat(profile.role()).isEqualTo(Roles.SUPER_ADMIN);
        assertThat(profile.roles()).containsExactly(Roles.SUPER_ADMIN);
        assertThat(profile.permissions()).containsExactly(Permissions.SYSTEM_USER_MANAGE);
    }

    @Test
    void returnsActiveSessionsForUser() {
        UUID userId = UUID.randomUUID();
        AuthActiveSession session = new AuthActiveSession();
        session.setId(UUID.randomUUID());
        session.setUserId(userId);
        when(activeSessionRepository.findByUserIdAndRevokedAtIsNullOrderByCreatedAtDesc(userId))
                .thenReturn(List.of(session));

        List<AuthActiveSession> result = service.activeSessions(userId);

        assertThat(result).containsExactly(session);
    }

    @Test
    void rejectsMissingCurrentUserRecord() {
        UUID userId = UUID.fromString("aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa");
        when(currentUserContext.requireCurrentUserId()).thenReturn(userId);
        when(authUserRepository.findWithRolesAndPermissionsById(userId)).thenReturn(Optional.empty());

        assertThatThrownBy(service::currentUser)
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("当前用户不存在");
    }

    @Test
    void changePassword_rateLimited_doesNotCheckPassword() {
        UUID userId = UUID.randomUUID();
        when(rateLimitService.tryAcquire(anyString(), anyInt(), any())).thenReturn(false);

        assertThatThrownBy(() -> service.changePassword(userId, "oldPass", "newPass123"))
                .isInstanceOf(BusinessException.class)
                .extracting(exception -> ((BusinessException) exception).errorCode())
                .isEqualTo(ErrorCode.RATE_LIMITED);
        verify(authUserRepository, never()).findById(any());
    }

    @Test
    void changePassword_wrongOldPassword_throws() {
        UUID userId = UUID.randomUUID();
        AuthUser user = new AuthUser();
        user.setPasswordHash("$2a$10$encodedOld");
        when(authUserRepository.findById(userId)).thenReturn(Optional.of(user));
        when(passwordEncoder.matches("wrong", "$2a$10$encodedOld")).thenReturn(false);

        assertThatThrownBy(() ->
                service.changePassword(userId, "wrong", "newPass123")
        ).isInstanceOf(BusinessException.class)
                .hasMessageContaining("原密码错误");
    }

    @Test
    void changePassword_shortNewPassword_throws() {
        UUID userId = UUID.randomUUID();
        AuthUser user = new AuthUser();
        user.setUsername("reader");
        user.setPasswordHash("$2a$10$oldHash");
        when(authUserRepository.findById(userId)).thenReturn(Optional.of(user));
        when(passwordEncoder.matches("oldPass", "$2a$10$oldHash")).thenReturn(true);

        assertThatThrownBy(() ->
                service.changePassword(userId, "oldPass", "123")
        ).isInstanceOf(BusinessException.class)
                .hasMessageContaining("8 到 64 个字符");
    }

    @Test
    void changePassword_valid_savesNewHash() {
        UUID userId = UUID.randomUUID();
        AuthUser user = new AuthUser();
        user.setPasswordHash("$2a$10$oldHash");
        when(authUserRepository.findById(userId)).thenReturn(Optional.of(user));
        when(passwordEncoder.matches("oldPass", "$2a$10$oldHash")).thenReturn(true);
        when(passwordEncoder.encode("newPass123")).thenReturn("$2a$10$newHash");
        when(authUserRepository.save(any(AuthUser.class))).thenAnswer(i -> i.getArgument(0));

        service.changePassword(userId, "oldPass", "newPass123");

        verify(authUserRepository).save(user);
        assertThat(user.getPasswordHash()).isEqualTo("$2a$10$newHash");
        verify(userSessionRevocationService).revokeAllExcept(
                userId, null, "PASSWORD_CHANGED");
    }

    @Test
    void changePassword_revokesOtherSessionsKeepingCurrentOne() {
        UUID userId = UUID.randomUUID();
        UUID currentSessionId = UUID.randomUUID();
        AuthUser user = new AuthUser();
        user.setPasswordHash("$2a$10$oldHash");
        when(authUserRepository.findById(userId)).thenReturn(Optional.of(user));
        when(passwordEncoder.matches("oldPass", "$2a$10$oldHash")).thenReturn(true);
        when(passwordEncoder.encode("newPass123")).thenReturn("$2a$10$newHash");
        when(authUserRepository.save(any(AuthUser.class))).thenAnswer(i -> i.getArgument(0));
        when(currentUserContext.currentSessionId()).thenReturn(currentSessionId);

        service.changePassword(userId, "oldPass", "newPass123");

        verify(userSessionRevocationService).revokeAllExcept(
                userId, currentSessionId, "PASSWORD_CHANGED");
    }

    @Test
    void updateProfile_updatesProvidedFieldsAndInvalidatesCache() {
        UUID userId = UUID.randomUUID();
        AuthUser user = new AuthUser();
        user.setId(userId);
        user.setUsername("root");
        user.setDisplayName("Root");
        user.setEmail("root@example.com");
        when(authUserRepository.findById(userId)).thenReturn(Optional.of(user));
        when(authUserRepository.save(any(AuthUser.class))).thenAnswer(i -> i.getArgument(0));
        when(authUserRepository.findWithRolesAndPermissionsById(userId)).thenReturn(Optional.of(user));

        service.updateProfile(userId, "  New Name  ", null);

        assertThat(user.getDisplayName()).isEqualTo("New Name");
        assertThat(user.getEmail()).isEqualTo("root@example.com");
        verify(readThroughCache).invalidate("omninest:user:profile:" + userId);
        verify(syncEventRecorder).record(any());
    }

    @Test
    void updateProfile_noChanges_returnsCachedWithoutSave() {
        UUID userId = UUID.randomUUID();
        AuthUser user = new AuthUser();
        user.setId(userId);
        user.setUsername("root");
        user.setDisplayName("Root");
        user.setEmail("root@example.com");
        user.getRoles().add(role("ADMIN", Permissions.SYSTEM_CONFIG_MANAGE));
        when(currentUserContext.requireCurrentUserId()).thenReturn(userId);
        when(authUserRepository.findById(userId)).thenReturn(Optional.of(user));
        when(authUserRepository.findWithRolesAndPermissionsById(userId)).thenReturn(Optional.of(user));

        var profile = service.updateProfile(userId, "Root", "root@example.com");

        assertThat(profile.displayName()).isEqualTo("Root");
        verify(authUserRepository, never()).save(any(AuthUser.class));
    }

    @Test
    void updateProfile_invalidDisplayName_throws() {
        UUID userId = UUID.randomUUID();
        AuthUser user = new AuthUser();
        when(authUserRepository.findById(userId)).thenReturn(Optional.of(user));

        assertThatThrownBy(() -> service.updateProfile(userId, "   ", null))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("显示昵称");
    }

    @Test
    void updateProfile_invalidEmail_throws() {
        UUID userId = UUID.randomUUID();
        AuthUser user = new AuthUser();
        when(authUserRepository.findById(userId)).thenReturn(Optional.of(user));

        assertThatThrownBy(() -> service.updateProfile(userId, null, "not-an-email"))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("邮箱");
    }

    @Test
    void updateProfile_emptyEmail_clearsEmail() {
        UUID userId = UUID.randomUUID();
        AuthUser user = new AuthUser();
        user.setId(userId);
        user.setEmail("root@example.com");
        when(authUserRepository.findById(userId)).thenReturn(Optional.of(user));
        when(authUserRepository.save(any(AuthUser.class))).thenAnswer(i -> i.getArgument(0));
        when(authUserRepository.findWithRolesAndPermissionsById(userId)).thenReturn(Optional.of(user));

        service.updateProfile(userId, null, "  ");

        assertThat(user.getEmail()).isNull();
    }

    private AuthRole role(String code, String permissionCode) {
        AuthPermission permission = new AuthPermission();
        permission.setId(UUID.randomUUID());
        permission.setCode(permissionCode);
        permission.setName(permissionCode);
        permission.setModule("system");

        AuthRole role = new AuthRole();
        role.setId(UUID.randomUUID());
        role.setCode(code);
        role.setName(code);
        role.getPermissions().add(permission);
        return role;
    }

    @Test
    void uploadAvatarStoresDerivedNodeAndReleasesPreviousAvatar() throws IOException {
        UUID userId = UUID.fromString("bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb");
        UUID previousAvatarFileId = UUID.fromString("cccccccc-cccc-cccc-cccc-cccccccccccc");
        UUID storedFileNodeId = UUID.fromString("dddddddd-dddd-dddd-dddd-dddddddddddd");
        AuthUser existing = new AuthUser();
        existing.setId(userId);
        existing.setUsername("root");
        existing.setAvatarFileId(previousAvatarFileId);
        when(malwareScanGateway.scan(any(), anyLong()))
                .thenReturn(new MalwareScanGateway.ScanResult(MalwareScanGateway.Status.CLEAN, null));
        when(authUserRepository.findById(userId)).thenReturn(Optional.of(existing));
        when(authUserRepository.save(any())).thenAnswer(invocation -> invocation.getArgument(0));
        when(userAvatarAssets.store(eq(userId), anyString(), eq("image/png"), any()))
                .thenReturn(storedFileNodeId);
        when(userAvatarAssets.downloadUrls(eq(userId), eq(List.of(storedFileNodeId)), any()))
                .thenReturn(Map.of(storedFileNodeId, "https://minio/signed-avatar"));

        String url = service.uploadAvatar(userId, multipartPng(pngBytes()));

        assertThat(url).isEqualTo("https://minio/signed-avatar");
        // 头像标识必须是真实文件节点：地址由文件模块按对象行签发，读取侧不再拼对象键。
        assertThat(existing.getAvatarFileId()).isEqualTo(storedFileNodeId);
        verify(userAvatarAssets).store(eq(userId), anyString(), eq("image/png"), any());
        // 换头像后旧节点随之回收，否则每换一次就留一个无人引用的对象。
        verify(userAvatarAssets).release(userId, previousAvatarFileId);
        // 落库与同步事件必须落在同一事务边界内（同步事件记录器是 MANDATORY 传播）。
        InOrder order = inOrder(transactionManager, authUserRepository, syncEventRecorder);
        order.verify(transactionManager).getTransaction(any());
        order.verify(authUserRepository).save(existing);
        order.verify(syncEventRecorder).record(any());
        order.verify(transactionManager).commit(any());
    }

    @Test
    void uploadAvatarCapturesAuthoritativeOldAvatarIdInsideTransaction() throws IOException {
        UUID userId = UUID.fromString("bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb");
        UUID staleAvatarFileId = UUID.fromString("11111111-1111-1111-1111-111111111111");
        UUID concurrentAvatarFileId = UUID.fromString("22222222-2222-2222-2222-222222222222");
        UUID newAvatarFileId = UUID.fromString("33333333-3333-3333-3333-333333333333");
        AuthUser beforeUpload = new AuthUser();
        beforeUpload.setId(userId);
        beforeUpload.setUsername("root");
        beforeUpload.setAvatarFileId(staleAvatarFileId);
        AuthUser insideTx = new AuthUser();
        insideTx.setId(userId);
        insideTx.setUsername("root");
        insideTx.setAvatarFileId(concurrentAvatarFileId);

        when(malwareScanGateway.scan(any(), anyLong()))
                .thenReturn(new MalwareScanGateway.ScanResult(MalwareScanGateway.Status.CLEAN, null));
        when(authUserRepository.findById(userId))
                .thenReturn(Optional.of(beforeUpload))
                .thenReturn(Optional.of(insideTx));
        when(authUserRepository.save(any())).thenAnswer(invocation -> invocation.getArgument(0));
        when(userAvatarAssets.store(eq(userId), anyString(), eq("image/png"), any()))
                .thenReturn(newAvatarFileId);
        when(userAvatarAssets.downloadUrls(eq(userId), eq(List.of(newAvatarFileId)), any()))
                .thenReturn(Map.of(newAvatarFileId, "https://minio/new-avatar"));

        service.uploadAvatar(userId, multipartPng(pngBytes()));

        verify(userAvatarAssets).release(userId, concurrentAvatarFileId);
        verify(userAvatarAssets, never()).release(userId, staleAvatarFileId);
    }

    private static MultipartFile multipartPng(byte[] content) throws IOException {
        MultipartFile file = mock(MultipartFile.class);
        when(file.isEmpty()).thenReturn(false);
        when(file.getSize()).thenReturn((long) content.length);
        when(file.getInputStream()).thenReturn(new ByteArrayInputStream(content));
        return file;
    }

    private static byte[] pngBytes() throws IOException {
        BufferedImage image = new BufferedImage(8, 8, BufferedImage.TYPE_INT_RGB);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(image, "png", out);
        return out.toByteArray();
    }
}
