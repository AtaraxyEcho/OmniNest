package com.omninest.modules.file.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.playback.PlaybackSessionRecord;
import com.omninest.common.playback.PlaybackSessionStore;
import com.omninest.common.security.Permissions;
import com.omninest.common.security.SessionRevocationChecker;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * 滑动播放会话核心行为回归测试：创建、续约、硬寿命上限、会话撤销秒级切断与显式销毁。
 */
class PlaybackSessionServiceTest {

    private InMemorySessionStore store;
    private SessionRevocationChecker revocationChecker;
    private PlaybackSessionService service;

    @BeforeEach
    void setUp() {
        store = new InMemorySessionStore();
        revocationChecker = mock(SessionRevocationChecker.class);
        when(revocationChecker.isRevoked(any(), any())).thenReturn(false);
        when(revocationChecker.isTokenStale(any(), any())).thenReturn(false);
        service = new PlaybackSessionService(
                store,
                revocationChecker,
                "unit-test-secret-key-for-playback-session-0123456789",
                60,
                12
        );
    }

    @Test
    void createVerifyAndHeartbeatExtendsWithinMaxLifetime() {
        UUID userId = UUID.randomUUID();
        UUID authSessionId = UUID.randomUUID();
        UUID videoId = UUID.randomUUID();

        var issued = service.tryCreateSession(
                userId,
                authSessionId,
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId,
                null
        ).orElseThrow();

        assertTrue(service.isPlaybackSessionToken(issued.token()));
        PlaybackSessionRecord validated = service.requireValidSession(
                issued.token(),
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId
        );
        assertEquals(userId, validated.userId());
        assertEquals(videoId, validated.resourceId());

        // 模拟会话即将到达硬上限，续约不得越过 maxExpiresAt。
        Instant nearCap = Instant.now().plusSeconds(300);
        store.save(new PlaybackSessionRecord(
                issued.sessionId(),
                userId,
                authSessionId,
                validated.issuedAt(),
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId,
                null,
                false,
                Instant.now().plusSeconds(60),
                nearCap
        ));

        var heartbeat = service.heartbeat(
                userId,
                authSessionId,
                issued.sessionId(),
                List.of(Permissions.MEDIA_READ)
        );
        assertEquals(nearCap, heartbeat.expiresAt());
        assertEquals(nearCap, heartbeat.maxExpiresAt());
    }

    @Test
    void requireValidSessionImmediatelyRejectsRevokedAuthSessionEvenWhenLocallyCached() {
        UUID userId = UUID.randomUUID();
        UUID authSessionId = UUID.randomUUID();
        UUID videoId = UUID.randomUUID();

        var issued = service.tryCreateSession(
                userId,
                authSessionId,
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId,
                null
        ).orElseThrow();

        assertNotNull(service.requireValidSession(
                issued.token(),
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId
        ));

        when(revocationChecker.isRevoked(eq(userId), eq(authSessionId))).thenReturn(true);

        BusinessException exception = assertThrows(BusinessException.class, () -> service.requireValidSession(
                issued.token(),
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId
        ));
        assertEquals(ErrorCode.FORBIDDEN, exception.errorCode());
    }

    @Test
    void requireValidSessionRejectsStalePermissionsAndTamperedSignature() {
        UUID userId = UUID.randomUUID();
        UUID authSessionId = UUID.randomUUID();
        UUID accountId = UUID.randomUUID();

        var issued = service.tryCreateSession(
                userId,
                authSessionId,
                PlaybackSessionService.RESOURCE_EXTERNAL_FILE,
                accountId,
                "docs/report.pdf"
        ).orElseThrow();

        assertThrows(BusinessException.class, () -> service.requireValidSession(
                issued.token() + "x",
                PlaybackSessionService.RESOURCE_EXTERNAL_FILE,
                accountId
        ));

        when(revocationChecker.isTokenStale(eq(userId), any())).thenReturn(true);
        BusinessException stale = assertThrows(BusinessException.class, () -> service.requireValidSession(
                issued.token(),
                PlaybackSessionService.RESOURCE_EXTERNAL_FILE,
                accountId
        ));
        assertEquals(ErrorCode.FORBIDDEN, stale.errorCode());
    }

    @Test
    void revokeDeletesSessionAndRejectsForeignUser() {
        UUID ownerId = UUID.randomUUID();
        UUID otherUserId = UUID.randomUUID();
        UUID videoId = UUID.randomUUID();

        var issued = service.tryCreateSession(
                ownerId,
                UUID.randomUUID(),
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId,
                null
        ).orElseThrow();

        BusinessException forbidden = assertThrows(
                BusinessException.class,
                () -> service.revoke(otherUserId, issued.sessionId())
        );
        assertEquals(ErrorCode.FORBIDDEN, forbidden.errorCode());
        assertTrue(store.find(issued.sessionId()).isPresent());

        service.revoke(ownerId, issued.sessionId());
        assertFalse(store.find(issued.sessionId()).isPresent());
        assertThrows(BusinessException.class, () -> service.requireValidSession(
                issued.token(),
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId
        ));
    }

    @Test
    void heartbeatRejectsExpiredSessionWithoutResurrection() {
        UUID userId = UUID.randomUUID();
        UUID authSessionId = UUID.randomUUID();
        UUID videoId = UUID.randomUUID();

        var issued = service.tryCreateSession(
                userId,
                authSessionId,
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId,
                null
        ).orElseThrow();

        Instant expiredAt = Instant.now().minusSeconds(10);
        store.save(new PlaybackSessionRecord(
                issued.sessionId(),
                userId,
                authSessionId,
                Instant.now().minusSeconds(3700),
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId,
                null,
                false,
                expiredAt,
                Instant.now().plusSeconds(3600)
        ));

        BusinessException exception = assertThrows(BusinessException.class, () -> service.heartbeat(
                userId,
                authSessionId,
                issued.sessionId(),
                List.of(Permissions.MEDIA_READ)
        ));
        assertEquals(ErrorCode.FORBIDDEN, exception.errorCode());
        assertFalse(store.find(issued.sessionId()).isPresent());
    }

    @Test
    void requireValidSessionFailsClosedWhenIssuedAtIsMissing() {
        UUID userId = UUID.randomUUID();
        UUID authSessionId = UUID.randomUUID();
        UUID videoId = UUID.randomUUID();

        var issued = service.tryCreateSession(
                userId,
                authSessionId,
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId,
                null
        ).orElseThrow();

        store.save(new PlaybackSessionRecord(
                issued.sessionId(),
                userId,
                authSessionId,
                null,
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId,
                null,
                false,
                Instant.now().plusSeconds(600),
                Instant.now().plusSeconds(3600)
        ));

        BusinessException exception = assertThrows(BusinessException.class, () -> service.requireValidSession(
                issued.token(),
                PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                videoId
        ));
        assertEquals(ErrorCode.FORBIDDEN, exception.errorCode());
    }

    private static final class InMemorySessionStore implements PlaybackSessionStore {

        private final Map<String, PlaybackSessionRecord> sessions = new ConcurrentHashMap<>();

        @Override
        public void save(PlaybackSessionRecord record) {
            sessions.put(record.sessionId(), record);
        }

        @Override
        public Optional<PlaybackSessionRecord> find(String sessionId) {
            return Optional.ofNullable(sessions.get(sessionId));
        }

        @Override
        public void delete(String sessionId) {
            sessions.remove(sessionId);
        }
    }
}
