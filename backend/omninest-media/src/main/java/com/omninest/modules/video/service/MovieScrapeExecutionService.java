package com.omninest.modules.video.service;

import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.video.domain.MediaType;
import com.omninest.modules.media.domain.MetadataStatus;
import com.omninest.modules.media.domain.ResourceType;
import com.omninest.modules.video.domain.SeriesType;
import com.omninest.common.cache.ReadThroughCache;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.video.domain.MediaMovie;
import com.omninest.modules.video.domain.MediaTvEpisode;
import com.omninest.modules.video.domain.MediaTvSeason;
import com.omninest.modules.video.domain.MediaTvSeries;
import com.omninest.modules.video.domain.MediaVideoItem;
import com.omninest.modules.video.dto.MovieDtos.CastMemberDto;
import com.omninest.modules.video.dto.MovieDtos.CrewMemberDto;
import com.omninest.modules.video.dto.MovieDtos.ScrapeCandidateDto;
import com.omninest.modules.video.event.MediaScrapeRequestedEvent;
import com.omninest.modules.video.event.VideoProbeEvent;
import com.omninest.modules.video.repository.MediaMovieRepository;
import com.omninest.modules.video.repository.MediaTvEpisodeRepository;
import com.omninest.modules.video.repository.MediaTvSeasonRepository;
import com.omninest.modules.video.repository.MediaTvSeriesRepository;
import com.omninest.modules.video.repository.MediaVideoItemRepository;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.service.DerivedAssetRequest;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.notification.port.NotificationPublisher;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import com.omninest.modules.task.service.TaskRecordService;
import java.time.Instant;
import java.time.LocalDate;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import jakarta.annotation.PostConstruct;
import java.util.Optional;
import java.util.UUID;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 影视元数据刮削任务执行服务。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class MovieScrapeExecutionService {
    private final MediaRuntimeConfigService configService;
    private final MediaVideoItemRepository videoItemRepository;
    private final TaskRecordService taskRecordService;
    private final List<MetadataProvider> metadataProviders;
    private final ContentAssetService contentAssetService;
    private final ApplicationEventPublisher applicationEventPublisher;
    private final MediaTvSeriesRepository tvSeriesRepository;
    private final MediaTvSeasonRepository tvSeasonRepository;
    private final MediaMovieRepository movieRepository;
    private final MediaTvEpisodeRepository episodeRepository;
    private final NotificationPublisher notificationService;
    private final DerivedAssetStorageService derivedAssetStorageService;
    private final MediaSyncEventService syncEventService;
    private final FileLifecycleGuard fileLifecycleGuard;
    private final ReadThroughCache readThroughCache;
    private final PlatformTransactionManager transactionManager;
    private final TaskHeartbeatRunner taskHeartbeatRunner;
    private TransactionTemplate transactionTemplate;
    private TransactionTemplate requiresNewTransactionTemplate;

    @PostConstruct
    void initTransactionTemplate() {
        this.transactionTemplate = new TransactionTemplate(transactionManager);
        this.requiresNewTransactionTemplate = new TransactionTemplate(transactionManager);
        this.requiresNewTransactionTemplate.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    private TransactionTemplate requiresNewTemplate() {
        if (this.requiresNewTransactionTemplate == null) {
            TransactionTemplate template = new TransactionTemplate(transactionManager);
            template.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
            this.requiresNewTransactionTemplate = template;
        }
        return this.requiresNewTransactionTemplate;
    }

    /**
     * 执行刮削任务：外部 HTTP 在事务外发起，写库与同步事件集中在一个短事务内。
     */
    public void execute(MediaScrapeRequestedEvent event) {
        if (!taskRecordService.claimForExecution(event.taskId(), "SCRAPING")) {
            return;
        }
        // 刮削可能超过恢复调度器的 stale 阈值，重投会与仍在执行的本线程并发改同一行。
        try (TaskHeartbeatRunner.Heartbeat ignored = taskHeartbeatRunner.start(event.taskId())) {
            executeClaimed(event);
        }
    }

    private void executeClaimed(MediaScrapeRequestedEvent event) {
        fileLifecycleGuard.requireReadable(event.ownerUserId(), event.fileNodeId());

        // 一行一文件：按 fileNodeId 定位，按「请求者+文件」查会漏行并撞唯一键。
        Optional<MediaVideoItem> itemOpt = videoItemRepository.findByFileNodeId(event.fileNodeId());
        if (itemOpt.isEmpty()) {
            log.warn("媒体条目不存在: taskId={}, fileNodeId={}", event.taskId(), event.fileNodeId());
            taskRecordService.markFailed(event.taskId(), "媒体条目不存在");
            // 发送刮削失败通知
            notificationService.notifyOrLog(event.ownerUserId(), "TASK_FAILED",
                    "视频刮削失败", "媒体条目不存在",
                    Map.of("taskId", event.taskId().toString()));
            return;
        }
        MediaVideoItem item = itemOpt.get();
        if (!configService.metadataProvidersEnabled()) {
            log.info("元数据提供器未启用，跳过刮削: taskId={}", event.taskId());
            taskRecordService.markCompleted(event.taskId(), resultMap("元数据提供器未启用", null));
            return;
        }

        FileNameGuess guess = new FileNameGuess(event.title(), event.year(), event.seasonNumber(), event.episodeNumber());
        String preferredProvider = hasText(event.provider()) ? event.provider().trim() : null;
        String preferredExternalId = hasText(event.externalId()) ? event.externalId().trim() : null;
        boolean preferTv = MediaType.EPISODE.getValue().equalsIgnoreCase(item.getMediaType())
                || guess.seasonNumber() != null
                || guess.episodeNumber() != null;
        // 用户指定外部 ID 时优先直拉完整详情（避免自定义关键词重搜漏掉或非首条候选缺少详情字段），
        // 提供器不支持直拉时再回退到关键词搜索按 externalId 过滤。
        Optional<ScrapeCandidateDto> candidateOpt;
        try {
            List<MetadataProvider> eligibleProviders = metadataProviders.stream()
                    .filter(provider -> preferredProvider == null
                            || preferredProvider.equalsIgnoreCase(provider.providerName()))
                    .toList();
            candidateOpt = Optional.empty();
            if (preferredExternalId != null) {
                for (MetadataProvider provider : eligibleProviders) {
                    Optional<ScrapeCandidateDto> direct = provider.fetchByExternalId(preferredExternalId, preferTv);
                    if (direct.isPresent()) {
                        candidateOpt = direct;
                        break;
                    }
                }
            }
            if (candidateOpt.isEmpty()) {
                candidateOpt = eligibleProviders.stream()
                        .flatMap(provider -> {
                            log.info("调用元数据提供器: provider={}", provider.providerName());
                            List<ScrapeCandidateDto> results = provider.search(guess);
                            log.info("元数据提供器返回: provider={}, candidates={}", provider.providerName(), results.size());
                            return results.stream();
                        })
                        .filter(candidate -> preferredExternalId == null
                                || preferredExternalId.equals(candidate.externalId()))
                        .findFirst();
            }
        } catch (MetadataProviderUnavailableException ex) {
            // 不能落到 finishUnmatched：否则任务会被标成「没有匹配到元数据」。
            log.warn("元数据提供器不可达，刮削任务终止: taskId={}, provider={}",
                    event.taskId(), ex.providerName());
            transactionTemplate.executeWithoutResult(status -> finishUnavailable(event, item, ex.providerName()));
            return;
        }
        if (candidateOpt.isEmpty()) {
            transactionTemplate.executeWithoutResult(status -> finishUnmatched(event, item, guess));
            return;
        }
        ScrapeCandidateDto candidate = candidateOpt.get();
        // 两段短事务与中间 HTTP 资产下载由 finishMatched 内部显式切分，外层不再套长事务占用连接池。
        finishMatched(event, item, candidate);
    }

    private void finishUnmatched(MediaScrapeRequestedEvent event, MediaVideoItem item, FileNameGuess guess) {
        log.warn("未匹配到元数据: taskId={}, title={}, year={}", event.taskId(), guess.title(), guess.year());
        MediaVideoItem txItem = reloadVideoItem(item);
        txItem.setMetadataStatus(MetadataStatus.FAILED.getValue());
        MediaVideoItem saved = saveVideoItem(txItem);
        recordVideoUpdated(saved.getOwnerUserId(), saved, SyncAction.FAILED);
        taskRecordService.markFailed(event.taskId(), "没有匹配到元数据");
        // 发送刮削失败通知
        notificationService.notifyOrLog(event.ownerUserId(), "TASK_FAILED",
                "视频刮削失败", "未找到《" + guess.title() + "》的元数据",
                Map.of("taskId", event.taskId().toString(), "title", guess.title()));
    }

    /** 提供器不可达时的收尾：失败原因指向网络，不写成「未匹配到元数据」。 */
    private void finishUnavailable(MediaScrapeRequestedEvent event, MediaVideoItem item, String providerName) {
        String reason = "无法连接 " + providerName + "，请检查服务器网络与代理设置";
        MediaVideoItem txItem = reloadVideoItem(item);
        txItem.setMetadataStatus(MetadataStatus.FAILED.getValue());
        MediaVideoItem saved = saveVideoItem(txItem);
        recordVideoUpdated(saved.getOwnerUserId(), saved, SyncAction.FAILED);
        taskRecordService.markFailed(event.taskId(), reason);
        notificationService.notifyOrLog(event.ownerUserId(), "TASK_FAILED",
                "视频刮削失败", reason,
                Map.of("taskId", event.taskId().toString()));
    }

    private void finishMatched(MediaScrapeRequestedEvent event, MediaVideoItem item, ScrapeCandidateDto candidate) {
        fileLifecycleGuard.requireReadable(event.ownerUserId(), event.fileNodeId());

        log.info("匹配到元数据: taskId={}, provider={}, externalId={}, title={}, originalTitle={}, releaseDate={}, runtime={}",
                event.taskId(), candidate.provider(), candidate.externalId(), candidate.title(),
                candidate.originalTitle(), candidate.releaseDate(), candidate.runtimeMinutes());

        boolean isEpisode = MediaType.EPISODE.getValue().equals(item.getMediaType());
        boolean force = event.force();
        ScrapeAssetPlan plan = transactionTemplate.execute(status -> {
            MediaVideoItem txItem = reloadVideoItem(item);
            return isEpisode
                    ? prepareEpisodeTargets(txItem, candidate, force)
                    : prepareMovieTargets(txItem, candidate);
        });

        // 海报下载是长网络 IO，必须落在两次短事务之间，避免占死 Worker 的小连接池。
        ScrapeAssetRefs refs = fetchAssetRefs(plan, candidate);

        MediaVideoItem completedItem = transactionTemplate.execute(status -> {
            applyAssetRefs(plan, refs);
            // 文件级信息仍写入 video_item；按主键重读最新行避免跨短事务或并发写入携带旧 @Version。
            fileLifecycleGuard.requireReadable(event.ownerUserId(), event.fileNodeId());
            MediaVideoItem txItem = reloadVideoItem(item);
            applyItemTargets(txItem, plan);
            MediaVideoItem saved = saveVideoItem(txItem);
            applicationEventPublisher.publishEvent(new VideoProbeEvent(saved.getId()));
            taskRecordService.markCompleted(event.taskId(), resultMap("元数据刮削完成", candidate));
            recordVideoUpdated(saved.getOwnerUserId(), saved, SyncAction.UPDATED);
            return saved;
        });
        MediaVideoItem finalItem = completedItem != null ? completedItem : item;

        // 事务提交后再异步下载 TMDB 剧照，避免占用刮削事务或阻塞刮削任务收尾。
        if (!isEpisode && candidate.screenshotUrls() != null && !candidate.screenshotUrls().isEmpty()) {
            contentAssetService.syncVideoScreenshots(
                    finalItem,
                    candidate.screenshotUrls(),
                    candidate.provider(),
                    candidate.externalId()
            );
        }

        log.info("刮削完成: taskId={}, itemId={}, mediaType={}, provider={}",
                event.taskId(), finalItem.getId(), finalItem.getMediaType(), candidate.provider());
        // 发送刮削完成通知
        notificationService.notifyOrLog(event.ownerUserId(), "TASK_COMPLETED",
                "视频刮削完成", "《" + candidate.title() + "》元数据已更新",
                Map.of("taskId", event.taskId().toString(), "itemId", finalItem.getId().toString()));
    }

    private MediaVideoItem reloadVideoItem(MediaVideoItem fallback) {
        if (fallback.getId() == null) {
            return fallback;
        }
        return videoItemRepository.findById(fallback.getId()).orElse(fallback);
    }

    private MediaVideoItem saveVideoItem(MediaVideoItem item) {
        MediaVideoItem saved = videoItemRepository.save(item);
        return saved != null ? saved : item;
    }

    private void applyItemTargets(MediaVideoItem item, ScrapeAssetPlan plan) {
        if (plan == null) {
            return;
        }
        if (plan.movieId() != null) {
            item.setMovieId(plan.movieId());
        }
        if (plan.seriesId() != null) {
            item.setSeriesId(plan.seriesId());
        }
        if (plan.seasonId() != null) {
            item.setSeasonId(plan.seasonId());
        }
        if (plan.episodeId() != null) {
            item.setEpisodeId(plan.episodeId());
        }
        if (plan.metadataStatus() != null) {
            item.setMetadataStatus(plan.metadataStatus());
        }
        if ((item.getVersionLabel() == null || item.getVersionLabel().isBlank()) && plan.versionLabel() != null) {
            item.setVersionLabel(plan.versionLabel());
        }
    }

    /**
     * 下载并入库主海报/背景图；返回全空表示本次不需要同步或同步未产出可用对象。
     */
    private ScrapeAssetRefs fetchAssetRefs(ScrapeAssetPlan plan, ScrapeCandidateDto candidate) {
        if (plan == null) {
            return ScrapeAssetRefs.empty();
        }
        // 演职员头像与海报/背景图同样是一次 HTTP + 对象存储写入，必须留在事务外。
        Map<String, UUID> profileFileIds = fetchProfileImages(plan, candidate);
        if (!plan.requireAssets()) {
            return new ScrapeAssetRefs(null, null, profileFileIds);
        }
        if (plan.series()) {
            ContentAssetService.SeriesAssetResult assets =
                    contentAssetService.syncPrimarySeriesAssets(plan.ownerUserId(), plan.resourceId(), candidate);
            return new ScrapeAssetRefs(assets.posterFileId(), assets.backdropFileId(), profileFileIds);
        }
        ContentAssetService.MovieAssetResult assets =
                contentAssetService.syncPrimaryMovieAssets(plan.resourceId(), plan.ownerUserId(), candidate);
        return new ScrapeAssetRefs(assets.posterFileId(), assets.backdropFileId(), profileFileIds);
    }

    /**
     * 下载演职员头像：同一张 profilePath 在一次刮削内只下载一次。
     */
    private Map<String, UUID> fetchProfileImages(ScrapeAssetPlan plan, ScrapeCandidateDto candidate) {
        Map<String, String> pathsByName = new LinkedHashMap<>();
        if (candidate.castMembers() != null) {
            for (CastMemberDto member : candidate.castMembers()) {
                if (member.profilePath() != null && !member.profilePath().isBlank()) {
                    pathsByName.putIfAbsent(member.profilePath(), member.name());
                }
            }
        }
        if (candidate.crewMembers() != null) {
            for (CrewMemberDto member : candidate.crewMembers()) {
                if (member.profilePath() != null && !member.profilePath().isBlank()) {
                    pathsByName.putIfAbsent(member.profilePath(), member.name());
                }
            }
        }
        if (pathsByName.isEmpty()) {
            return Map.of();
        }
        String resourceType = plan.series() ? ResourceType.TV_SERIES.getValue() : ResourceType.MOVIE.getValue();
        Map<String, UUID> fileIdsByPath = new LinkedHashMap<>();
        for (Map.Entry<String, String> entry : pathsByName.entrySet()) {
            UUID fileId = storeProfileImage(
                    plan.ownerUserId(), plan.resourceId(), resourceType, entry.getKey(), entry.getValue());
            if (fileId != null) {
                fileIdsByPath.put(entry.getKey(), fileId);
            }
        }
        return fileIdsByPath;
    }


    /**
     * 把已入库的资产引用回填到电影或系列行上。
     */
    private void applyAssetRefs(ScrapeAssetPlan plan, ScrapeAssetRefs refs) {
        if (plan.series()) {
            MediaTvSeries series = tvSeriesRepository
                    .findByIdAndOwnerUserId(plan.resourceId(), plan.ownerUserId())
                    .orElse(null);
            if (series == null) {
                return;
            }
            boolean changed = false;
            if (refs.posterFileId() != null) {
                series.setPosterFileId(refs.posterFileId());
                changed = true;
            }
            if (refs.backdropFileId() != null) {
                series.setBackdropFileId(refs.backdropFileId());
                changed = true;
            }
            changed |= applyProfileFileIds(series.getCastMembers(), refs.profileFileIds());
            changed |= applyProfileFileIds(series.getCrewMembers(), refs.profileFileIds());
            if (changed) {
                tvSeriesRepository.save(series);
            }
            return;
        }
        MediaMovie movie = movieRepository
                .findByIdAndOwnerUserId(plan.resourceId(), plan.ownerUserId())
                .orElse(null);
        if (movie == null) {
            return;
        }
        boolean changed = false;
        if (refs.posterFileId() != null) {
            movie.setPosterFileId(refs.posterFileId());
            changed = true;
        }
        if (refs.backdropFileId() != null) {
            movie.setBackdropFileId(refs.backdropFileId());
            changed = true;
        }
        changed |= applyProfileFileIds(movie.getCastMembers(), refs.profileFileIds());
        changed |= applyProfileFileIds(movie.getCrewMembers(), refs.profileFileIds());
        if (changed) {
            movieRepository.save(movie);
        }
    }

    private boolean applyProfileFileIds(List<Map<String, Object>> members, Map<String, UUID> profileFileIds) {
        if (members == null || members.isEmpty() || profileFileIds.isEmpty()) {
            return false;
        }
        boolean changed = false;
        for (Map<String, Object> member : members) {
            Object path = member.get("profilePath");
            if (path == null) {
                continue;
            }
            UUID fileId = profileFileIds.get(path.toString());
            if (fileId != null && !fileId.toString().equals(member.get("profileFileId"))) {
                member.put("profileFileId", fileId.toString());
                changed = true;
            }
        }
        return changed;
    }

    /**
     * 层级落库后的资产同步计划：{@code resourceId} 是电影 ID 或系列 ID。
     */
    private record ScrapeAssetPlan(
            UUID ownerUserId,
            UUID resourceId,
            boolean series,
            boolean requireAssets,
            UUID movieId,
            UUID seriesId,
            UUID seasonId,
            UUID episodeId,
            String metadataStatus,
            String versionLabel
    ) {
    }

    /**
     * 外部图片本地化后的资产引用。
     */
    private record ScrapeAssetRefs(
            UUID posterFileId,
            UUID backdropFileId,
            Map<String, UUID> profileFileIds
    ) {

        static ScrapeAssetRefs empty() {
            return new ScrapeAssetRefs(null, null, Map.of());
        }
    }

    private void recordVideoUpdated(UUID ownerUserId, MediaVideoItem item, SyncAction action) {
        // 元数据状态流转影响 scrapeFailedCount 统计，延迟至事务提交后失效 dashboard 缓存。
        VideoDashboardCacheInvalidator.invalidateAfterCommit(readThroughCache, ownerUserId);
        syncEventService.record(
                ownerUserId,
                SyncScope.VIDEO,
                "VIDEO_ITEM",
                item.getId().toString(),
                action,
                item.getVersion(),
                Map.of("metadataStatus", item.getMetadataStatus())
        );
        if (MediaType.EPISODE.getValue().equals(item.getMediaType()) && item.getSeriesId() != null) {
            // 剧集按单集触发刮削时须同步广播系列失效事件，避免详情页仍展示旧海报与待识别状态。
            syncEventService.record(
                    ownerUserId,
                    SyncScope.VIDEO,
                    "VIDEO_SERIES",
                    item.getSeriesId().toString(),
                    action,
                    null,
                    Map.of("metadataStatus", item.getMetadataStatus())
            );
        }
    }

    private ScrapeAssetPlan prepareMovieTargets(MediaVideoItem item, ScrapeCandidateDto candidate) {
        // 若同账号已存在对应 TMDB 规范电影记录，直接合并复用，避免改写扫描占位行的 tmdbId 时撞 uk_movie_owner_tmdb 唯一约束。
        Integer candidateTmdbId = parsePositiveInt(candidate.externalId());
        MediaMovie canonicalByTmdb = candidateTmdbId == null
                ? null
                : movieRepository.findFirstByTmdbIdAndOwnerUserIdOrderByCreatedAtAsc(
                        candidateTmdbId, item.getOwnerUserId()).orElse(null);
        MediaMovie movie;
        if (canonicalByTmdb != null) {
            movie = canonicalByTmdb;
        } else if (item.getMovieId() != null) {
            movie = movieRepository.findByIdAndOwnerUserId(item.getMovieId(), item.getOwnerUserId())
                    .orElseGet(() -> findOrCreateMovie(item.getOwnerUserId(), candidate));
        } else {
            movie = findOrCreateMovie(item.getOwnerUserId(), candidate);
        }
        applyMovieCandidate(movie, candidate);
        movieRepository.save(movie);

        // 关联 video_item → movie
        String versionLabel = (item.getVersionLabel() == null || item.getVersionLabel().isBlank())
                ? buildVersionLabel(item)
                : item.getVersionLabel();
        item.setMovieId(movie.getId());
        item.setMetadataStatus(MetadataStatus.MATCHED.getValue());
        item.setVersionLabel(versionLabel);
        return new ScrapeAssetPlan(
                item.getOwnerUserId(),
                movie.getId(),
                false,
                true,
                movie.getId(),
                null,
                null,
                null,
                MetadataStatus.MATCHED.getValue(),
                versionLabel
        );
    }

    private ScrapeAssetPlan prepareEpisodeTargets(MediaVideoItem item, ScrapeCandidateDto candidate, boolean force) {
        UUID previousSeriesId = item.getSeriesId();
        // 扫描阶段已经建立 Series/Season/Episode 层级，刮削只更新 Series，不按 Episode 再次搜索。
        MediaTvSeries series = resolveSeries(item, candidate);
        // 强制重刮或还没有海报的系列需要拉取外部图片；判断必须在落库前取，资产同步在事务外进行。
        boolean seriesNeedsAssets = force || series.getPosterFileId() == null;
        applySeriesCandidate(series, candidate, force);
        tvSeriesRepository.save(series);

        // 若从扫描占位系列合并到已有 TMDB 规范系列，同步迁走旧系列下的同剧兄弟分集，避免整部剧分裂成两套。
        if (previousSeriesId != null && !previousSeriesId.equals(series.getId())) {
            migrateMergedSeriesSiblings(item, previousSeriesId, series.getId());
        }

        // 查找或创建 MediaTvSeason
        Integer seasonNumber = item.getSeasonNumber();
        UUID seasonId = null;
        if (seasonNumber != null) {
            MediaTvSeason season = findOrCreateSeason(item.getOwnerUserId(), series.getId(), seasonNumber);
            seasonId = season.getId();
            item.setSeriesId(series.getId());
            item.setSeasonId(seasonId);
        } else {
            item.setSeriesId(series.getId());
        }

        // 查找或创建 MediaTvEpisode（带乐观重试）
        UUID episodeId = item.getEpisodeId();
        if (seasonNumber != null && item.getEpisodeNumber() != null) {
            MediaTvEpisode episode = findOrCreateEpisode(
                    item.getOwnerUserId(), series.getId(), seasonId, seasonNumber, item.getEpisodeNumber());
            episodeId = episode.getId();
            item.setEpisodeId(episodeId);

            // 更新季的集数
            updateSeasonEpisodeCount(seasonId, item.getOwnerUserId(), series.getId(), seasonNumber);
        }

        // 回溯关联孤立剧集
        linkOrphanedEpisodes(item.getOwnerUserId(), series.getId());

        // 一个 Series 的外部元数据由所有分集复用；Episode 只维持文件与层级关联。
        // 本次条目自身排除在外：它的行由完成事务落库，同批保存会让那份实体版本失效。
        List<MediaVideoItem> otherSeriesItems = videoItemRepository
                .findByOwnerUserIdAndSeriesIdOrderBySeasonNumberAscEpisodeNumberAsc(
                        item.getOwnerUserId(), series.getId())
                .stream()
                .filter(seriesItem -> !seriesItem.getId().equals(item.getId()))
                .toList();
        for (MediaVideoItem seriesItem : otherSeriesItems) {
            seriesItem.setMetadataStatus(MetadataStatus.MATCHED.getValue());
            if (seriesItem.getVersionLabel() == null || seriesItem.getVersionLabel().isBlank()) {
                seriesItem.setVersionLabel(buildVersionLabel(seriesItem));
            }
        }
        if (!otherSeriesItems.isEmpty()) {
            videoItemRepository.saveAll(otherSeriesItems);
        }
        String versionLabel = (item.getVersionLabel() == null || item.getVersionLabel().isBlank())
                ? buildVersionLabel(item)
                : item.getVersionLabel();
        item.setMetadataStatus(MetadataStatus.MATCHED.getValue());
        item.setVersionLabel(versionLabel);
        return new ScrapeAssetPlan(
                item.getOwnerUserId(),
                series.getId(),
                true,
                seriesNeedsAssets,
                null,
                series.getId(),
                seasonId,
                episodeId,
                MetadataStatus.MATCHED.getValue(),
                versionLabel
        );
    }

    private MediaMovie findOrCreateMovie(UUID ownerUserId, ScrapeCandidateDto candidate) {
        Integer tmdbId;
        try {
            tmdbId = Integer.parseInt(candidate.externalId());
        } catch (NumberFormatException e) {
            // 无法解析为 TMDB ID，创建无 tmdbId 的记录
            MediaMovie movie = new MediaMovie();
            movie.setOwnerUserId(ownerUserId);
            movie.setTitle(candidate.title() != null ? candidate.title() : "未知影片");
            return movie;
        }

        Optional<MediaMovie> existing = movieRepository
                .findFirstByTmdbIdAndOwnerUserIdOrderByCreatedAtAsc(tmdbId, ownerUserId);
        if (existing.isPresent()) {
            return existing.get();
        }
        try {
            // 并发插入唯一键冲突在 PostgreSQL 中会中止当前事务；在 REQUIRES_NEW 子事务内执行插入隔离异常。
            return requiresNewTemplate().execute(status -> {
                MediaMovie movie = new MediaMovie();
                movie.setOwnerUserId(ownerUserId);
                movie.setTmdbId(tmdbId);
                movie.setTitle(candidate.title() != null ? candidate.title() : "未知影片");
                return movieRepository.save(movie);
            });
        } catch (DataIntegrityViolationException e) {
            log.info("并发创建电影冲突，重新查找: tmdbId={}, ownerUserId={}", tmdbId, ownerUserId);
            return movieRepository.findFirstByTmdbIdAndOwnerUserIdOrderByCreatedAtAsc(tmdbId, ownerUserId)
                    .orElseThrow(() -> new IllegalStateException("唯一约束冲突后仍无法找到电影记录: tmdbId=" + tmdbId));
        }
    }

    /**
     * 优先沿用扫描阶段建立的系列；若目标 TMDB ID 已被同账号另一条规范系列占用，
     * 改为复用规范系列以避免写入 tmdbId 触发 uk_series_owner_tmdb 唯一约束崩溃。
     *
     * <p>不原地改写规范系列的 {@code librarySourceId}，防止与尚未合并清理的扫描占位系列
     * 冲突触发 {@code uk_media_tv_series_local_identity}。</p>
     */
    private MediaTvSeries resolveSeries(MediaVideoItem item, ScrapeCandidateDto candidate) {
        Integer candidateTmdbId = parsePositiveInt(candidate.externalId());
        if (candidateTmdbId != null) {
            MediaTvSeries canonical = tvSeriesRepository
                    .findFirstByTmdbIdAndOwnerUserIdOrderByCreatedAtAsc(candidateTmdbId, item.getOwnerUserId())
                    .orElse(null);
            if (canonical != null) {
                return canonical;
            }
        }
        if (item.getSeriesId() != null) {
            MediaTvSeries existing = tvSeriesRepository
                    .findByIdAndOwnerUserId(item.getSeriesId(), item.getOwnerUserId())
                    .orElse(null);
            if (existing != null) {
                return existing;
            }
        }
        return findOrCreateSeries(item.getOwnerUserId(), candidate, item.getLibrarySourceId());
    }

    private void migrateMergedSeriesSiblings(MediaVideoItem currentItem, UUID oldSeriesId, UUID canonicalSeriesId) {
        List<MediaVideoItem> siblings = videoItemRepository
                .findByOwnerUserIdAndSeriesIdOrderBySeasonNumberAscEpisodeNumberAsc(
                        currentItem.getOwnerUserId(), oldSeriesId)
                .stream()
                .filter(sibling -> !sibling.getId().equals(currentItem.getId()))
                .toList();
        if (siblings.isEmpty()) {
            return;
        }
        for (MediaVideoItem sibling : siblings) {
            sibling.setSeriesId(canonicalSeriesId);
            Integer sNum = sibling.getSeasonNumber();
            if (sNum != null) {
                MediaTvSeason targetSeason = findOrCreateSeason(
                        currentItem.getOwnerUserId(), canonicalSeriesId, sNum);
                sibling.setSeasonId(targetSeason.getId());
                if (sibling.getEpisodeNumber() != null) {
                    MediaTvEpisode targetEp = findOrCreateEpisode(
                            currentItem.getOwnerUserId(),
                            canonicalSeriesId,
                            targetSeason.getId(),
                            sNum,
                            sibling.getEpisodeNumber()
                    );
                    sibling.setEpisodeId(targetEp.getId());
                }
            }
        }
        videoItemRepository.saveAll(siblings);
    }

    private Integer parsePositiveInt(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            int value = Integer.parseInt(raw.trim());
            return value > 0 ? value : null;
        } catch (NumberFormatException ignored) {
            return null;
        }
    }

    private MediaTvSeries findOrCreateSeries(
            UUID ownerUserId,
            ScrapeCandidateDto candidate,
            UUID librarySourceId
    ) {
        Integer tmdbId;
        try {
            tmdbId = Integer.parseInt(candidate.externalId());
        } catch (NumberFormatException e) {
            // 无法解析为 TMDB ID，创建无 tmdbId 的记录
            MediaTvSeries series = new MediaTvSeries();
            series.setOwnerUserId(ownerUserId);
            series.setLibrarySourceId(librarySourceId);
            series.setTitle(candidate.title() != null ? candidate.title() : "未知剧集");
            return series;
        }

        Optional<MediaTvSeries> existingSeries = tvSeriesRepository
                .findFirstByTmdbIdAndOwnerUserIdOrderByCreatedAtAsc(tmdbId, ownerUserId);
        if (existingSeries.isPresent()) {
            MediaTvSeries existing = existingSeries.get();
            if (existing.getLibrarySourceId() == null && librarySourceId != null) {
                existing.setLibrarySourceId(librarySourceId);
            }
            return existing;
        }
        try {
            // 使用 REQUIRES_NEW 隔离唯一键冲突，避免污染外层 PostgreSQL 事务。
            return requiresNewTemplate().execute(status -> {
                MediaTvSeries newSeries = new MediaTvSeries();
                newSeries.setOwnerUserId(ownerUserId);
                newSeries.setLibrarySourceId(librarySourceId);
                newSeries.setTmdbId(tmdbId);
                newSeries.setTitle(candidate.title());
                newSeries.setOriginalTitle(candidate.originalTitle());
                newSeries.setFirstAirDate(candidate.releaseDate());
                newSeries.setOverview(candidate.overview());
                newSeries.setRating(candidate.voteAverage());
                newSeries.setVoteCount(candidate.voteCount() != null ? candidate.voteCount() : 0);
                newSeries.setPopularity(candidate.popularity());
                newSeries.setOriginalLanguage(candidate.originalLanguage());
                newSeries.setContentRating(candidate.contentRating());
                newSeries.setMetadataStatus(MetadataStatus.MATCHED.getValue());
                if (candidate.genres() != null) {
                    List<Map<String, Object>> genreMaps = new ArrayList<>();
                    for (String name : candidate.genres()) {
                        Map<String, Object> g = new LinkedHashMap<>();
                        g.put("name", name);
                        genreMaps.add(g);
                    }
                    newSeries.setGenres(genreMaps);
                }
                Map<String, Object> seriesExternalIds = new LinkedHashMap<>();
                seriesExternalIds.put("provider", candidate.provider());
                seriesExternalIds.put("externalId", candidate.externalId());
                newSeries.setExternalIds(seriesExternalIds);
                newSeries.setSeriesType(detectSeriesType(candidate.genres(), candidate.originalLanguage()));
                return tvSeriesRepository.save(newSeries);
            });
        } catch (DataIntegrityViolationException e) {
            log.info("并发创建系列冲突，重新查找: tmdbId={}, ownerUserId={}", tmdbId, ownerUserId);
            return tvSeriesRepository.findFirstByTmdbIdAndOwnerUserIdOrderByCreatedAtAsc(tmdbId, ownerUserId)
                    .orElseThrow(() -> new IllegalStateException("唯一约束冲突后仍无法找到系列记录: tmdbId=" + tmdbId));
        }
    }

    private String detectSeriesType(List<String> genres, String originalLanguage) {
        boolean isAnimation = genres != null && genres.stream().anyMatch(g ->
                g != null && ("Animation".equalsIgnoreCase(g.trim())
                        || "动画".equals(g.trim())
                        || "動畫".equals(g.trim())
                        || "アニメーション".equals(g.trim())));
        if (isAnimation && "ja".equalsIgnoreCase(originalLanguage)) {
            return SeriesType.ANIME.getValue();
        }
        return SeriesType.TV.getValue();
    }

    private MediaTvSeason findOrCreateSeason(UUID ownerUserId, UUID seriesId, Integer seasonNumber) {
        Optional<MediaTvSeason> existing = tvSeasonRepository
                .findByOwnerUserIdAndSeriesIdAndSeasonNumber(ownerUserId, seriesId, seasonNumber);
        if (existing.isPresent()) {
            return existing.get();
        }
        try {
            // 使用 REQUIRES_NEW 隔离唯一键冲突，避免污染外层 PostgreSQL 事务。
            return requiresNewTemplate().execute(status -> {
                MediaTvSeason newSeason = new MediaTvSeason();
                newSeason.setOwnerUserId(ownerUserId);
                newSeason.setSeriesId(seriesId);
                newSeason.setSeasonNumber(seasonNumber);
                newSeason.setTitle(seasonNumber == 0 ? "特别篇" : "第 " + seasonNumber + " 季");
                newSeason.setEpisodeCount(0);
                return tvSeasonRepository.save(newSeason);
            });
        } catch (DataIntegrityViolationException e) {
            return tvSeasonRepository
                    .findByOwnerUserIdAndSeriesIdAndSeasonNumber(ownerUserId, seriesId, seasonNumber)
                    .orElseThrow(() -> new IllegalStateException(
                            "唯一约束冲突后仍无法找到季记录: seriesId=" + seriesId + ", seasonNumber=" + seasonNumber));
        }
    }

    private MediaTvEpisode findOrCreateEpisode(UUID ownerUserId, UUID seriesId, UUID seasonId,
            Integer seasonNumber, Integer episodeNumber) {
        Optional<MediaTvEpisode> existing = episodeRepository
                .findByOwnerUserIdAndSeriesIdAndSeasonNumberAndEpisodeNumber(
                        ownerUserId, seriesId, seasonNumber, episodeNumber);
        if (existing.isPresent()) {
            return existing.get();
        }
        try {
            // 使用 REQUIRES_NEW 隔离唯一键冲突，避免污染外层 PostgreSQL 事务。
            return requiresNewTemplate().execute(status -> {
                MediaTvEpisode ep = new MediaTvEpisode();
                ep.setOwnerUserId(ownerUserId);
                ep.setSeriesId(seriesId);
                ep.setSeasonId(seasonId);
                ep.setSeasonNumber(seasonNumber);
                ep.setEpisodeNumber(episodeNumber);
                return episodeRepository.save(ep);
            });
        } catch (DataIntegrityViolationException e) {
            log.info("并发创建剧集冲突，重新查找: seriesId={}, S{}E{}", seriesId, seasonNumber, episodeNumber);
            return episodeRepository
                    .findByOwnerUserIdAndSeriesIdAndSeasonNumberAndEpisodeNumber(
                            ownerUserId, seriesId, seasonNumber, episodeNumber)
                    .orElseThrow(() -> new IllegalStateException(
                            "唯一约束冲突后仍无法找到剧集记录: seriesId=" + seriesId + " S" + seasonNumber + "E" + episodeNumber));
        }
    }

    private void applyMovieCandidate(MediaMovie movie, ScrapeCandidateDto candidate) {
        movie.setTitle(candidate.title());
        if (candidate.originalTitle() != null && !candidate.originalTitle().isBlank()) {
            movie.setOriginalTitle(candidate.originalTitle());
        }
        if (candidate.releaseDate() != null) {
            movie.setReleaseDate(candidate.releaseDate());
        } else if (candidate.year() != null) {
            movie.setReleaseDate(LocalDate.of(candidate.year(), 1, 1));
        }
        movie.setOverview(candidate.overview());
        if (candidate.runtimeMinutes() != null) {
            movie.setRuntimeSeconds(candidate.runtimeMinutes() * 60);
        }
        try {
            movie.setTmdbId(Integer.parseInt(candidate.externalId()));
        } catch (NumberFormatException ignored) {
            log.debug("忽略: {}", ignored.getMessage());
        }
        if (candidate.imdbId() != null && !candidate.imdbId().isBlank()) {
            movie.setImdbId(candidate.imdbId());
        }
        movie.setRating(candidate.voteAverage());
        if (candidate.voteCount() != null) {
            movie.setVoteCount(candidate.voteCount());
        }
        if (candidate.popularity() != null) {
            movie.setPopularity(candidate.popularity());
        }
        if (candidate.originalLanguage() != null && !candidate.originalLanguage().isBlank()) {
            movie.setOriginalLanguage(candidate.originalLanguage());
        }
        if (candidate.tagline() != null && !candidate.tagline().isBlank()) {
            movie.setTagline(candidate.tagline());
        }
        if (candidate.contentRating() != null && !candidate.contentRating().isBlank()) {
            movie.setContentRating(candidate.contentRating());
        }
        if (candidate.genres() != null && !candidate.genres().isEmpty()) {
            List<Map<String, Object>> genreMaps = new ArrayList<>();
            for (String name : candidate.genres()) {
                Map<String, Object> g = new LinkedHashMap<>();
                g.put("name", name);
                genreMaps.add(g);
            }
            movie.setGenres(genreMaps);
        }
        if (candidate.castMembers() != null && !candidate.castMembers().isEmpty()) {
            List<Map<String, Object>> castMaps = new ArrayList<>();
            for (var member : candidate.castMembers()) {
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("name", member.name());
                m.put("character", member.character());
                if (member.profilePath() != null) {
                    m.put("profilePath", member.profilePath());
                }
                if (member.order() != null) m.put("order", member.order());
                castMaps.add(m);
            }
            movie.setCastMembers(castMaps);
        }
        if (candidate.crewMembers() != null && !candidate.crewMembers().isEmpty()) {
            List<Map<String, Object>> crewMaps = new ArrayList<>();
            for (var member : candidate.crewMembers()) {
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("name", member.name());
                m.put("job", member.job());
                m.put("department", member.department());
                if (member.profilePath() != null) {
                    m.put("profilePath", member.profilePath());
                }
                crewMaps.add(m);
            }
            movie.setCrewMembers(crewMaps);
        }
        if (candidate.studios() != null && !candidate.studios().isEmpty()) {
            movie.setStudios(candidate.studios());
        }
        if (candidate.countries() != null && !candidate.countries().isEmpty()) {
            movie.setCountries(candidate.countries());
        }
        movie.setLastScrapedAt(Instant.now());
        movie.setMetadataStatus(MetadataStatus.MATCHED.getValue());
        Map<String, Object> externalIds = movie.getExternalIds() == null
                ? new LinkedHashMap<>()
                : new LinkedHashMap<>(movie.getExternalIds());
        externalIds.put("provider", candidate.provider());
        externalIds.put("externalId", candidate.externalId());
        if (candidate.imdbId() != null && !candidate.imdbId().isBlank()) {
            externalIds.put("imdbId", candidate.imdbId());
        }
        movie.setExternalIds(externalIds);
        Map<String, Object> metadata = movie.getMetadata() == null
                ? new LinkedHashMap<>()
                : new LinkedHashMap<>(movie.getMetadata());
        metadata.put("provider", candidate.provider());
        metadata.put("externalId", candidate.externalId());
        metadata.put("providerPosterUrl", candidate.posterUrl());
        metadata.put("providerBackdropUrl", candidate.backdropUrl());
        metadata.put("voteAverage", candidate.voteAverage());
        metadata.put("voteCount", candidate.voteCount());
        metadata.put("popularity", candidate.popularity());
        metadata.put("originalLanguage", candidate.originalLanguage());
        metadata.put("contentRating", candidate.contentRating());
        metadata.put("tagline", candidate.tagline());
        TmdbMetadataJson.applyEditorialMetadata(
                metadata, candidate.studios(), candidate.countries(), candidate.status(), candidate.originalLanguage());
        metadata.put("scrapedAt", Instant.now().toString());
        movie.setMetadata(metadata);
    }

    private void applySeriesCandidate(MediaTvSeries series, ScrapeCandidateDto candidate, boolean force) {
        if (candidate.title() != null && !candidate.title().isBlank()) {
            series.setTitle(candidate.title());
            series.setSortTitle(candidate.title());
        }
        if (candidate.originalTitle() != null && !candidate.originalTitle().isBlank()) {
            series.setOriginalTitle(candidate.originalTitle());
        }
        if (candidate.releaseDate() != null) {
            series.setFirstAirDate(candidate.releaseDate());
        }
        if (candidate.overview() != null && !candidate.overview().isBlank()) {
            series.setOverview(candidate.overview());
        }
        if (candidate.voteAverage() != null) {
            series.setRating(candidate.voteAverage());
        }
        if (candidate.voteCount() != null) {
            series.setVoteCount(candidate.voteCount());
        }
        series.setPopularity(candidate.popularity());
        series.setOriginalLanguage(candidate.originalLanguage());
        series.setContentRating(candidate.contentRating());
        if (candidate.genres() != null) {
            List<Map<String, Object>> genres = new ArrayList<>();
            for (String name : candidate.genres()) {
                genres.add(Map.of("name", name));
            }
            series.setGenres(genres);
        }
        try {
            series.setTmdbId(Integer.parseInt(candidate.externalId()));
        } catch (NumberFormatException exception) {
            log.debug("系列外部 ID 不是 TMDB 数字 ID: provider={}", candidate.provider());
        }
        if (candidate.studios() != null && !candidate.studios().isEmpty()) {
            series.setStudios(candidate.studios());
        }
        if (candidate.countries() != null && !candidate.countries().isEmpty()) {
            series.setCountries(candidate.countries());
        }
        Map<String, Object> externalIds = new LinkedHashMap<>(series.getExternalIds());
        externalIds.put("provider", candidate.provider());
        externalIds.put("externalId", candidate.externalId());
        series.setExternalIds(externalIds);
        Map<String, Object> metadata = new LinkedHashMap<>(series.getMetadata());
        metadata.put("provider", candidate.provider());
        metadata.put("externalId", candidate.externalId());
        metadata.put("providerPosterUrl", candidate.posterUrl());
        metadata.put("providerBackdropUrl", candidate.backdropUrl());
        TmdbMetadataJson.applyEditorialMetadata(
                metadata, candidate.studios(), candidate.countries(), candidate.status(), candidate.originalLanguage());
        metadata.put("scrapedAt", Instant.now().toString());
        series.setMetadata(metadata);
        // 本地约定目录（Anime/TV）已定型系列类型；刮削仅在无库源归属时推断，
        // 且不得把已有 ANIME 降级为 TV。
        if (series.getLibrarySourceId() == null
                && !SeriesType.ANIME.getValue().equals(series.getSeriesType())) {
            series.setSeriesType(detectSeriesType(candidate.genres(), candidate.originalLanguage()));
        }
        // 剧集刮削按集触发：非强制模式下演职员仅在没有数据时补齐，强制重刮时完整替换。
        if ((force || series.getCastMembers() == null || series.getCastMembers().isEmpty())
                && candidate.castMembers() != null && !candidate.castMembers().isEmpty()) {
            List<Map<String, Object>> castMaps = new ArrayList<>();
            for (var member : candidate.castMembers()) {
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("name", member.name());
                m.put("character", member.character());
                if (member.profilePath() != null) {
                    m.put("profilePath", member.profilePath());
                }
                if (member.order() != null) m.put("order", member.order());
                castMaps.add(m);
            }
            series.setCastMembers(castMaps);
        }
        if ((force || series.getCrewMembers() == null || series.getCrewMembers().isEmpty())
                && candidate.crewMembers() != null && !candidate.crewMembers().isEmpty()) {
            List<Map<String, Object>> crewMaps = new ArrayList<>();
            for (var member : candidate.crewMembers()) {
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("name", member.name());
                m.put("job", member.job());
                m.put("department", member.department());
                if (member.profilePath() != null) {
                    m.put("profilePath", member.profilePath());
                }
                crewMaps.add(m);
            }
            series.setCrewMembers(crewMaps);
        }
        series.setMetadataStatus(MetadataStatus.MATCHED.getValue());
        series.setLastScrapedAt(Instant.now());
    }

    /**
     * 回溯关联：将同系列下尚未关联 episode 逻辑实体的 video_items 补链。
     * 使用 Map 查找替代嵌套遍历，从 O(items * episodes) 降为 O(items + episodes)。
     */
    private void linkOrphanedEpisodes(UUID ownerUserId, UUID seriesId) {
        List<MediaTvEpisode> orphanEpisodes = episodeRepository
                .findByOwnerUserIdAndSeriesIdOrderBySeasonNumberAscEpisodeNumberAsc(ownerUserId, seriesId);
        if (orphanEpisodes.isEmpty()) {
            return;
        }
        // 构建 (seasonNumber, episodeNumber) → episode 索引
        Map<String, MediaTvEpisode> episodeIndex = new LinkedHashMap<>();
        for (MediaTvEpisode ep : orphanEpisodes) {
            if (ep.getSeasonNumber() != null && ep.getEpisodeNumber() != null) {
                episodeIndex.put(ep.getSeasonNumber() + ":" + ep.getEpisodeNumber(), ep);
            }
        }
        List<MediaVideoItem> items = videoItemRepository
                .findByOwnerUserIdAndSeriesIdOrderBySeasonNumberAscEpisodeNumberAsc(ownerUserId, seriesId);
        List<MediaVideoItem> toSave = new ArrayList<>();
        for (MediaVideoItem item : items) {
            if (item.getEpisodeId() != null || item.getSeasonNumber() == null || item.getEpisodeNumber() == null) {
                continue;
            }
            String key = item.getSeasonNumber() + ":" + item.getEpisodeNumber();
            MediaTvEpisode ep = episodeIndex.get(key);
            if (ep != null) {
                item.setEpisodeId(ep.getId());
                toSave.add(item);
                log.info("回溯关联 video_item → episode: itemId={}, episodeId={}", item.getId(), ep.getId());
            }
        }
        if (!toSave.isEmpty()) {
            videoItemRepository.saveAll(toSave);
        }
    }

    private void updateSeasonEpisodeCount(UUID seasonId, UUID ownerUserId, UUID seriesId, Integer seasonNumber) {
        tvSeasonRepository.findById(seasonId)
                .ifPresent(season -> {
                    long count = episodeRepository.countByOwnerUserIdAndSeriesIdAndSeasonNumber(
                            ownerUserId, seriesId, seasonNumber);
                    season.setEpisodeCount((int) count);
                    tvSeasonRepository.save(season);
                });
    }

    private String buildVersionLabel(MediaVideoItem item) {
        if (item.getResolutionHeight() != null) {
            return item.getResolutionHeight() + "p";
        }
        return "默认版本";
    }

    private Map<String, Object> resultMap(String message, ScrapeCandidateDto candidate) {
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("message", message);
        if (candidate != null) {
            result.put("provider", candidate.provider());
            result.put("externalId", candidate.externalId());
            result.put("title", candidate.title());
        }
        return result;
    }

    /**
     * 下载演员头像到 MinIO，失败返回 null（保留 TMDB URL 降级）；文件名取头像 URL 摘要，避免同名演员共用文件。
     */
    private UUID storeProfileImage(
            UUID ownerUserId, UUID resourceId, String resourceType, String profileUrl, String personName) {
        if (profileUrl == null || profileUrl.isBlank()) {
            return null;
        }
        try {
            String safeName = (personName == null || personName.isBlank())
                    ? "profile"
                    : personName.replaceAll("[^\\p{L}\\p{N}\\-_]", "_").trim();
            return derivedAssetStorageService.storeRemote(new DerivedAssetRequest(
                    ownerUserId,
                    profileUrl,
                    resourceType,
                    resourceId,
                    "PROFILE",
                    profileUrlHash(profileUrl) + "_" + safeName + ".jpg",
                    "image/jpeg",
                    SpaceType.PERSONAL
            ));
        } catch (RuntimeException ex) {
            log.debug("演员头像下载失败，保留外部 URL: name={}, message={}", personName, ex.getMessage());
            return null;
        }
    }

    /**
     * 计算头像 URL 的短摘要作为文件名前缀。
     */
    private String profileUrlHash(String profileUrl) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256")
                    .digest(profileUrl.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest).substring(0, 8);
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("SHA-256 algorithm is unavailable", ex);
        }
    }

    /**
     * 旧任务载荷没有 provider/externalId 字段，反序列化后为 null；空串同样视为未指定。
     */
    private static boolean hasText(String value) {
        return value != null && !value.isBlank();
    }
}
