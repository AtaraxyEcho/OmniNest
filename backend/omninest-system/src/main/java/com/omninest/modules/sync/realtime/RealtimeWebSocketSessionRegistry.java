package com.omninest.modules.sync.realtime;

import com.omninest.common.security.ClientIpResolver;
import com.omninest.common.security.SessionRevocationChecker;
import com.omninest.modules.sync.config.SyncEventProperties;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import jakarta.annotation.PostConstruct;
import java.io.IOException;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicLong;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpHeaders;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.WebSocketHandler;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.WebSocketHandlerDecorator;
import org.springframework.web.socket.handler.WebSocketHandlerDecoratorFactory;

/**
 * 跟踪当前 API 实例的原始 WebSocket 会话及认证生命周期。
 *
 * @author OmniNest
 */
@Slf4j
@Component
@ConditionalOnProperty(
        prefix = "omninest.runtime",
        name = "role",
        havingValue = "api",
        matchIfMissing = true
)
public class RealtimeWebSocketSessionRegistry implements WebSocketHandlerDecoratorFactory {
    private static final String ACTIVE_SESSION_METRIC = "omninest.sync.realtime.sessions.active";
    private static final String PENDING_SESSION_METRIC = "omninest.sync.realtime.sessions.pending";
    private static final String REJECTED_SESSION_METRIC = "omninest.sync.realtime.sessions.rejected";
    private static final String REASON_CAPACITY = "capacity";
    private static final String REASON_PENDING = "pending";
    private static final String REASON_IP_LIMIT = "ip_limit";
    private static final int DEFAULT_MAX_SESSIONS_PER_IP = 32;
    private static final long CAPACITY_WARNING_INTERVAL_NANOS = Duration.ofMinutes(1).toNanos();
    private static final CloseStatus CAPACITY_EXCEEDED_STATUS = new CloseStatus(1013, "Service capacity exceeded");

    private final SessionRevocationChecker sessionRevocationChecker;
    private final SyncEventProperties properties;
    private final MeterRegistry meterRegistry;
    private final ClientIpResolver clientIpResolver;
    private final Map<String, SessionContext> sessions = new ConcurrentHashMap<>();
    private final Map<String, AtomicInteger> sessionsPerIp = new ConcurrentHashMap<>();
    private final AtomicInteger activeSessionCount = new AtomicInteger();
    private final AtomicInteger pendingSessionCount = new AtomicInteger();
    private final AtomicLong lastCapacityWarningNanos = new AtomicLong(Long.MIN_VALUE);

    /**
     * Spring 注入主构造函数。
     *
     * @param sessionRevocationChecker 会话撤销检查
     * @param properties 实时同步配置
     * @param meterRegistry 指标注册表
     * @param clientIpResolver 可信代理边界内的客户端 IP 解析器
     */
    @Autowired
    public RealtimeWebSocketSessionRegistry(
            SessionRevocationChecker sessionRevocationChecker,
            SyncEventProperties properties,
            MeterRegistry meterRegistry,
            ClientIpResolver clientIpResolver
    ) {
        this.sessionRevocationChecker = sessionRevocationChecker;
        this.properties = properties;
        this.meterRegistry = meterRegistry;
        this.clientIpResolver = clientIpResolver;
    }

    /**
     * 单元测试兼容构造函数：不做可信代理解析，按直连地址归组。
     *
     * @param sessionRevocationChecker 会话撤销检查
     * @param properties 实时同步配置
     * @param meterRegistry 指标注册表
     */
    RealtimeWebSocketSessionRegistry(
            SessionRevocationChecker sessionRevocationChecker,
            SyncEventProperties properties,
            MeterRegistry meterRegistry
    ) {
        this(
                sessionRevocationChecker,
                properties,
                meterRegistry,
                (remoteAddress, forwardedFor, realIp) ->
                        remoteAddress == null || remoteAddress.isBlank() ? "unknown" : remoteAddress
        );
    }

    @PostConstruct
    void registerMetrics() {
        Gauge.builder(ACTIVE_SESSION_METRIC, activeSessionCount, AtomicInteger::get)
                .description("当前 API 实例占用的 WebSocket 传输槽位数量")
                .register(meterRegistry);
        Gauge.builder(PENDING_SESSION_METRIC, pendingSessionCount, AtomicInteger::get)
                .description("当前 API 实例内尚未完成 STOMP 认证的 WebSocket 连接数量")
                .register(meterRegistry);
    }

