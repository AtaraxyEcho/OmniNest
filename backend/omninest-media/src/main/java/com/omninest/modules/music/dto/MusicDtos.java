package com.omninest.modules.music.dto;

import com.omninest.modules.music.dto.OnlineMusicDtos.OnlineTrackDto;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * 定义音乐模块对外使用的请求和响应数据结构。
 *
 * @author OmniNest
 */
public final class MusicDtos {
    private MusicDtos() {
    }

    public record MusicTrackDto(
            UUID id,
            UUID fileNodeId,
            String title,
            String artistName,
            String albumTitle,
            Integer durationSeconds,
            String format,
            Integer bitrate,
            Integer sampleRate,
            Long fileSize,
            String lyricsRaw,
            String lyricsTranslation,
            String genre,
            String coverUrl,
            boolean favorite,
            Instant updatedAt,
            Integer hue,
            String manualCoverUrl,
            boolean hasManualOverride,
            String lyricsWords,
            LocalDate releaseDate,
            Integer trackNumber,
            Integer discNumber
    ) {
        /** 保留 20 参历史签名，兼容既有调用点与测试桩。 */
        public MusicTrackDto(
                UUID id,
                UUID fileNodeId,
                String title,
                String artistName,
                String albumTitle,
                Integer durationSeconds,
                String format,
                Integer bitrate,
                Integer sampleRate,
                Long fileSize,
                String lyricsRaw,
                String lyricsTranslation,
                String genre,
                String coverUrl,
                boolean favorite,
                Instant updatedAt,
                Integer hue,
                String manualCoverUrl,
                boolean hasManualOverride,
                String lyricsWords) {
            this(
                    id,
                    fileNodeId,
                    title,
                    artistName,
                    albumTitle,
                    durationSeconds,
                    format,
                    bitrate,
                    sampleRate,
                    fileSize,
                    lyricsRaw,
                    lyricsTranslation,
                    genre,
                    coverUrl,
                    favorite,
                    updatedAt,
                    hue,
                    manualCoverUrl,
                    hasManualOverride,
                    lyricsWords,
                    null,
                    null,
                    null);
        }

        /** 保留 19 参历史签名，兼容既有调用点与测试桩。 */
        public MusicTrackDto(
                UUID id,
                UUID fileNodeId,
                String title,
                String artistName,
                String albumTitle,
                Integer durationSeconds,
                String format,
                Integer bitrate,
                Integer sampleRate,
                Long fileSize,
                String lyricsRaw,
                String lyricsTranslation,
                String genre,
                String coverUrl,
                boolean favorite,
                Instant updatedAt,
                Integer hue,
                String manualCoverUrl,
                boolean hasManualOverride) {
            this(
                    id,
                    fileNodeId,
                    title,
                    artistName,
                    albumTitle,
                    durationSeconds,
                    format,
                    bitrate,
                    sampleRate,
                    fileSize,
                    lyricsRaw,
                    lyricsTranslation,
                    genre,
                    coverUrl,
                    favorite,
                    updatedAt,
                    hue,
                    manualCoverUrl,
                    hasManualOverride,
                    null,
                    null,
                    null,
                    null);
        }

        /** 保留旧签名：测试桩与历史调用点未传色相时按「未提取」处理。 */
        public MusicTrackDto(
                UUID id,
                UUID fileNodeId,
                String title,
                String artistName,
                String albumTitle,
                Integer durationSeconds,
                String format,
                Integer bitrate,
                Integer sampleRate,
                Long fileSize,
                String lyricsRaw,
                String lyricsTranslation,
                String genre,
                String coverUrl,
                boolean favorite,
                Instant updatedAt) {
            this(
                    id,
                    fileNodeId,
                    title,
                    artistName,
                    albumTitle,
                    durationSeconds,
                    format,
                    bitrate,
                    sampleRate,
                    fileSize,
                    lyricsRaw,
                    lyricsTranslation,
                    genre,
                    coverUrl,
                    favorite,
                    updatedAt,
                    null,
                    null,
                    false,
                    null);
        }

        /** 保留包含色相的历史签名，兼容现存调用点。 */
        public MusicTrackDto(
                UUID id,
                UUID fileNodeId,
                String title,
                String artistName,
                String albumTitle,
                Integer durationSeconds,
                String format,
                Integer bitrate,
                Integer sampleRate,
                Long fileSize,
                String lyricsRaw,
                String lyricsTranslation,
                String genre,
                String coverUrl,
                boolean favorite,
                Instant updatedAt,
                Integer hue) {
            this(
                    id,
                    fileNodeId,
                    title,
                    artistName,
                    albumTitle,
                    durationSeconds,
                    format,
                    bitrate,
                    sampleRate,
                    fileSize,
                    lyricsRaw,
                    lyricsTranslation,
                    genre,
                    coverUrl,
                    favorite,
                    updatedAt,
                    hue,
                    null,
                    false,
                    null);
        }
    }

