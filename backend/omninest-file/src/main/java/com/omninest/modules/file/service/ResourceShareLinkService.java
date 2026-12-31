package com.omninest.modules.file.service;

import com.omninest.common.cache.ReadThroughCache;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.common.security.CredentialCipher;
import com.omninest.modules.file.domain.ShareLink;
import com.omninest.modules.file.dto.ResourceShareLinkDto;
import com.omninest.modules.file.dto.ShareAccessSessionDto;
import com.omninest.modules.file.repository.ShareLinkRepository;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Duration;
import java.time.Instant;
import java.util.Collection;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 通用资源分享链接应用服务。
 *
 * <p>密码哈希与比对（BCrypt）统一放在事务边界之外：分享访问是公开热路径，
 * 每次错输都会触发一次 250-350ms 的计算，若包在事务里会持续占住连接池。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ResourceShareLinkService {

    private final ShareLinkRepository shareLinkRepository;
    private final PasswordEncoder passwordEncoder;
    private final ShareAccessSessionService shareAccessSessionService;
    private final RateLimitService rateLimitService;
    private final CredentialCipher credentialCipher;
    private final ReadThroughCache readThroughCache;
    private final TransactionTemplate transactionTemplate;

    /**
     * 校验密码并创建短期会话，不消费分享访问次数。
     *
     * <p>不声明事务：本方法只有一次链接读取，读取后还要跑一次 BCrypt 比对。
     * 若整段包在事务里，BCrypt 的 250-350ms 会一直占着数据库连接，而比对结果
     * 并不参与任何写入，开事务没有收益。
     */
    public ShareAccessSessionDto issueSession(
            String rawToken,
            String password,
            String expectedResourceType,
            String clientAddress
    ) {
        String tokenHash = sha256(rawToken);
        requireAuthenticationRateLimit(tokenHash, clientAddress);
        ShareLink link = requireConsumableLink(tokenHash, expectedResourceType);
        verifyPassword(link, password, clientAddress);
        ShareAccessSessionService.IssuedSession session = shareAccessSessionService.issue(
                tokenHash,
                sessionResourceType(expectedResourceType, link),
                link.getExpiresAt()
        );
        return new ShareAccessSessionDto(session.token(), session.expiresAt());
    }

    /**
     * 校验密码、消费一次访问次数并创建短期会话。
     *
     * <p>密码比对在事务外完成，事务只覆盖消费次数与会话签发两步。
     */
    public ShareAccessSessionDto issueConsumedSession(
            String rawToken,
            String password,
            String expectedResourceType,
            String clientAddress
    ) {
        String tokenHash = sha256(rawToken);
        requireAuthenticationRateLimit(tokenHash, clientAddress);
        ShareLink link = requireConsumableLink(tokenHash, expectedResourceType);
        verifyPassword(link, password, clientAddress);
        return transactionTemplate.execute(status -> {
            consume(link);
            ShareAccessSessionService.IssuedSession session = shareAccessSessionService.issueConsumed(
                    tokenHash,
                    sessionResourceType(expectedResourceType, link),
                    link.getExpiresAt()
            );
            return new ShareAccessSessionDto(session.token(), session.expiresAt());
        });
    }

    /**
     * 会话必须绑定具体资源类型：文件分享调用方传 null（类型由链接决定），
     * 直接存 null 会让后续 requireAnySession 的 equals 校验抛 NPE。
     */
    private String sessionResourceType(String expectedResourceType, ShareLink link) {
        return expectedResourceType == null ? link.getResourceType() : expectedResourceType;
    }

    /** 校验会话并消费一次分享访问次数。 */
    @Transactional(rollbackFor = Exception.class)
    public ResourceShareLinkDto authorizeSession(
            String rawToken,
            String sessionToken,
            String expectedResourceType
    ) {
        String tokenHash = sha256(rawToken);
        requireSessionRateLimit(tokenHash);
        ShareLink link = requireConsumableLink(tokenHash, expectedResourceType);
        shareAccessSessionService.require(sessionToken, tokenHash, expectedResourceType);
        consume(link);
        ShareLink consumed = shareLinkRepository.findById(link.getId())
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "分享链接不存在"));
        return toDto(consumed, null);
    }

    /** 校验会话但不消费访问次数，供公开预览使用。 */
    @Transactional(readOnly = true)
    public ResourceShareLinkDto requireSession(
            String rawToken,
            String sessionToken,
            String expectedResourceType
    ) {
        String tokenHash = sha256(rawToken);
        requireSessionRateLimit(tokenHash);
        ShareLink link = requireValidLink(tokenHash, expectedResourceType);
        shareAccessSessionService.require(sessionToken, tokenHash, expectedResourceType);
        return toDto(link, null);
    }

    /** 校验文件分享会话，资源类型由分享链接决定。 */
    @Transactional(readOnly = true)
    public ResourceShareLinkDto requireAnySession(String rawToken, String sessionToken) {
        String tokenHash = sha256(rawToken);
        requireSessionRateLimit(tokenHash);
        ShareLink link = requireValidLink(tokenHash, null);
        shareAccessSessionService.require(sessionToken, tokenHash, link.getResourceType());
        return toDto(link, null);
    }

    /**
     * 校验文件分享会话并消费一次访问次数，供「转存到我的网盘」这类写入口使用。
     *
     * <p>转存若与只读预览共用 {@link #requireAnySession}，一枚 10 分钟会话可以被无限次
     * 复用并分发给任意账号，maxAccessCount 就退化成了只在建会话时生效的软提示。</p>
     */
    @Transactional(rollbackFor = Exception.class)
    public void consumeAnySession(String rawToken, String sessionToken) {
        String tokenHash = sha256(rawToken);
        requireSessionRateLimit(tokenHash);
        // 签发会话时已消费过 1 次额度的单次分享：允许该会话首次转存复用本次额度，
        // 后续再次复用同一会话则必须重新扣减 access_count，兼顾 maxAccessCount=1 可用性与防无限重放。
        if (shareAccessSessionService.isPreConsumed(sessionToken)) {
            ShareLink link = requireValidLink(tokenHash, null);
            shareAccessSessionService.require(sessionToken, tokenHash, link.getResourceType());
            boolean firstAcceptCredit = rateLimitService.tryAcquire(
                    "share:session:accept-credit:" + sha256(sessionToken),
                    1,
                    Duration.ofMinutes(15)
            );
            if (firstAcceptCredit) {
                return;
            }
        }
        ShareLink link = requireConsumableLink(tokenHash, null);
        shareAccessSessionService.require(sessionToken, tokenHash, link.getResourceType());
        consume(link);
    }

    /**
     * 创建资源分享链接。
     *
     * <p>密码哈希在事务外计算，事务只做一次插入。
     *
     * @param ownerUserId 所有者用户 ID
     * @param resourceType 资源类型
     * @param resourceId 资源 ID
     * @param password 可选访问密码
     * @param expiresAt 可选过期时间
     * @param maxAccessCount 可选最大访问次数
     * @return 分享链接描述符
     */
    public ResourceShareLinkDto create(
            UUID ownerUserId,
            String resourceType,
            UUID resourceId,
            String password,
            Instant expiresAt,
            Integer maxAccessCount) {
        return create(
                ownerUserId,
                resourceType,
                resourceId,
                password,
                expiresAt,
                maxAccessCount,
                true,
                true
        );
    }

    /**
     * 创建资源分享链接，可附带照片分享策略。
     *
     * <p>BCrypt Strength 12 单次约 250-350ms，放在事务内会让连接被整段占用，
     * 因此先算哈希，再进入只做插入的事务。
     *
     * @param includeLocation 公开访问是否包含位置（非照片类型忽略）
     * @param originalQuality 公开访问是否签发原图（非照片类型忽略）
     */
    public ResourceShareLinkDto create(
            UUID ownerUserId,
            String resourceType,
            UUID resourceId,
            String password,
            Instant expiresAt,
            Integer maxAccessCount,
            boolean includeLocation,
            boolean originalQuality) {
        String passwordHash = null;
        if (password != null && !password.isBlank()) {
            SharePasswordPolicy.requireEncodable(password);
            passwordHash = passwordEncoder.encode(password);
        }
        final String finalPasswordHash = passwordHash;
        return transactionTemplate.execute(status -> createInTransaction(
                ownerUserId,
                resourceType,
                resourceId,
                finalPasswordHash,
                expiresAt,
                maxAccessCount,
                includeLocation,
                originalQuality
        ));
    }

    private ResourceShareLinkDto createInTransaction(
            UUID ownerUserId,
            String resourceType,
            UUID resourceId,
            String passwordHash,
            Instant expiresAt,
            Integer maxAccessCount,
            boolean includeLocation,
            boolean originalQuality) {
        String rawToken = UUID.randomUUID().toString().replace("-", "");
        ShareLink share = new ShareLink();
        share.setOwnerUserId(ownerUserId);
        share.setResourceType(resourceType);
        share.setResourceId(resourceId);
        share.setTokenHash(sha256(rawToken));
        // 密文令牌支持所有者日后重新复制链接地址；公开校验仍是哈希比对。
        share.setTokenCipher(credentialCipher.encrypt(rawToken));
        share.setExpiresAt(expiresAt);
        share.setMaxAccessCount(maxAccessCount);
        share.setIncludeLocation(includeLocation);
        share.setOriginalQuality(originalQuality);
        if (passwordHash != null) {
            share.setPasswordHash(passwordHash);
        }
        return toDto(shareLinkRepository.save(share), rawToken);
    }

    /**
     * 列出所有者指定资源仍有效的分享链接。
     *
     * 已撤销（{@code disabledAt} 非空）的链接不返回：撤销是软删除，公开访问
     * 依据同一字段拒绝，管理界面同样不应再显示它们。资源级链接数量级很小，
     * 在此过滤即可，无需新增仓储查询方法。
     *
     * 令牌以密文回传解密后的明文，使所有者能重新复制既有链接地址；公开访问
     * 路径不经过本方法，不暴露令牌。
     *
     * @param ownerUserId 所有者用户 ID
     * @param resourceId 资源 ID
     * @return 仍有效的分享链接描述符列表
     */
    @Transactional(readOnly = true)
    public List<ResourceShareLinkDto> list(UUID ownerUserId, UUID resourceId) {
        return shareLinkRepository.findByOwnerUserIdAndResourceIdIn(ownerUserId, List.of(resourceId))
                .stream()
                .filter(link -> link.getDisabledAt() == null)
                .map(link -> toDto(link, revealToken(link)))
                .toList();
    }

    /**
     * 解密链接的明文令牌；历史数据或密钥不可用时返回 null，调用方按"无地址"处理。
     */
    private String revealToken(ShareLink link) {
        String cipher = link.getTokenCipher();
        if (cipher == null || cipher.isBlank()) {
            return null;
        }
        try {
            return credentialCipher.decrypt(cipher);
        } catch (RuntimeException error) {
            log.debug("分享令牌解密失败，按无地址处理: errorType={}", error.getClass().getSimpleName());
            return null;
        }
    }

    /**
     * 原地更新分享链接的可变属性，令牌保持不变。
     *
     * <p>分享链接的地址是身份而不是凭据：有效期、密码与可见范围都属于这条链接的
     * 可变属性。改设置若走"撤销 + 重建"会更换令牌，等于让所有者已经发出去的地址
     * 当场失效，因此本方法只改属性、不换身份。
     *
     * <p>除密码外，入参按"整体替换可变属性"解释，不做字段缺省判断：
     * {@code expiresAt} 为 null 表示永久有效，{@code maxAccessCount} 为 null 表示
     * 不限访问次数。调用方必须持有该链接的完整当前设置，避免漏传字段被静默重置。
     *
     * <p>密码单独走缺省语义：口令只存哈希，调用方无法回读明文，若把"未携带"当成
     * "清除"，则改有效期或可见范围会顺带抹掉已发出的提取码。因此 {@code password}
     * 为 null 表示保持原密码不变，空白串才是显式清除。
     *
     * <p>已通过的访客会话不落库且最长 10 分钟自然过期（见
     * {@link ShareAccessSessionService}），因此改密后的残留访问窗口由该 TTL
     * 兜住，不额外维护按令牌撤销的反向索引。分享链接本体带 5 分钟读缓存，
     * 更新后必须失效，否则旧密码与旧有效期仍会继续生效一段时间。
     *
     * @param ownerUserId 所有者用户 ID
     * @param shareId 分享链接 ID
     * @param password 新访问密码，null 表示保持不变，空白表示清除
     * @param expiresAt 新过期时间，null 表示永久有效
     * @param maxAccessCount 新访问次数上限，null 表示不限
     * @param includeLocation 公开访问是否包含位置
     * @param originalQuality 公开访问是否签发原图
     * @return 更新后的分享链接描述符，含可供重新复制的明文令牌
     */
    public ResourceShareLinkDto update(
            UUID ownerUserId,
            UUID shareId,
            String password,
            Instant expiresAt,
            Integer maxAccessCount,
            boolean includeLocation,
            boolean originalQuality) {
        return update(
                ownerUserId,
                shareId,
                null,
                password,
                expiresAt,
                maxAccessCount,
                includeLocation,
                originalQuality
        );
    }

    /**
     * 原地更新指定资源类型白名单内的分享链接，防止低权限域端点越界修改其他域分享。
     */
    public ResourceShareLinkDto update(
            UUID ownerUserId,
            UUID shareId,
            Collection<String> allowedResourceTypes,
            String password,
            Instant expiresAt,
            Integer maxAccessCount,
            boolean includeLocation,
            boolean originalQuality) {
        // 事务外先算密码哈希：空白串表示清除密码，不需要哈希。
        boolean passwordProvided = password != null;
        String passwordHash = null;
        if (passwordProvided && !password.isBlank()) {
            SharePasswordPolicy.requireEncodable(password);
            passwordHash = passwordEncoder.encode(password);
        }
        final String finalPasswordHash = passwordHash;
        return transactionTemplate.execute(status -> updateInTransaction(
                ownerUserId,
                shareId,
                allowedResourceTypes,
                passwordProvided,
                finalPasswordHash,
                expiresAt,
                maxAccessCount,
                includeLocation,
                originalQuality
        ));
    }

    private ResourceShareLinkDto updateInTransaction(
            UUID ownerUserId,
            UUID shareId,
            Collection<String> allowedResourceTypes,
            boolean passwordProvided,
            String passwordHash,
            Instant expiresAt,
            Integer maxAccessCount,
            boolean includeLocation,
            boolean originalQuality) {
        ShareLink share = shareLinkRepository.findByIdAndOwnerUserId(shareId, ownerUserId)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "分享链接不存在"));
        if (allowedResourceTypes != null && !allowedResourceTypes.isEmpty()
                && !allowedResourceTypes.contains(share.getResourceType())) {
            throw new BusinessException(ErrorCode.NOT_FOUND, "分享链接不存在");
        }
        if (share.getDisabledAt() != null) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "分享链接已撤销");
        }
        if (expiresAt != null && expiresAt.isBefore(Instant.now())) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "过期时间必须晚于当前时间");
        }
        if (maxAccessCount != null && maxAccessCount <= 0) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "访问次数上限必须大于 0");
        }
        if (maxAccessCount != null && share.getAccessCount() > maxAccessCount) {
            throw new BusinessException(
                    ErrorCode.PARAM_ERROR,
                    "访问次数上限不能低于已访问次数 " + share.getAccessCount()
            );
        }
        share.setExpiresAt(expiresAt);
        share.setMaxAccessCount(maxAccessCount);
        share.setIncludeLocation(includeLocation);
        share.setOriginalQuality(originalQuality);
        if (passwordProvided) {
            share.setPasswordHash(passwordHash);
        }
        ShareLink saved = shareLinkRepository.save(share);
        invalidateCacheAfterCommit(List.of("omninest:share:link:" + saved.getTokenHash()));
        return toDto(saved, revealToken(saved));
    }

    /**
     * 撤销所有者的分享链接。
     *
     * @param ownerUserId 所有者用户 ID
     * @param shareId 分享链接 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void revoke(UUID ownerUserId, UUID shareId) {
        revoke(ownerUserId, shareId, null);
    }

    /**
     * 撤销指定资源类型白名单内的分享链接，防止相册端点越界撤销文件分享。
     */
    @Transactional(rollbackFor = Exception.class)
    public void revoke(UUID ownerUserId, UUID shareId, Collection<String> allowedResourceTypes) {
        ShareLink share = shareLinkRepository.findByIdAndOwnerUserId(shareId, ownerUserId)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "分享链接不存在"));
        if (allowedResourceTypes != null && !allowedResourceTypes.isEmpty()
                && !allowedResourceTypes.contains(share.getResourceType())) {
            throw new BusinessException(ErrorCode.NOT_FOUND, "分享链接不存在");
        }
        share.setDisabledAt(Instant.now());
        shareLinkRepository.save(share);
        // 单条撤销同样必须在事务提交后失效读缓存，避免并发读把未提交前的旧链接回填 Redis。
        invalidateCacheAfterCommit(List.of("omninest:share:link:" + share.getTokenHash()));
    }

    /**
     * 一次性撤销指定资源的全部有效分享链接。
     *
     * 单条批量更新为全有或全无，因此结果是撤销条数而非逐项状态。
     * 调用方必须已完成资源归属校验：批量更新按资源 ID 生效，不重复校验所有者。
     *
     * @param resourceId 资源 ID
     * @return 被撤销的链接条数
     */
    @Transactional(rollbackFor = Exception.class)
    public int revokeAll(UUID resourceId) {
        List<ShareLink> active = shareLinkRepository.findByResourceIdAndDisabledAtIsNull(resourceId);
        if (active.isEmpty()) {
            return 0;
        }
        shareLinkRepository.disableByResourceId(resourceId, Instant.now());
        // 批量撤销延后至事务提交后失效访问缓存，防止提交窗口内脏回填。
        invalidateCacheAfterCommit(active.stream()
                .map(link -> "omninest:share:link:" + link.getTokenHash())
                .toList());
        return active.size();
    }

    /**
     * 一次性撤销一批资源的全部有效分享链接。
     *
     * @param resourceIds 资源 ID 集合
     * @return 被撤销的链接条数
     */
    @Transactional(rollbackFor = Exception.class)
    public int revokeAllByResourceIds(Collection<UUID> resourceIds) {
        if (resourceIds == null || resourceIds.isEmpty()) {
            return 0;
        }
        List<ShareLink> active = shareLinkRepository.findByResourceIdInAndDisabledAtIsNull(resourceIds);
        if (active.isEmpty()) {
            return 0;
        }
        shareLinkRepository.disableByResourceIdIn(resourceIds, Instant.now());
        invalidateCacheAfterCommit(active.stream()
                .map(link -> "omninest:share:link:" + link.getTokenHash())
                .toList());
        return active.size();
    }

    /**
     * 校验公开分享访问并原子增加访问次数。
     *
     * <p>链接读取与密码比对都在事务外，事务只覆盖消费次数与回读最新计数。
     * 密码错误是最常见的访客路径，不能让每次错输都占住连接跑一次 BCrypt。
     *
     * @param rawToken 原始分享令牌
     * @param password 可选访问密码
     * @param expectedResourceType 期望的资源类型
     * @return 已授权的分享链接描述符
     */
    public ResourceShareLinkDto authorize(String rawToken, String password, String expectedResourceType) {
        ShareLink link = requireConsumableLink(sha256(rawToken), expectedResourceType);
        verifyPassword(link, password, null);
        return transactionTemplate.execute(status -> {
            consume(link);
            ShareLink consumed = shareLinkRepository.findById(link.getId())
                    .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "分享链接不存在"));
            return toDto(consumed, null);
        });
    }

    /**
     * 解析分享链接目标但不消费访问次数。
     *
     * <p>供业务模块在扣减访问配额前校验目标资源仍然可见（例如照片已移入回收站），
     * 避免一次必然失败的访问白白消耗一次配额。</p>
     *
     * @param rawToken 分享明文 token
     * @param expectedResourceType 期望的资源类型
     * @return 分享目标的归属与资源标识
     */
    public ShareTarget resolveTarget(String rawToken, String expectedResourceType) {
        ShareLink link = requireConsumableLink(sha256(rawToken), expectedResourceType);
        return new ShareTarget(link.getOwnerUserId(), link.getResourceId(), link.getResourceType());
    }

    /**
     * 分享链接目标的最小只读描述。
     *
     * @param ownerUserId 分享创建者
     * @param resourceId 资源标识
     * @param resourceType 资源类型
     */
    public record ShareTarget(UUID ownerUserId, UUID resourceId, String resourceType) {
    }

    private ShareLink requireValidLink(String tokenHash, String expectedResourceType) {
        ShareLink link = shareLinkRepository.findByTokenHash(tokenHash)
                .filter(candidate -> expectedResourceType == null || expectedResourceType.equals(candidate.getResourceType()))
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "分享链接不存在"));
        if (link.getDisabledAt() != null) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "分享链接已撤销");
        }
        if (link.getExpiresAt() != null && link.getExpiresAt().isBefore(Instant.now())) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "分享链接已过期");
        }
        return link;
    }

    /**
     * 校验链接并确认仍有可消费的访问次数。
     *
     * <p>只用于「新建会话」或「即将消费」的入口。已签发会话的只读校验必须继续使用
     * {@link #requireValidLink}：最后一次消费恰好把计数推到上限时，该会话本身仍然有效。</p>
     */
    private ShareLink requireConsumableLink(String tokenHash, String expectedResourceType) {
        ShareLink link = requireValidLink(tokenHash, expectedResourceType);
        if (link.getMaxAccessCount() != null && link.getAccessCount() >= link.getMaxAccessCount()) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "分享链接访问次数已达上限");
        }
        return link;
    }

    /**
     * 校验访问密码。调用方必须位于事务之外，BCrypt 计算不得占用连接。
     *
     * <p>失败额度必须在 BCrypt 之前扣减：先比对后扣减会让锁定期的正确密码直接
     * 返回成功，5 次失败上限被放大到总额度；同时用"锁定期一律 429"取代
     * "密码错 403 / 密码对 200"的差异，避免把锁定状态变成密码正确性神谕。</p>
     */
    private void verifyPassword(ShareLink link, String password, String clientAddress) {
        if (link.getPasswordHash() == null || link.getPasswordHash().isBlank()) {
            return;
        }
        // 未提交口令只是"页面首次探测"，不属于错误尝试；必须先返回密码要求，
        // 否则访客刷新几次就会耗尽该链接的全局错误额度。
        if (password == null || password.isBlank()) {
            throw new BusinessException(ErrorCode.SHARE_PASSWORD_REQUIRED, "需要访问密码");
        }
        String address = sha256(clientAddress == null || clientAddress.isBlank() ? "unknown" : clientAddress);
        // 总额度只防止无限次 BCrypt 计算；成功解锁不消耗失败额度。
        if (!rateLimitService.tryAcquire(
                "share-pwd-total:" + link.getTokenHash() + ":" + address,
                30,
                Duration.ofMinutes(15))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "访问过于频繁，请稍后再试");
        }
        String attemptKey = "share-pwd-attempt:" + link.getTokenHash() + ":" + address;
        if (!rateLimitService.tryAcquire(attemptKey, 5, Duration.ofMinutes(15))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "密码尝试次数过多，请稍后再试");
        }
        if (passwordEncoder.matches(password, link.getPasswordHash())) {
            rateLimitService.release(attemptKey);
            return;
        }
        throw new BusinessException(ErrorCode.PASSWORD_INVALID, "密码错误");
    }

    /**
     * 公开访问鉴权限流：先判单 IP，再判单链接全局。
     *
     * <p>顺序不能反：全局桶先扣减时，任意匿名者每分钟 10 次错误请求就能把
     * 该链接对所有正常访客锁死。全局阈值同时保持在单 IP 阈值的 4 倍以上，
     * 且单 IP 先被自身额度拦截，单个来源无法打满全局桶。</p>
     */
    private void requireAuthenticationRateLimit(String tokenHash, String clientAddress) {
        if (clientAddress != null
                && !rateLimitService.tryAcquire(
                "share-auth:ip:" + sha256(clientAddress), 30, Duration.ofMinutes(1))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "访问过于频繁，请稍后再试");
        }
        if (!rateLimitService.tryAcquire("share-auth:token:" + tokenHash, 120, Duration.ofMinutes(1))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "访问过于频繁，请稍后再试");
        }
    }

    private void requireSessionRateLimit(String tokenHash) {
        if (!rateLimitService.tryAcquire(
                "share-session:token:" + tokenHash,
                120,
                Duration.ofMinutes(1))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "访问过于频繁，请稍后再试");
        }
    }

    private void consume(ShareLink link) {
        Instant now = Instant.now();
        if (shareLinkRepository.consumeAccess(link.getId(), now) == 0) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "分享链接访问次数已达上限");
        }
        // 文件分享的只读路径走同一枚 Redis 元数据缓存；在事务提交后淘汰，防止提交窗口脏回填。
        invalidateCacheAfterCommit(List.of("omninest:share:link:" + link.getTokenHash()));
    }

    private void invalidateCacheAfterCommit(List<String> keys) {
        if (keys.isEmpty()) {
            return;
        }
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    keys.forEach(readThroughCache::invalidate);
                }
            });
            return;
        }
        keys.forEach(readThroughCache::invalidate);
    }

    private ResourceShareLinkDto toDto(ShareLink share, String rawToken) {
        return new ResourceShareLinkDto(
                share.getId(),
                rawToken,
                share.getResourceType(),
                share.getResourceId(),
                share.getExpiresAt(),
                share.getMaxAccessCount(),
                share.getAccessCount(),
                share.getPasswordHash() != null && !share.getPasswordHash().isBlank(),
                share.isIncludeLocation(),
                share.isOriginalQuality(),
                share.getCreatedAt()
        );
    }

    private String sha256(String value) {
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(digest.digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 算法不可用", exception);
        }
    }
}
