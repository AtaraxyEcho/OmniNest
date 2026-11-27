package com.omninest.modules.user.service;

import com.omninest.modules.user.domain.AuthActiveSession;
import com.omninest.modules.user.repository.ActiveSessionRepository;
import java.time.Duration;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * 批量撤销用户会话，并在业务事务提交后发布撤销结果。
 *
 * @author OmniNest
 */
@Service
@RequiredArgsConstructor
public class UserSessionRevocationService {

    private static final Duration REVOCATION_TTL = Duration.ofDays(30);

    private final ActiveSessionRepository activeSessionRepository;
    private final SessionRevocationService sessionRevocationService;

    /**
     * 撤销指定用户集合的全部活跃会话。
     *
     * @param userIds 用户标识集合
     * @param reason  撤销原因
     */
    @Transactional(rollbackFor = Exception.class)
    public void revokeAll(Collection<UUID> userIds, String reason) {
        if (userIds == null || userIds.isEmpty()) {
            return;
        }
        List<UUID> targetUserIds = List.copyOf(userIds);
        Instant cutoff = Instant.now();
        List<AuthActiveSession> sessions = activeSessionRepository.findByUserIdInAndRevokedAtIsNull(targetUserIds);
        Map<UUID, List<UUID>> sessionsByUser = Map.of();
        if (!sessions.isEmpty()) {
            activeSessionRepository.revokeByUserIdIn(targetUserIds, reason);
            sessionsByUser = sessions.stream().collect(Collectors.groupingBy(
                    AuthActiveSession::getUserId,
                    Collectors.mapping(AuthActiveSession::getId, Collectors.toList())
            ));
            sessionsByUser.forEach(sessionRevocationService::recordRevocations);
        }
        // 即便当前无活跃会话，也要推进 access_cutoff_at，使重置密码/强制改密/重置 2FA 之前预签发的
        // 5 分钟登录挑战令牌（2fa / password_change）与访问令牌同步失效。
        registerAfterCommit(
                sessionsByUser,
                () -> targetUserIds.forEach(
                        uid -> sessionRevocationService.invalidateAccessTokensBefore(uid, cutoff)));
    }

    /**
     * 撤销指定用户除保留会话外的全部活跃会话，供修改密码等自助操作保留当前登录态。
     *
     * @param userId        用户标识
     * @param keepSessionId 需要保留的当前会话 ID；为 null 时等价于撤销全部会话
     * @param reason        撤销原因
     */
    @Transactional(rollbackFor = Exception.class)
    public void revokeAllExcept(UUID userId, UUID keepSessionId, String reason) {
        List<AuthActiveSession> sessions = activeSessionRepository
                .findByUserIdAndRevokedAtIsNullOrderByCreatedAtDesc(userId);
        List<UUID> sessionIds = sessions.stream()
                .map(AuthActiveSession::getId)
                .filter(sessionId -> keepSessionId == null || !sessionId.equals(keepSessionId))
                .toList();
        Instant permissionCutoff = Instant.now();
        if (!sessionIds.isEmpty()) {
            if (keepSessionId == null) {
                activeSessionRepository.revokeByUserIdIn(List.of(userId), reason);
            } else {
                activeSessionRepository.revokeByUserIdExcluding(userId, keepSessionId, reason);
            }
            sessionRevocationService.recordRevocations(userId, sessionIds);
        }
        // 保留会话的权限变更不会撤销 sid，旧访问令牌仍携带变更前的高权限声明；
        // 无论是否还有其它会话，都要把截止时间推进到本次变更之后。
        registerAfterCommit(
                sessionIds.isEmpty() ? Map.of() : Map.of(userId, sessionIds),
                () -> sessionRevocationService.invalidateAccessTokensBefore(userId, permissionCutoff));
    }

    private void registerAfterCommit(Map<UUID, List<UUID>> sessionsByUser) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            writeBlacklist(sessionsByUser);
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                writeBlacklist(sessionsByUser);
            }
        });
    }

    private void registerAfterCommit(Map<UUID, List<UUID>> sessionsByUser, Runnable afterCommitAction) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            writeBlacklist(sessionsByUser);
            afterCommitAction.run();
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                writeBlacklist(sessionsByUser);
                afterCommitAction.run();
            }
        });
    }

    private void writeBlacklist(Map<UUID, List<UUID>> sessionsByUser) {
        sessionsByUser.forEach((userId, sessionIds) ->
                sessionRevocationService.publishRevocations(userId, sessionIds, REVOCATION_TTL));
    }
}