    public record MusicPlaybackPlanDto(
            UUID trackId,
            String url,
            Instant expiresAt,
            Integer durationSeconds,
            String format,
            String quality
    ) {
    }

    public record MusicAlbumDto(
            UUID id,
            String title,
            String artistName,
            String coverUrl,
            LocalDate releaseDate,
            Integer totalDuration,
            Integer trackCount,
            Instant updatedAt
    ) {
    }

    public record MusicArtistDto(
            UUID id,
            String name,
            String avatarUrl,
            Integer trackCount,
            Integer albumCount,
            Instant updatedAt
    ) {
    }

    public record MusicPlaylistDto(
            UUID id,
            String name,
            String description,
            String playlistType,
            UUID coverFileId,
            String coverUrl,
            long trackCount,
            Instant updatedAt
    ) {
    }

    public record MusicDashboardDto(
            long trackCount,
            long albumCount,
            long artistCount,
            long playHistoryCount,
            long weekListeningSeconds,
            long itemsAddedToday,
            List<MusicTrackDto> recentTracks,
            List<MusicAlbumDto> recentAlbums,
            List<MusicArtistDto> featuredArtists
    ) {
    }

    public record MusicSearchResultDto(
            List<MusicTrackDto> tracks,
            List<MusicAlbumDto> albums,
            List<MusicArtistDto> artists
    ) {
    }

    public record MusicFavoriteRequest(boolean favorite) {
    }

    public record MusicPlayHistoryRequest(@Min(0) Integer playDuration) {
    }

    /** 统一音乐播放历史写入请求。 */
    public record RecordMusicPlayHistoryRequest(
            @NotBlank @Size(max = 512) String playableKey,
            @Min(0) Integer playDuration,
            @Size(max = 500) String title,
            @Size(max = 300) String artistName,
            @Size(max = 500) String albumTitle,
            @Size(max = 2048) String coverUrl,
            @Min(0) Integer durationSeconds,
            @Size(max = 255) String mediaMid
    ) {
    }

    /** 客户端累计上报的单次播放实际聆听秒数。 */
    public record MusicListeningDurationRequest(@NotNull @Min(0) Integer listenedSeconds) {
    }

    /** 本地和在线音乐统一最近播放项。 */
    public record MusicRecentItemDto(
            String playableKey,
            MusicTrackDto localTrack,
            OnlineTrackDto onlineTrack,
            Instant playedAt
    ) {
    }

    /** 播放历史条目，覆盖本地与在线播放来源。 */
    public record MusicPlayHistoryDto(
            String playableKey,
            String title,
            String artistName,
            String albumTitle,
            String coverUrl,
            Integer durationSeconds,
            Integer playDuration,
            String platform,
            String externalSongId,
            Instant playedAt
    ) {
    }

