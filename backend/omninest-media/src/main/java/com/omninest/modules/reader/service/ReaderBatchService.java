package com.omninest.modules.reader.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.common.security.CurrentUser;
import com.omninest.common.security.FreshAdminActorVerifier;
import com.omninest.common.security.Permissions;
import com.omninest.modules.reader.domain.ReaderReadingStatus;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderBatchFailedItem;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderBatchRequest;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderBatchResponse;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * 阅读库三端统一批量操作编排服务。
 *
 * <p>不在外层包裹单个长事务，避免单个条目权限不足或状态冲突导致整批回滚；
 * 写库类操作（删除、在线刮削）在此处做强制 {@code media:write} 权限校验，
 * 且批量刮削复用实时管理员复核与频率限制，防止已降权令牌或高频请求绕过管控。
 */
@Slf4j
@Service
public class ReaderBatchService {

    private final ReaderBookshelfService bookshelfService;
    private final ReaderProgressService progressService;
    private final ReaderCollectionService collectionService;
    private final ReaderItemService itemService;
    private final ReaderScrapeService scrapeService;
    private final FreshAdminActorVerifier adminActorGuard;
    private final RateLimitService rateLimitService;

    @Autowired
    public ReaderBatchService(
            ReaderBookshelfService bookshelfService,
            ReaderProgressService progressService,
            ReaderCollectionService collectionService,
            ReaderItemService itemService,
            ReaderScrapeService scrapeService,
            @Autowired(required = false) FreshAdminActorVerifier adminActorGuard,
            @Autowired(required = false) RateLimitService rateLimitService
    ) {
        this.bookshelfService = bookshelfService;
        this.progressService = progressService;
        this.collectionService = collectionService;
        this.itemService = itemService;
        this.scrapeService = scrapeService;
        this.adminActorGuard = adminActorGuard;
        this.rateLimitService = rateLimitService;
    }

    ReaderBatchService(
            ReaderBookshelfService bookshelfService,
            ReaderProgressService progressService,
            ReaderCollectionService collectionService,
            ReaderItemService itemService,
            ReaderScrapeService scrapeService
    ) {
        this(bookshelfService, progressService, collectionService, itemService, scrapeService, null, null);
    }

    /**
     * 执行批量操作，返回成功条目 ID 与逐项失败原因明细。
     */
    public ReaderBatchResponse execute(CurrentUser currentUser, ReaderBatchRequest request) {
        if (request == null || request.itemIds() == null || request.itemIds().isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "批量操作条目列表不能为空");
        }
        String action = request.action().trim().toUpperCase(Locale.ROOT);
        UUID ownerUserId = currentUser.userId();

        if ("DELETE".equals(action) || "QUEUE_SCRAPE".equals(action)) {
            Set<String> perms = currentUser.permissions();
            if (perms == null || !perms.contains(Permissions.MEDIA_WRITE)) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "缺少媒体写入权限，无法执行批量" + action);
            }
        }

        boolean freshLibraryManager = false;
        if ("QUEUE_SCRAPE".equals(action)) {
            if (rateLimitService != null) {
                String key = "user:" + ownerUserId + ":reader-scrape:batch-items";
                if (!rateLimitService.tryAcquire(key, 5, Duration.ofMinutes(5))) {
                    throw new BusinessException(ErrorCode.RATE_LIMITED, "阅读元数据刮削请求过于频繁，请稍后再试");
                }
            }
            freshLibraryManager = resolveFreshLibraryManager(currentUser);
        }

        // 前置校验公共参数，避免循环中重复报错。
        String targetStatus = null;
        if ("SET_STATUS".equals(action)) {
            targetStatus = ReaderReadingStatus.requireValid(request.readingStatus());
        }
        if ("ADD_TO_COLLECTION".equals(action) || "REMOVE_FROM_COLLECTION".equals(action)) {
            if (request.collectionId() == null) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "书单操作必须指定 collectionId");
            }
            collectionService.requireOwnedCollection(ownerUserId, request.collectionId());
        }

        List<UUID> succeededIds = new ArrayList<>();
        List<ReaderBatchFailedItem> failedItems = new ArrayList<>();
        List<UUID> distinctIds = new ArrayList<>(new LinkedHashSet<>(request.itemIds()));
        boolean resetProgress = Boolean.TRUE.equals(request.resetProgress());
        boolean deleteSourceFiles = Boolean.TRUE.equals(request.deleteSourceFiles());

        for (UUID itemId : distinctIds) {
            if (itemId == null) {
                continue;
            }
            try {
                switch (action) {
                    case "ADD_TO_BOOKSHELF" -> bookshelfService.setBookshelf(ownerUserId, itemId, true);
                    case "REMOVE_FROM_BOOKSHELF" -> bookshelfService.setBookshelf(ownerUserId, itemId, false);
                    case "SET_STATUS" -> progressService.setReadingStatus(
                            ownerUserId, itemId, targetStatus, resetProgress);
                    case "ADD_TO_COLLECTION" -> collectionService.addItems(
                            ownerUserId, request.collectionId(), List.of(itemId));
                    case "REMOVE_FROM_COLLECTION" -> collectionService.removeItems(
                            ownerUserId, request.collectionId(), List.of(itemId));
                    case "QUEUE_SCRAPE" -> scrapeService.enqueueSingleScrape(
                            ownerUserId, itemId, freshLibraryManager);
                    case "DELETE" -> itemService.deleteItem(ownerUserId, itemId, deleteSourceFiles);
                    default -> throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的批量操作: " + action);
                }
                succeededIds.add(itemId);
            } catch (BusinessException ex) {
                failedItems.add(new ReaderBatchFailedItem(
                        itemId,
                        ex.getMessage() == null ? "操作失败" : ex.getMessage()
                ));
            } catch (RuntimeException ex) {
                log.warn("批量阅读操作单项失败: action={}, userId={}, itemId={}, err={}",
                        action, ownerUserId, itemId, ex.getMessage());
                failedItems.add(new ReaderBatchFailedItem(itemId, "操作失败"));
            }
        }
        return new ReaderBatchResponse(action, succeededIds, failedItems);
    }

    private boolean resolveFreshLibraryManager(CurrentUser user) {
        if (user == null
                || user.permissions() == null
                || !user.permissions().contains(Permissions.MEDIA_LIBRARY_MANAGE)) {
            return false;
        }
        if (adminActorGuard == null) {
            return true;
        }
        try {
            adminActorGuard.requireFreshAdminActor(user.userId(), Permissions.MEDIA_LIBRARY_MANAGE);
            return true;
        } catch (BusinessException revoked) {
            return false;
        }
    }
}
