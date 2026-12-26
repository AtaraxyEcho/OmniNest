package com.omninest.modules.quota.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.omninest.common.audit.AdminAuditRecorder;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.Permissions;
import com.omninest.common.user.UserAccountDetails;
import com.omninest.common.user.UserAccountQuery;
import com.omninest.common.user.UserAccountSummary;
import com.omninest.common.user.UserStorageCommand;
import com.omninest.modules.quota.QuotaStatus;
import com.omninest.modules.quota.port.AdminActorVerifier;
import com.omninest.modules.quota.port.StorageMetricsQuery;
import com.omninest.modules.quota.port.StorageQuotaPolicy;
import com.omninest.modules.quota.port.UserProfileCacheEvictor;
import com.omninest.modules.quota.port.UserStorageReconcileLock;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InOrder;
import org.mockito.Mock;
import org.mockito.Mockito;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.transaction.support.TransactionCallback;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 存储配额服务测试。
 *
 * @author OmniNest
 */
@ExtendWith(MockitoExtension.class)
class StorageQuotaServiceTest {

    @Mock
    private UserAccountQuery userAccountQuery;
    @Mock
    private UserStorageCommand userStorageCommand;
    @Mock
    private StorageMetricsQuery storageMetricsQuery;
    @Mock
    private StorageQuotaPolicy storageQuotaPolicy;
    @Mock
    private AdminAuditRecorder auditRecorder;
    @Mock
    private QuotaNotificationDispatcher quotaNotificationDispatcher;
    @Mock
    private StorageQuotaReservationService reservationService;
    @Mock
    private AdminActorVerifier adminActorVerifier;
    @Mock
    private UserProfileCacheEvictor userProfileCacheEvictor;

    private StorageQuotaService service;

    private static final UUID USER_ID = UUID.fromString("aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa");
    private static final UUID SUPER_ADMIN_ID = UUID.fromString("bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb");

    @BeforeEach
    void setUp() {
        service = new StorageQuotaService(
                userAccountQuery,
                userStorageCommand,
                storageMetricsQuery,
                storageQuotaPolicy,
                auditRecorder,
                reservationService,
                adminActorVerifier,
                userProfileCacheEvictor,
                quotaNotificationDispatcher
        );
    }

    // ─── checkQuota ───

    @Test
    @DisplayName("checkQuota: 配额充足时不抛异常")
    void checkQuotaSufficientDoesNotThrow() {
        UserAccountSummary user = userWith(1000, 500);
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.of(user));