    /**
     * 装饰 WebSocket 处理器以登记和移除底层连接。
     *
     * @param handler 原始处理器
     * @return 会话跟踪处理器
     */
    @Override
    public WebSocketHandler decorate(WebSocketHandler handler) {
        return new WebSocketHandlerDecorator(handler) {
            @Override
            public void afterConnectionEstablished(WebSocketSession session) throws Exception {
                if (!tryAcquireSessionSlot()) {
                    rejectForCapacity(session, REASON_CAPACITY);
                    return;
                }
                // 握手成功的连接还没发 STOMP CONNECT，此时没有任何凭证可查。这类连接单独限流，
                // 否则无需登录只要挂住连接就能占满整实例容量，把已登录用户的实时连接全部挡在门外。
                if (!tryAcquirePendingSlot()) {
                    activeSessionCount.decrementAndGet();
                    rejectForCapacity(session, REASON_PENDING);
                    return;
                }
                String clientIp;
                try {
                    clientIp = resolveClientIp(session);
                } catch (RuntimeException exception) {
                    pendingSessionCount.decrementAndGet();
                    activeSessionCount.decrementAndGet();
                    throw exception;
                }
                if (!tryAcquireIpSlot(clientIp)) {
                    // 逆序回退前两段槽位：少回退一段都会在单 IP 洪泛后永久扣死全实例容量。
                    pendingSessionCount.decrementAndGet();
                    activeSessionCount.decrementAndGet();
                    rejectForCapacity(session, REASON_IP_LIMIT);
                    return;
                }
                boolean registered = false;
                try {
                    SessionContext previous = sessions.putIfAbsent(
                            session.getId(),
                            SessionContext.connected(session, Instant.now(), clientIp)
                    );
                    if (previous != null) {
                        releaseIpSlot(clientIp);
                        activeSessionCount.decrementAndGet();
                        pendingSessionCount.decrementAndGet();
                        rejectForCapacity(session, REASON_CAPACITY);
                        return;
                    }
                    registered = true;
                    super.afterConnectionEstablished(session);
                } catch (Exception | Error exception) {
                    if (registered) {
                        unregister(session.getId(), session);
                    }
                    throw exception;
                }
            }

            @Override
            public void afterConnectionClosed(WebSocketSession session, CloseStatus closeStatus) throws Exception {
                if (unregister(session.getId(), session)) {
                    super.afterConnectionClosed(session, closeStatus);
                }
            }
        };
    }

    /**
     * 将完成 STOMP CONNECT 认证的信息关联到底层会话。
     *
     * @param sessionId WebSocket 会话标识
     * @param userId 用户标识
     * @param sid 登录会话标识
     * @param issuedAt JWT 签发时间，用于权限变更后的陈旧令牌判定
     * @param expiresAt JWT 过期时间
     */
    public void authorize(
            String sessionId, UUID userId, UUID sid, Instant issuedAt, Instant expiresAt) {
        SessionContext current = sessions.get(sessionId);
        if (current == null || !current.session().isOpen()) {
            throw new RealtimeAuthenticationException("WebSocket 会话不存在或已关闭");
        }
        if (!sessions.replace(sessionId, current, current.authorized(userId, sid, issuedAt, expiresAt))) {
            throw new RealtimeAuthenticationException("WebSocket 会话已关闭");
        }
        // 只有从待认证态晋升时才归还待认证配额；同一连接重复 CONNECT 不得把计数扣成负数。
        if (current.userId() == null) {
            pendingSessionCount.decrementAndGet();
        }
    }

    /**
     * 定期关闭未及时认证、JWT 已过期或 sid 已撤销的连接。
     */
    @Scheduled(fixedDelayString = "${omninest.sync.realtime.session-audit-millis:10000}")
    public void closeInvalidSessions() {
        Instant now = Instant.now();
        sessions.forEach((sessionId, context) -> {
            if (shouldClose(context, now)) {
                close(sessionId, context.session());
            }
        });
    }

    private boolean shouldClose(SessionContext context, Instant now) {
        if (!context.session().isOpen()) {
            return true;
        }
        if (context.userId() == null || context.sid() == null || context.expiresAt() == null) {
            long timeout = Math.max(1L, properties.getRealtime().getAuthenticationTimeoutMillis());
            return context.connectedAt().plusMillis(timeout).isBefore(now);
        }
        if (!context.expiresAt().isAfter(now)) {
            return true;
        }
        // 与 HTTP 过滤器对称：保留会话的权限变更只写 user-revoked-before 时间戳，
        // 不撤销 sid；只看 isRevoked 会让旧令牌继续占用长连接。
        return sessionRevocationChecker.isRevoked(context.userId(), context.sid())
                || sessionRevocationChecker.isTokenStale(context.userId(), context.issuedAt());
    }

    private void close(String sessionId, WebSocketSession session) {
        // 先关连接、把摘除留给容器的 afterConnectionClosed：它会 unregister 后继续委托
        // 下层处理器，STOMP 才能销毁会话并发布断连事件。提前 unregister 会让那次委托
        // 被布尔门挡住，用户注册表里留下幽灵会话与心跳任务。
        if (!session.isOpen()) {
            unregister(sessionId, session);
            return;
        }
        try {
            session.close(CloseStatus.POLICY_VIOLATION);
        } catch (IOException ex) {
            log.debug("关闭无效 WebSocket 会话失败: sessionId={}", sessionId, ex);
            unregister(sessionId, session);
        }
    }