    /** 播放队列中的稳定曲目引用和展示快照。 */
    public record MusicPlaybackQueueItemDto(
            @NotBlank @Size(max = 512) String playableKey,
            @NotBlank @Size(max = 500) String title,
            @Size(max = 300) String artistName,
            @Size(max = 500) String albumTitle,
            @Size(max = 2048) String coverUrl,
            @Min(0) Integer durationSeconds,
            @Size(max = 32) String format,
            @Size(max = 255) String mediaMid
    ) {
    }

    /** 播放队列来源引用，用于跨设备按来源重建队列。 */
    public record MusicQueueSourceDto(
            @NotNull @Pattern(regexp = "library|playlist|album|artist|transient") String kind,
            @Size(max = 64) String id,
            @Size(max = 200) String title,
            @Size(max = 4) List<@Size(max = 16) String> platforms
    ) {
    }

    /** 用户播放队列缓存响应。 */
    public record MusicPlaybackQueueDto(
            List<MusicPlaybackQueueItemDto> items,
            int currentIndex,
            String repeatMode,
            boolean shuffleEnabled,
            MusicQueueSourceDto source,
            boolean truncated,
            Instant updatedAt
    ) {
    }

    /** 保存用户播放队列的请求。 */
    public record SaveMusicPlaybackQueueRequest(
            @NotNull @Size(max = 100) List<@Valid MusicPlaybackQueueItemDto> items,
            @NotNull @Min(-1) @Max(99) Integer currentIndex,
            @NotBlank @Pattern(regexp = "off|all|one") String repeatMode,
            @NotNull Boolean shuffleEnabled,
            @Valid MusicQueueSourceDto source,
            Boolean truncated
    ) {
    }

    public record CreatePlaylistRequest(
            @NotBlank @Size(max = 300) String name,
            @Size(max = 2000) String description,
            UUID coverFileId
    ) {
    }

    /**
     * 歌单更新请求。coverFileId 为部分更新：null 表示保留原封面；
     * clearCover 为 true 时显式清空封面（优先于 coverFileId）。
     */
    public record UpdatePlaylistRequest(
            @NotBlank @Size(max = 300) String name,
            @Size(max = 2000) String description,
            UUID coverFileId,
            Boolean clearCover
    ) {
    }

    public record MusicCoverUploadDto(UUID fileId) {
    }

    public record PlaylistItemsRequest(@NotEmpty @Size(max = 500) List<UUID> trackIds) {
    }

    public record MusicScanJobDto(
            UUID id,
            String status,
            Integer progress,
            Integer scannedFiles,
            String message,
            String details,
            Instant createdAt,
            Instant updatedAt
    ) {
    }

    public record MusicScrapeCandidateDto(
            String provider,
            String externalId,
            String title,
            String artistName,
            String albumTitle,
            LocalDate releaseDate,
            Integer durationSeconds,
            Integer trackNumber,
            Integer discNumber,
            String coverUrl,
            Integer score,
            String genre,
            Map<String, Object> externalIds,
            Map<String, Object> providerMetadata
    ) {
    }

    /**
     * 应用在线刮削候选的请求。
     *
     * <p>{@code fields} 为空时沿用全量应用语义；非空时按勾选集合局部写入
     * （支持 {@code cover, title, artist, album, releaseDate, trackNumber, discNumber, genre, lyrics}）。</p>
     */
    public record MusicScrapeApplyRequest(
            @NotBlank @Size(max = 64) String provider,
            @NotBlank @Size(max = 256) String externalId,
            @Size(max = 500) String title,
            @Size(max = 300) String artistName,
            @Size(max = 500) String albumTitle,
            LocalDate releaseDate,
            Integer durationSeconds,
            Integer trackNumber,
            Integer discNumber,
            @Size(max = 2048) String coverUrl,
            Integer score,
            @Size(max = 120) String genre,
            Map<String, Object> externalIds,
            Map<String, Object> providerMetadata,
            Set<String> fields,
            @Size(max = 200000) String lyricsRaw
    ) {
        /** 保留 14 参历史签名，兼容既有调用点与测试桩。 */
        public MusicScrapeApplyRequest(
                String provider,
                String externalId,
                String title,
                String artistName,
                String albumTitle,
                LocalDate releaseDate,
                Integer durationSeconds,
                Integer trackNumber,
                Integer discNumber,
                String coverUrl,
                Integer score,
                String genre,
                Map<String, Object> externalIds,
                Map<String, Object> providerMetadata
        ) {
            this(
                    provider,
                    externalId,
                    title,
                    artistName,
                    albumTitle,
                    releaseDate,
                    durationSeconds,
                    trackNumber,
                    discNumber,
                    coverUrl,
                    score,
                    genre,
                    externalIds,
                    providerMetadata,
                    null,
                    null);
        }
    }