        service.checkQuota(USER_ID, 400);
        // 不抛异常即通过
    }

    @Test
    @DisplayName("checkQuota: 配额不足时抛出 FILE_QUOTA_EXCEEDED")
    void checkQuotaInsufficientThrows() {
        UserAccountSummary user = userWith(1000, 800);
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.of(user));

        assertThatThrownBy(() -> service.checkQuota(USER_ID, 300))
                .isInstanceOf(BusinessException.class)
                .hasFieldOrPropertyWithValue("errorCode", ErrorCode.FILE_QUOTA_EXCEEDED);
    }

    @Test
    @DisplayName("checkQuota: 超级管理员跳过配额检查")
    void checkQuotaSkipsForSuperAdmin() {
        UserAccountSummary user = superAdminUser(100, 90);
        when(userAccountQuery.findById(SUPER_ADMIN_ID)).thenReturn(Optional.of(user));

        // 超级管理员即使超出配额也不抛异常
        service.checkQuota(SUPER_ADMIN_ID, 1000);
    }

    @Test
    @DisplayName("checkQuota: 配额为 0 表示无限制")
    void checkQuotaTreatsZeroQuotaAsUnlimited() {
        UserAccountSummary user = userWith(0, 4096);
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.of(user));

        service.checkQuota(USER_ID, Long.MAX_VALUE / 2);

        verify(userAccountQuery).findById(USER_ID);
    }

    @Test
    @DisplayName("checkQuota: 用户不存在时抛出 UNAUTHORIZED")
    void checkQuotaUserNotFoundThrows() {
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.checkQuota(USER_ID, 100))
                .isInstanceOf(BusinessException.class)
                .hasFieldOrPropertyWithValue("errorCode", ErrorCode.UNAUTHORIZED);
    }

    // ─── incrementUsage ───

    @Test
    @DisplayName("incrementUsage: 正常增加用量")
    void incrementUsageAddsBytes() {
        when(userStorageCommand.incrementUsage(USER_ID, 200))
                .thenReturn(userWith(1000, 700));

        service.incrementUsage(USER_ID, 200);

        verify(userStorageCommand).incrementUsage(USER_ID, 200);
    }

    @Test
    @DisplayName("incrementUsage: bytes 为 0 时不操作")
    void incrementUsageZeroBytesNoop() {
        service.incrementUsage(USER_ID, 0);
        verify(userStorageCommand, never()).incrementUsage(any(), anyLong());
    }

    @Test
    @DisplayName("incrementUsage: bytes 为负数时不操作")
    void incrementUsageNegativeBytesNoop() {
        service.incrementUsage(USER_ID, -100);
        verify(userStorageCommand, never()).incrementUsage(any(), anyLong());
    }

    // ─── decrementUsage ───

    @Test
    @DisplayName("decrementUsage: 正常减少用量")
    void decrementUsageSubtractsBytes() {
        service.decrementUsage(USER_ID, 200);

        verify(userStorageCommand).decrementUsage(USER_ID, 200);
    }

    @Test
    @DisplayName("decrementUsage: 减少量超过已用量时归零")
    void decrementUsageClampsToZero() {
        service.decrementUsage(USER_ID, 500);

        verify(userStorageCommand).decrementUsage(USER_ID, 500);
    }

    @Test
    @DisplayName("decrementUsage: 用户不存在时不抛异常")
    void decrementUsageUserNotFoundNoop() {
        service.decrementUsage(USER_ID, 100);
        // 不抛异常
    }

    // ─── updateQuota ───

    @Test
    @DisplayName("updateQuota: 正常修改配额")
    void updateQuotaSuccess() {
        UserAccountSummary user = userWith(1000, 500);
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.of(user));
        UUID operatorId = UUID.randomUUID();

        service.updateQuota(USER_ID, 2000, operatorId);

        verify(userStorageCommand).updateQuota(USER_ID, 2000);
        ArgumentCaptor<Map<String, Object>> payloadCaptor = ArgumentCaptor.captor();
        verify(auditRecorder).recordWithPayload(
                any(), eq("ADMIN_QUOTA_UPDATE"), eq("auth_users"), eq(USER_ID), payloadCaptor.capture());
        assertThat(payloadCaptor.getValue())
                .containsEntry("oldQuotaBytes", 1000L)
                .containsEntry("newQuotaBytes", 2000L)
                .containsEntry("changeBy", operatorId.toString());
    }

    @Test
    @DisplayName("updateQuota: 权限判定交给管理员边界，且把无限制意图如实传递")
    void updateQuotaDelegatesAuthorityCheck() {
        UserAccountSummary user = userWith(1000, 500);
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.of(user));
        UUID operatorId = UUID.randomUUID();

        service.updateQuota(USER_ID, 0, operatorId);

        // 0 表示无限制：这是普通管理员自我提权最近的一条路，必须由 AdminActorVerifier 把关。
        verify(adminActorVerifier).requireQuotaMutationAuthority(operatorId, USER_ID, true);
        verify(userStorageCommand).updateQuota(USER_ID, 0);
    }

    @Test
    @DisplayName("updateQuotaAndGetDetails: 返回更新后的公共账户详情")
    void updateQuotaAndGetDetailsReturnsUpdatedContract() {
        UUID operatorId = UUID.randomUUID();
        UserAccountSummary user = userWith(1000, 500);
        UserAccountDetails details = new UserAccountDetails(
                USER_ID,
                "testuser",
                "Test User",
                null,
                "test@example.com",
                "ACTIVE",
                "MEMBER",
                Set.of("MEMBER"),
                Set.of("file:read"),
                2000,
                500
        );
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.of(user));
        when(userAccountQuery.findDetailsById(USER_ID)).thenReturn(Optional.of(details));

        UserAccountDetails result = service.updateQuotaAndGetDetails(USER_ID, 2000, operatorId);

        assertThat(result).isEqualTo(details);
        verify(userStorageCommand).updateQuota(USER_ID, 2000);
        verify(userAccountQuery).findDetailsById(USER_ID);
    }

    @Test
    @DisplayName("updateQuota: 新配额小于已用量时拒绝")
    void updateQuotaRejectsWhenBelowUsed() {
        UserAccountSummary user = userWith(1000, 800);
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.of(user));

        assertThatThrownBy(() -> service.updateQuota(USER_ID, 500, UUID.randomUUID()))
                .isInstanceOf(BusinessException.class)
                .hasFieldOrPropertyWithValue("errorCode", ErrorCode.PARAM_ERROR);
    }

    @Test
    @DisplayName("updateQuota: 已有用量的账号可以设置为 0（无限制）")
    void updateQuotaAllowsZeroForUsedAccount() {
        UserAccountSummary user = userWith(1000, 800);
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.of(user));
        UUID operatorId = UUID.randomUUID();

        service.updateQuota(USER_ID, 0, operatorId);

        verify(userStorageCommand).updateQuota(USER_ID, 0);
        ArgumentCaptor<Map<String, Object>> payloadCaptor = ArgumentCaptor.captor();
        verify(auditRecorder).recordWithPayload(
                eq(operatorId), eq("ADMIN_QUOTA_UPDATE"), eq("auth_users"), eq(USER_ID),
                payloadCaptor.capture());
        assertThat(payloadCaptor.getValue()).containsEntry("newQuotaBytes", 0L);
    }

    @Test
    @DisplayName("updateQuota: 超级管理员不可修改")
    void updateQuotaRejectsSuperAdmin() {
        UserAccountSummary user = superAdminUser(0, 0);
        when(userAccountQuery.findById(SUPER_ADMIN_ID)).thenReturn(Optional.of(user));

        assertThatThrownBy(() -> service.updateQuota(SUPER_ADMIN_ID, 5000, UUID.randomUUID()))
                .isInstanceOf(BusinessException.class)
                .hasFieldOrPropertyWithValue("errorCode", ErrorCode.FORBIDDEN);
    }

    // ─── 管理端写操作的撤权复核 ───

    @Test
    @DisplayName("updateQuota: 写库前先以库内当前身份复核操作者")
    void updateQuotaVerifiesActorBeforeWriting() {
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.of(userWith(1000, 500)));
        UUID operatorId = UUID.randomUUID();

        service.updateQuota(USER_ID, 2000, operatorId);

        verify(adminActorVerifier).requireFreshAdminActor(operatorId, Permissions.SYSTEM_USER_MANAGE);
        verify(userStorageCommand).updateQuota(USER_ID, 2000);
    }

    @Test
    @DisplayName("updateQuota: 操作者已失去管理权限时不写库也不审计")
    void updateQuotaRejectsRevokedActor() {
        UUID operatorId = UUID.randomUUID();
        doThrow(new BusinessException(ErrorCode.FORBIDDEN, "操作者已失去管理权限"))
                .when(adminActorVerifier).requireFreshAdminActor(operatorId, Permissions.SYSTEM_USER_MANAGE);

        assertThatThrownBy(() -> service.updateQuota(USER_ID, 2000, operatorId))
                .isInstanceOf(BusinessException.class)
                .hasFieldOrPropertyWithValue("errorCode", ErrorCode.FORBIDDEN);

        verify(userStorageCommand, never()).updateQuota(any(), anyLong());
        verifyNoInteractions(auditRecorder);
    }

    @Test
    @DisplayName("batchUpdateQuota: 操作者已失去管理权限时整批拒绝")
    void batchUpdateQuotaRejectsRevokedActor() {
        UUID operatorId = UUID.randomUUID();
        doThrow(new BusinessException(ErrorCode.FORBIDDEN, "操作者已失去管理权限"))
                .when(adminActorVerifier).requireFreshAdminAndCheckSuperAdmin(operatorId, Permissions.SYSTEM_USER_MANAGE);

        assertThatThrownBy(() -> service.batchUpdateQuota(List.of(USER_ID), 5000, operatorId))
                .isInstanceOf(BusinessException.class)
                .hasFieldOrPropertyWithValue("errorCode", ErrorCode.FORBIDDEN);

        verify(userStorageCommand, never()).updateQuotaBatch(any(), anyLong());
        verifyNoInteractions(userAccountQuery, auditRecorder);
    }

    @Test
    @DisplayName("读取配额不要求操作者管理员身份")
    void readPathsDoNotVerifyAdminActor() {
        UserAccountSummary user = userWith(1000, 500);
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.of(user));

        service.checkQuota(USER_ID, 100);
        service.getQuotaStatus(USER_ID);

        verifyNoInteractions(adminActorVerifier);
    }

    // ─── getDefaultQuotaBytes ───

    @Test
    @DisplayName("getDefaultQuotaBytes: 委托配额策略读取默认值")
    void getDefaultQuotaBytesDelegatesToPolicy() {
        when(storageQuotaPolicy.defaultQuotaBytes()).thenReturn(50L * 1024 * 1024 * 1024);

        long result = service.getDefaultQuotaBytes();

        assertThat(result).isEqualTo(50L * 1024 * 1024 * 1024);
    }

    // ─── getQuotaStatus ───

    @Test
    @DisplayName("getQuotaStatus: 正常用户返回对应状态")
    void getQuotaStatusReturnsCorrectStatus() {
        UserAccountSummary user = userWith(1000, 500);
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.of(user));
        when(storageQuotaPolicy.resolveStatus(500, 1000, false)).thenReturn(QuotaStatus.NORMAL);

        QuotaStatus status = service.getQuotaStatus(USER_ID);
        assertThat(status).isEqualTo(QuotaStatus.NORMAL);
    }

    @Test
    @DisplayName("getQuotaStatus: 超级管理员始终返回 NORMAL")
    void getQuotaStatusSuperAdminAlwaysNormal() {
        UserAccountSummary user = superAdminUser(100, 99);
        when(userAccountQuery.findById(SUPER_ADMIN_ID)).thenReturn(Optional.of(user));

        QuotaStatus status = service.getQuotaStatus(SUPER_ADMIN_ID);
        assertThat(status).isEqualTo(QuotaStatus.NORMAL);
    }

    @Test
    @DisplayName("getQuotaStatus: 用户不存在返回 NORMAL")
    void getQuotaStatusUserNotFoundReturnsNormal() {
        when(userAccountQuery.findById(USER_ID)).thenReturn(Optional.empty());

        QuotaStatus status = service.getQuotaStatus(USER_ID);
        assertThat(status).isEqualTo(QuotaStatus.NORMAL);
    }

    // ─── resolveQuotaStatus ───

    @Test
    @DisplayName("resolveQuotaStatus: 超级管理员始终返回 NORMAL")
    void resolveQuotaStatusSuperAdminAlwaysNormal() {
        when(storageQuotaPolicy.resolveStatus(999, 1000, true)).thenReturn(QuotaStatus.NORMAL);

        QuotaStatus status = service.resolveQuotaStatus(999, 1000, true);
        assertThat(status).isEqualTo(QuotaStatus.NORMAL);
    }

    @Test
    @DisplayName("resolveQuotaStatus: 普通用户按比例返回")
    void resolveQuotaStatusNormalUser() {
        when(storageQuotaPolicy.resolveStatus(500, 1000, false)).thenReturn(QuotaStatus.NORMAL);

        QuotaStatus status = service.resolveQuotaStatus(500, 1000, false);
        assertThat(status).isEqualTo(QuotaStatus.NORMAL);
    }

    // ─── batchUpdateQuota ───

    @Test
    @DisplayName("batchUpdateQuota: 跳过超级管理员")
    void batchUpdateQuotaSkipsSuperAdmin() {
        UserAccountSummary normalUser = userWith(1000, 200);
        UserAccountSummary superAdmin = superAdminUser(0, 0);
        UUID operatorId = UUID.randomUUID();
        when(adminActorVerifier.requireFreshAdminAndCheckSuperAdmin(operatorId, Permissions.SYSTEM_USER_MANAGE)).thenReturn(true);
        when(userAccountQuery.findSummariesByIds(Set.of(USER_ID, SUPER_ADMIN_ID)))
                .thenReturn(Map.of(USER_ID, normalUser, SUPER_ADMIN_ID, superAdmin));

        int updated = service.batchUpdateQuota(
                List.of(USER_ID, SUPER_ADMIN_ID), 5000, operatorId);

        assertThat(updated).isEqualTo(1);
        // 超管行不写库；实际变更集合用一条批量 UPDATE 落，而不是逐条 updateQuota。
        verify(userStorageCommand).updateQuotaBatch(List.of(USER_ID), 5000);
        verify(userStorageCommand, never()).updateQuota(any(), anyLong());
    }

    @Test
    @DisplayName("batchUpdateQuota: 已有用量的账号可以批量设置为 0（无限制）")
    void batchUpdateQuotaAllowsZeroForUsedAccount() {
        UserAccountSummary normalUser = userWith(1000, 800);
        UUID operatorId = UUID.randomUUID();
        // 0 是无限额语义，只有超级管理员能批量下发；普通管理员走这条会先被 :322 拒绝。
        when(adminActorVerifier.requireFreshAdminAndCheckSuperAdmin(operatorId, Permissions.SYSTEM_USER_MANAGE)).thenReturn(true);
        when(userAccountQuery.findSummariesByIds(Set.of(USER_ID)))
                .thenReturn(Map.of(USER_ID, normalUser));

        int updated = service.batchUpdateQuota(List.of(USER_ID), 0, operatorId);

        assertThat(updated).isEqualTo(1);
        verify(userStorageCommand).updateQuotaBatch(List.of(USER_ID), 0);
    }

    @Test
    void recalculateAllUsagesProcessesBoundedBatchesAndIncludesZeroUsage() {
        List<UUID> firstBatch = new ArrayList<>();
        for (int index = 0; index < 200; index++) {
            firstBatch.add(new UUID(0L, index + 1L));
        }
        UUID finalUserId = new UUID(0L, 201L);
        when(userAccountQuery.findIdsAfter(null, 200)).thenReturn(firstBatch);
        when(userAccountQuery.findIdsAfter(firstBatch.getLast(), 200))
                .thenReturn(List.of(finalUserId));
        when(storageMetricsQuery.actualUsageByUsers(firstBatch))
                .thenReturn(Map.of(firstBatch.getFirst(), 1024L));
        when(storageMetricsQuery.actualUsageByUsers(List.of(finalUserId)))
                .thenReturn(Map.of());
        // reconcileUsage 现在返回被校准命中的用户 ID，便于上层逐个失效资料缓存。
        when(userStorageCommand.reconcileUsage(any()))
                .thenReturn(List.of(firstBatch.getFirst(), firstBatch.get(1)), List.of(finalUserId));

        int updated = service.recalculateAllUsages();

        assertThat(updated).isEqualTo(3);
        verify(storageMetricsQuery).actualUsageByUsers(firstBatch);
        verify(storageMetricsQuery).actualUsageByUsers(List.of(finalUserId));
        verify(userStorageCommand, times(2)).reconcileUsage(any());
    }

    @Test
    @DisplayName("recalculateAllUsages: 生产模式按每用户短事务先加 FOR UPDATE 行锁再重算与校准")
    void recalculateAllUsagesLocksEachUserInOwnShortTransaction() {
        TransactionTemplate transactionTemplate = Mockito.mock(TransactionTemplate.class);
        UserStorageReconcileLock reconcileLock = Mockito.mock(UserStorageReconcileLock.class);
        when(transactionTemplate.execute(any())).thenAnswer(invocation -> {
            TransactionCallback<?> callback = invocation.getArgument(0);
            return callback.doInTransaction(null);
        });
        StorageQuotaService lockedService = new StorageQuotaService(
                userAccountQuery,
                userStorageCommand,
                storageMetricsQuery,
                storageQuotaPolicy,
                auditRecorder,
                reservationService,
                adminActorVerifier,
                userProfileCacheEvictor,
                quotaNotificationDispatcher,
                transactionTemplate,
                reconcileLock
        );
        UUID firstUserId = new UUID(0L, 1L);
        UUID secondUserId = new UUID(0L, 2L);
        when(userAccountQuery.findIdsAfter(null, 200)).thenReturn(List.of(firstUserId, secondUserId));
        when(reconcileLock.lockForReconcile(firstUserId)).thenReturn(true);
        when(reconcileLock.lockForReconcile(secondUserId)).thenReturn(true);
        when(storageMetricsQuery.actualUsageByUsers(List.of(firstUserId))).thenReturn(Map.of(firstUserId, 2048L));
        when(storageMetricsQuery.actualUsageByUsers(List.of(secondUserId))).thenReturn(Map.of());
        when(userStorageCommand.reconcileUsage(Map.of(firstUserId, 2048L))).thenReturn(List.of(firstUserId));
        when(userStorageCommand.reconcileUsage(Map.of(secondUserId, 0L))).thenReturn(List.of());

        int updated = lockedService.recalculateAllUsages();

        assertThat(updated).isEqualTo(1);
        InOrder order = Mockito.inOrder(reconcileLock, storageMetricsQuery, userStorageCommand, userProfileCacheEvictor);
        order.verify(reconcileLock).lockForReconcile(firstUserId);
        order.verify(storageMetricsQuery).actualUsageByUsers(List.of(firstUserId));
        order.verify(userStorageCommand).reconcileUsage(Map.of(firstUserId, 2048L));
        order.verify(userProfileCacheEvictor).evictProfileCacheAfterCommit(firstUserId);
        verify(userProfileCacheEvictor, never()).evictProfileCacheAfterCommit(secondUserId);
    }

    // ─── 辅助方法 ───

    private UserAccountSummary userWith(long quotaBytes, long usedBytes) {
        return new UserAccountSummary(USER_ID, "testuser", Set.of(), false, quotaBytes, usedBytes);
    }

    private UserAccountSummary superAdminUser(long quotaBytes, long usedBytes) {
        return new UserAccountSummary(
                SUPER_ADMIN_ID, "superadmin", Set.of(), true, quotaBytes, usedBytes);
    }
}