    private String resolveClientIp(WebSocketSession session) {
        String remoteAddress = session.getRemoteAddress() != null
                && session.getRemoteAddress().getAddress() != null
                ? session.getRemoteAddress().getAddress().getHostAddress()
                : null;
        HttpHeaders headers = session.getHandshakeHeaders();
        String forwardedFor = headers == null
                ? null
                : ClientIpResolver.joinHeaderValues(headers.get("X-Forwarded-For"));
        String realIp = headers == null ? null : headers.getFirst("X-Real-IP");
        return clientIpResolver.resolve(remoteAddress, forwardedFor, realIp);
    }

    private boolean tryAcquireIpSlot(String clientIp) {
        if (clientIp == null || clientIp.isBlank() || "unknown".equalsIgnoreCase(clientIp)) {
            return true;
        }
        // 在桶锁内原子完成上限检查、计数自增与建桶，消除与 releaseIpSlot 删空桶之间的竞态窗口。
        boolean[] acquired = {false};
        sessionsPerIp.compute(clientIp, (ip, counter) -> {
            if (counter == null) {
                acquired[0] = true;
                return new AtomicInteger(1);
            }
            if (counter.get() >= DEFAULT_MAX_SESSIONS_PER_IP) {
                return counter;
            }
            counter.incrementAndGet();
            acquired[0] = true;
            return counter;
        });
        return acquired[0];
    }

    private void releaseIpSlot(String clientIp) {
        if (clientIp == null || clientIp.isBlank() || "unknown".equalsIgnoreCase(clientIp)) {
            return;
        }
        sessionsPerIp.computeIfPresent(clientIp, (ip, counter) ->
                counter.decrementAndGet() <= 0 ? null : counter);
    }

    private boolean tryAcquireSessionSlot() {
        int limit = Math.max(1, properties.getRealtime().getMaxSessionsPerInstance());
        return tryAcquire(activeSessionCount, limit);
    }

    private boolean tryAcquirePendingSlot() {
        int limit = Math.max(1, properties.getRealtime().getMaxPendingSessionsPerInstance());
        return tryAcquire(pendingSessionCount, limit);
    }

    private boolean tryAcquire(AtomicInteger counter, int limit) {
        while (true) {
            int current = counter.get();
            if (current >= limit) {
                return false;
            }
            if (counter.compareAndSet(current, current + 1)) {
                return true;
            }
        }
    }

    private boolean unregister(String sessionId, WebSocketSession session) {
        // 循环 CAS 摘除：并发 authorize() 会用新 SessionContext 替换旧值，单次 remove(k, v) 失败会跳过 super.afterConnectionClosed 导致幽灵会话泄漏。
        while (true) {
            SessionContext current = sessions.get(sessionId);
            if (current == null || current.session() != session) {
                return false;
            }
            if (sessions.remove(sessionId, current)) {
                activeSessionCount.decrementAndGet();
                if (current.userId() == null) {
                    pendingSessionCount.decrementAndGet();
                }
                releaseIpSlot(current.clientIp());
                return true;
            }
        }
    }

    private void rejectForCapacity(WebSocketSession session, String reason) {
        meterRegistry.counter(REJECTED_SESSION_METRIC, "reason", reason).increment();
        logCapacityWarning(reason);
        if (!session.isOpen()) {
            return;
        }
        try {
            session.close(CAPACITY_EXCEEDED_STATUS);
        } catch (IOException exception) {
            log.debug("关闭超出容量的 WebSocket 会话失败: sessionId={}", session.getId(), exception);
        }
    }

    private void logCapacityWarning(String reason) {
        long now = System.nanoTime();
        long previous = lastCapacityWarningNanos.get();
        if ((previous != Long.MIN_VALUE && now - previous < CAPACITY_WARNING_INTERVAL_NANOS)
                || !lastCapacityWarningNanos.compareAndSet(previous, now)) {
            return;
        }
        log.warn("WebSocket 单实例连接容量已满: reason={}, activeSessions={}, pendingAuthSessions={}, "
                        + "sessionLimit={}, pendingLimit={}",
                reason,
                activeSessionCount.get(),
                pendingSessionCount.get(),
                Math.max(1, properties.getRealtime().getMaxSessionsPerInstance()),
                Math.max(1, properties.getRealtime().getMaxPendingSessionsPerInstance()));
    }

    private record SessionContext(
            WebSocketSession session,
            Instant connectedAt,
            String clientIp,
            UUID userId,
            UUID sid,
            Instant issuedAt,
            Instant expiresAt
    ) {
        private static SessionContext connected(
                WebSocketSession session, Instant connectedAt, String clientIp) {
            return new SessionContext(session, connectedAt, clientIp, null, null, null, null);
        }

        private SessionContext authorized(UUID userId, UUID sid, Instant issuedAt, Instant expiresAt) {
            return new SessionContext(session, connectedAt, clientIp, userId, sid, issuedAt, expiresAt);
        }
    }
}