    public record MusicScrapeRequest(boolean force) {
    }

    /**
     * 曲目元数据更新请求。除 title 外字段为部分更新：null 表示保留原值，
     * 显式传值（含空字符串）才覆盖。
     *
     * <p>封面：coverFileId 非空表示替换；clearCover 为 true 表示清空封面
     * （优先于 coverFileId）。歌词：lyricsRaw 传空字符串表示清空原文与译文。</p>
     */
    public record UpdateMusicTrackRequest(
            @Size(max = 500, message = "曲目标题过长") String title,
            @Size(max = 300, message = "歌手名称过长") String artistName,
            @Size(max = 500, message = "专辑标题过长") String albumTitle,
            @Size(max = 120, message = "流派名称过长") String genre,
            @Size(max = 200_000, message = "歌词内容过长") String lyricsRaw,
            UUID coverFileId,
            Boolean clearCover,
            @Size(max = 2048, message = "封面地址过长") String coverUrl,
            Boolean restoreOriginal,
            @Size(max = 200_000, message = "译文歌词过长") String lyricsTranslation,
            @Size(max = 200_000, message = "逐字歌词过长") String lyricsWords
    ) {
        /** 保留既有 7 参请求签名，兼容调用点与测试桩。 */
        public UpdateMusicTrackRequest(
                String title,
                String artistName,
                String albumTitle,
                String genre,
                String lyricsRaw,
                UUID coverFileId,
                Boolean clearCover) {
            this(title, artistName, albumTitle, genre, lyricsRaw, coverFileId, clearCover, null, null, null, null);
        }

        /** 保留既有 9 参请求签名，兼容调用点与测试桩。 */
        public UpdateMusicTrackRequest(
                String title,
                String artistName,
                String albumTitle,
                String genre,
                String lyricsRaw,
                UUID coverFileId,
                Boolean clearCover,
                String coverUrl,
                Boolean restoreOriginal) {
            this(title, artistName, albumTitle, genre, lyricsRaw, coverFileId, clearCover, coverUrl, restoreOriginal, null, null);
        }
    }

    /** 播放位置（用于跨设备续播）。 */
    public record PlaybackPositionDto(
            UUID trackId,
            int positionSeconds
    ) {
    }

    /** 保存播放位置请求。 */
    public record SavePositionRequest(
            @NotNull(message = "曲目标识不能为空") UUID trackId,
            @Min(value = 0, message = "播放位置不能为负数") int positionSeconds
    ) {
    }

    /**
     * 音乐播放进度。
     */
    public record MusicPlaybackProgressDto(
            String playableKey,
            long positionSeconds,
            long durationSeconds,
            boolean completed,
            Instant updatedAt,
            long version
    ) {
    }

    /**
     * 保存统一音乐播放进度请求。
     */
    public record SaveMusicPlaybackProgressRequest(
            @NotBlank
            @Size(max = 512)
            String playableKey,
            @Min(0)
            long positionSeconds,
            @Min(0)
            long durationSeconds,
            boolean completed,
            Instant clientUpdatedAt,
            @Size(max = 128)
            String deviceId
    ) {
    }
}
