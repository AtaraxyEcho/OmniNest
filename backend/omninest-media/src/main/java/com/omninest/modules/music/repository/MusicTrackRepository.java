package com.omninest.modules.music.repository;

import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.music.domain.MusicTrack;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * 音乐曲目仓储。
 *
 * @author OmniNest
 */
public interface MusicTrackRepository extends JpaRepository<MusicTrack, UUID> {
    @Query("""
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.ownerUserId = :ownerUserId and file.deleted = false
            order by track.updatedAt desc
            """)
    List<MusicTrack> findByOwnerUserIdOrderByUpdatedAtDesc(@Param("ownerUserId") UUID ownerUserId);

    @Query("""
            select count(track) from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.ownerUserId = :ownerUserId and file.deleted = false
            """)
    long countVisibleByOwnerUserId(@Param("ownerUserId") UUID ownerUserId);

    @Query("""
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.ownerUserId = :ownerUserId
              and file.deleted = false
              and track.id > :afterId
            order by track.id
            """)
    List<MusicTrack> findScrapePageAfter(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("afterId") UUID afterId,
            Pageable pageable);

    @Query("""
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.ownerUserId = :ownerUserId and file.deleted = false
            order by track.updatedAt desc
            limit 12
            """)
    List<MusicTrack> findTop12ByOwnerUserIdOrderByUpdatedAtDesc(@Param("ownerUserId") UUID ownerUserId);

    @Query("""
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.id = :id and track.ownerUserId = :ownerUserId and file.deleted = false
            """)
    Optional<MusicTrack> findByIdAndOwnerUserId(
            @Param("id") UUID id,
            @Param("ownerUserId") UUID ownerUserId
    );

    Optional<MusicTrack> findByOwnerUserIdAndFileNodeId(UUID ownerUserId, UUID fileNodeId);

    /**
     * 按文件节点查找曲目行。
     *
     * <p>表上已有 {@code uniq_music_tracks_file} 唯一约束：一行对应一个文件，
     * 共享空间曲目也由文件所有者持有，扫描去重必须按文件而不是按扫描者。</p>
     *
     * @param fileNodeId 文件节点 ID
     * @return 曲目行
     */
    Optional<MusicTrack> findByFileNodeId(UUID fileNodeId);

    List<MusicTrack> findByOwnerUserIdAndFileNodeIdIn(UUID ownerUserId, Collection<UUID> fileNodeIds);

    /**
     * 按 fileNodeId 查询所有音乐条目（不限 ownerUserId，共享空间清理用）。
     */
    List<MusicTrack> findByFileNodeIdIn(Collection<UUID> fileNodeIds);

    /**
     * 按歌名、歌手或专辑搜索用户曲目。
     *
     * @param ownerUserId 所属用户 ID
     * @param keyword 搜索关键词
     * @param pageable 分页限制
     * @return 匹配曲目
     */
    @Query("""
            select t from MusicTrack t
            join FileNode file on t.fileNodeId = file.id
            where t.ownerUserId = :ownerUserId
              and file.deleted = false
              and (
                lower(t.title) like lower(concat('%', :keyword, '%')) escape '\\'
                or lower(t.artistName) like lower(concat('%', :keyword, '%')) escape '\\'
                or lower(t.albumTitle) like lower(concat('%', :keyword, '%')) escape '\\'
              )
            order by t.updatedAt desc
            """)
    List<MusicTrack> searchByOwnerUserId(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("keyword") String keyword,
            Pageable pageable
    );

    /**
     * 按关键词搜索用户可见曲目（个人 + 共享空间），口径与 {@link #findTracksVisibleToUser} 一致。
     *
     * @param userId 当前用户 ID
     * @param sharedType 共享空间类型；{@code null} 表示不计入共享空间
     * @param keyword 已转义的关键词
     * @param pageable 分页限制
     * @return 匹配曲目
     */
    @Query("""
            select t from MusicTrack t
            join FileNode file on t.fileNodeId = file.id
            where file.deleted = false
              and (
                t.ownerUserId = :userId
                or (:sharedType is not null and file.spaceType = :sharedType)
              )
              and (
                lower(t.title) like lower(concat('%', :keyword, '%')) escape '\\'
                or lower(t.artistName) like lower(concat('%', :keyword, '%')) escape '\\'
                or lower(t.albumTitle) like lower(concat('%', :keyword, '%')) escape '\\'
              )
            order by t.updatedAt desc
            """)
    List<MusicTrack> searchVisibleToUser(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType,
            @Param("keyword") String keyword,
            Pageable pageable
    );

    /**
     * 专辑内当前用户可见的曲目（个人 + 共享空间）。
     */
    @Query("""
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.albumId = :albumId and file.deleted = false
              and (
                track.ownerUserId = :userId
                or (:sharedType is not null and file.spaceType = :sharedType)
              )
            order by track.discNumber asc, track.trackNumber asc, track.title asc
            """)
    List<MusicTrack> findVisibleAlbumTracks(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType,
            @Param("albumId") UUID albumId
    );

    @Query("""
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.albumId in :albumIds and file.deleted = false
              and (
                track.ownerUserId = :userId
                or (:sharedType is not null and file.spaceType = :sharedType)
              )
            order by track.albumId asc, track.discNumber asc, track.trackNumber asc, track.title asc
            """)
    List<MusicTrack> findVisibleTracksForAlbums(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType,
            @Param("albumIds") Collection<UUID> albumIds
    );

    /**
     * 按专辑仅返回第一首含封面的可见曲目（PostgreSQL {@code DISTINCT ON} 下推），
     * 避免专辑列表页把无独立封面专辑的全部曲目（含大歌词与 JSONB）整批拉入 JVM。
     */
    @Query(value = """
            SELECT DISTINCT ON (t.album_id) t.*
              FROM omni.music_tracks t
              JOIN omni.file_nodes f ON t.file_node_id = f.id
             WHERE t.album_id IN (:albumIds)
               AND f.is_deleted = false
               AND (
                 t.owner_user_id = :userId
                 OR (:includeShared = true AND f.space_type = 'SHARED')
               )
               AND (
                 t.cover_file_id IS NOT NULL
                 OR nullif(btrim(t.provider_metadata ->> 'coverDataUrl'), '') IS NOT NULL
                 OR nullif(btrim(t.provider_metadata ->> 'coverUrl'), '') IS NOT NULL
                 OR nullif(btrim(t.provider_metadata -> 'manual' ->> 'coverUrl'), '') IS NOT NULL
                 OR nullif(btrim(t.provider_metadata -> 'musicbrainz' ->> 'coverUrl'), '') IS NOT NULL
               )
             ORDER BY t.album_id ASC,
                      t.disc_number ASC NULLS LAST,
                      t.track_number ASC NULLS LAST,
                      t.title ASC
            """, nativeQuery = true)
    List<MusicTrack> findFirstVisibleCoverTracksForAlbums(
            @Param("userId") UUID userId,
            @Param("includeShared") boolean includeShared,
            @Param("albumIds") Collection<UUID> albumIds
    );

    @Query(value = """
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.albumId = :albumId and file.deleted = false
              and (
                track.ownerUserId = :userId
                or (:sharedType is not null and file.spaceType = :sharedType)
              )
            order by track.discNumber asc, track.trackNumber asc, track.title asc
            """,
            countQuery = """
            select count(track) from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.albumId = :albumId and file.deleted = false
              and (
                track.ownerUserId = :userId
                or (:sharedType is not null and file.spaceType = :sharedType)
              )
            """)
    Page<MusicTrack> findVisibleAlbumTracksPage(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType,
            @Param("albumId") UUID albumId,
            Pageable pageable
    );

    @Query("""
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.artistId = :artistId and file.deleted = false
              and (
                track.ownerUserId = :userId
                or (:sharedType is not null and file.spaceType = :sharedType)
              )
            order by track.albumTitle asc, track.discNumber asc, track.trackNumber asc, track.title asc
            """)
    List<MusicTrack> findVisibleArtistTracks(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType,
            @Param("artistId") UUID artistId
    );

    @Query(value = """
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.artistId = :artistId and file.deleted = false
              and (
                track.ownerUserId = :userId
                or (:sharedType is not null and file.spaceType = :sharedType)
              )
            order by track.albumTitle asc, track.discNumber asc, track.trackNumber asc, track.title asc
            """,
            countQuery = """
            select count(track) from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.artistId = :artistId and file.deleted = false
              and (
                track.ownerUserId = :userId
                or (:sharedType is not null and file.spaceType = :sharedType)
              )
            """)
    Page<MusicTrack> findVisibleArtistTracksPage(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType,
            @Param("artistId") UUID artistId,
            Pageable pageable
    );

    /**
     * 判断专辑内是否存在当前用户可见的曲目，用于共享空间专辑详情放行。
     */
    @Query("""
            select count(track) > 0 from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.albumId = :albumId and file.deleted = false
              and (
                track.ownerUserId = :userId
                or (:sharedType is not null and file.spaceType = :sharedType)
              )
            """)
    boolean existsVisibleAlbumTrack(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType,
            @Param("albumId") UUID albumId
    );

    /**
     * 判断歌手名下是否存在当前用户可见的曲目，用于共享空间歌手详情放行。
     */
    @Query("""
            select count(track) > 0 from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.artistId = :artistId and file.deleted = false
              and (
                track.ownerUserId = :userId
                or (:sharedType is not null and file.spaceType = :sharedType)
              )
            """)
    boolean existsVisibleArtistTrack(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType,
            @Param("artistId") UUID artistId
    );

    @Query("""
            select count(track) from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.ownerUserId = :ownerUserId and file.deleted = false
            """)
    long countByOwnerUserId(@Param("ownerUserId") UUID ownerUserId);

    /**
     * 查询专辑内全部可见曲目，按碟号、音轨号、曲名排序。
     *
     * @param ownerUserId 所属用户 ID
     * @param albumId 专辑 ID
     * @return 专辑曲目
     */
    @Query("""
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.ownerUserId = :ownerUserId and track.albumId = :albumId and file.deleted = false
            order by track.discNumber asc, track.trackNumber asc, track.title asc
            """)
    List<MusicTrack> findAlbumTracks(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("albumId") UUID albumId
    );

    /**
     * 分页查询专辑内可见曲目。
     *
     * <p>详情列表只需当前页的曲目，把分页下推到 SQL 才不会为每页加载整张专辑的实体。</p>
     *
     * @param ownerUserId 所属用户 ID
     * @param albumId 专辑 ID
     * @param pageable 分页参数
     * @return 当前页专辑曲目
     */
    @Query(value = """
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.ownerUserId = :ownerUserId and track.albumId = :albumId and file.deleted = false
            order by track.discNumber asc, track.trackNumber asc, track.title asc
            """,
            countQuery = """
            select count(track) from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.ownerUserId = :ownerUserId and track.albumId = :albumId and file.deleted = false
            """)
    Page<MusicTrack> findAlbumTracksPage(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("albumId") UUID albumId,
            Pageable pageable
    );

    /**
     * 查询歌手内全部可见曲目，按专辑名、碟号、音轨号排序。
     *
     * @param ownerUserId 所属用户 ID
     * @param artistId 歌手 ID
     * @return 歌手曲目
     */
    @Query("""
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.ownerUserId = :ownerUserId and track.artistId = :artistId and file.deleted = false
            order by track.albumTitle asc, track.discNumber asc, track.trackNumber asc, track.title asc
            """)
    List<MusicTrack> findArtistTracks(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("artistId") UUID artistId
    );

    /**
     * 分页查询歌手可见曲目，分页下推到 SQL。
     *
     * @param ownerUserId 所属用户 ID
     * @param artistId 歌手 ID
     * @param pageable 分页参数
     * @return 当前页歌手曲目
     */
    @Query(value = """
            select track from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.ownerUserId = :ownerUserId and track.artistId = :artistId and file.deleted = false
            order by track.albumTitle asc, track.discNumber asc, track.trackNumber asc, track.title asc
            """,
            countQuery = """
            select count(track) from MusicTrack track
            join FileNode file on track.fileNodeId = file.id
            where track.ownerUserId = :ownerUserId and track.artistId = :artistId and file.deleted = false
            """)
    Page<MusicTrack> findArtistTracksPage(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("artistId") UUID artistId,
            Pageable pageable
    );

    long countByOwnerUserIdAndAlbumId(UUID ownerUserId, UUID albumId);

    long countByOwnerUserIdAndArtistId(UUID ownerUserId, UUID artistId);

    /**
     * 批量统计存活专辑的曲目数与总时长。
     */
    @Query("""
            select t.albumId as albumId,
                   count(t) as trackCount,
                   coalesce(sum(t.durationSeconds), 0) as totalDuration
              from MusicTrack t
             where t.ownerUserId = :ownerUserId
               and t.albumId in :albumIds
             group by t.albumId
            """)
    List<MusicAlbumTrackStats> findAlbumStatsByOwnerUserIdAndAlbumIdIn(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("albumIds") Collection<UUID> albumIds
    );

    /**
     * 批量统计存活艺术家的曲目数与专辑数。
     */
    @Query("""
            select t.artistId as artistId,
                   count(t) as trackCount,
                   count(distinct t.albumId) as albumCount
              from MusicTrack t
             where t.ownerUserId = :ownerUserId
               and t.artistId in :artistIds
             group by t.artistId
            """)
    List<MusicArtistTrackStats> findArtistStatsByOwnerUserIdAndArtistIdIn(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("artistIds") Collection<UUID> artistIds
    );

    /**
     * 批量查询有曲目的 albumId 集合（避免孤立清理 N+1）。
     */
    @Query("SELECT DISTINCT t.albumId FROM MusicTrack t WHERE t.ownerUserId = :ownerUserId AND t.albumId IN :albumIds")
    List<UUID> findAlbumIdsWithTracks(@Param("ownerUserId") UUID ownerUserId, @Param("albumIds") Collection<UUID> albumIds);

    /**
     * 批量查询有曲目的 artistId 集合（避免孤立清理 N+1）。
     */
    @Query("SELECT DISTINCT t.artistId FROM MusicTrack t WHERE t.ownerUserId = :ownerUserId AND t.artistId IN :artistIds")
    List<UUID> findArtistIdsWithTracks(@Param("ownerUserId") UUID ownerUserId, @Param("artistIds") Collection<UUID> artistIds);

    /**
     * 批量查询排除待清除曲目后仍被引用的 albumId 集合。
     */
    @Query("""
            SELECT DISTINCT t.albumId FROM MusicTrack t
            WHERE t.ownerUserId = :ownerUserId
              AND t.albumId IN :albumIds
              AND t.id NOT IN :excludedTrackIds
            """)
    List<UUID> findAlbumIdsWithRemainingTracks(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("albumIds") Collection<UUID> albumIds,
            @Param("excludedTrackIds") Collection<UUID> excludedTrackIds);

    /**
     * 批量查询排除待清除曲目后仍被引用的 artistId 集合。
     */
    @Query("""
            SELECT DISTINCT t.artistId FROM MusicTrack t
            WHERE t.ownerUserId = :ownerUserId
              AND t.artistId IN :artistIds
              AND t.id NOT IN :excludedTrackIds
            """)
    List<UUID> findArtistIdsWithRemainingTracks(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("artistIds") Collection<UUID> artistIds,
            @Param("excludedTrackIds") Collection<UUID> excludedTrackIds);

    List<MusicTrack> findByOwnerUserIdAndCoverFileIdIn(UUID ownerUserId, Collection<UUID> coverFileIds);

    /**
     * 按封面文件批量查询全部曲目。
     *
     * @param coverFileIds 文件节点 ID
     * @return 曲目
     */
    List<MusicTrack> findByCoverFileIdIn(Collection<UUID> coverFileIds);

    @Query("""
            select coalesce(sum(t.durationSeconds), 0)
            from MusicTrack t
            where t.ownerUserId = :ownerUserId and t.albumId = :albumId
            """)
    long sumDurationSecondsByOwnerUserIdAndAlbumId(@Param("ownerUserId") UUID ownerUserId, @Param("albumId") UUID albumId);

    @Query(value = """
            SELECT DISTINCT (t.manual_original_metadata ->> 'coverFileId')
              FROM omni.music_tracks t
             WHERE t.owner_user_id = :ownerUserId
               AND t.manual_original_metadata ->> 'coverFileId' IS NOT NULL
               AND (t.manual_original_metadata ->> 'coverFileId') IN (:coverFileIdStrings)
            """, nativeQuery = true)
    List<String> findProtectedOriginalCoverFileIds(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("coverFileIdStrings") Collection<String> coverFileIdStrings
    );

    @Query("""
            select count(distinct t.albumId)
            from MusicTrack t
            where t.ownerUserId = :ownerUserId and t.artistId = :artistId and t.albumId is not null
            """)
    long countDistinctAlbumIdsByOwnerUserIdAndArtistId(@Param("ownerUserId") UUID ownerUserId, @Param("artistId") UUID artistId);

    /**
     * 分页查询用户可见的所有音乐（个人 + 共享合并），排序由调用方白名单约束。
     * MusicTrack.fileNodeId 与 FileNode.id 为 1:1 唯一关联，无需 SELECT DISTINCT 对大歌词/JSONB 做整行去重。
     */
    @Query("""
            SELECT t FROM MusicTrack t
            JOIN FileNode f ON t.fileNodeId = f.id
            WHERE f.deleted = false
            AND (
                t.ownerUserId = :userId
                OR (:sharedType IS NOT NULL AND f.spaceType = :sharedType)
            )
            """)
    Page<MusicTrack> findTracksVisibleToUser(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType,
            Pageable pageable);

    /**
     * 统计用户可见曲目数（个人 + 共享），口径与 {@link #findTracksVisibleToUser} 一致。
     *
     * <p>仪表盘若只按 {@code owner_user_id} 统计，共享空间里由其他成员上传的曲目会在
     * 列表页可见、首页却显示 0 首。</p>
     *
     * @param userId 当前用户 ID
     * @param sharedType 共享空间类型；{@code null} 表示不计入共享空间
     * @return 可见曲目数
     */
    @Query("""
            select count(t) from MusicTrack t
            join FileNode f on t.fileNodeId = f.id
            where f.deleted = false
              and (
                t.ownerUserId = :userId
                or (:sharedType is not null and f.spaceType = :sharedType)
              )
            """)
    long countVisibleToUser(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType);

    @Query("""
            select count(t) from MusicTrack t
            join FileNode f on t.fileNodeId = f.id
            where f.deleted = false
              and t.createdAt >= :since
              and (
                t.ownerUserId = :userId
                or (:sharedType is not null and f.spaceType = :sharedType)
              )
            """)
    long countVisibleCreatedSince(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType,
            @Param("since") Instant since);

    /**
     * 查询用户可见的最近更新曲目，口径与 {@link #findTracksVisibleToUser} 一致。
     *
     * @param userId 当前用户 ID
     * @param sharedType 共享空间类型；{@code null} 表示不计入共享空间
     * @param pageable 分页限制
     * @return 可见曲目
     */
    @Query("""
            select t from MusicTrack t
            join FileNode f on t.fileNodeId = f.id
            where f.deleted = false
              and (
                t.ownerUserId = :userId
                or (:sharedType is not null and f.spaceType = :sharedType)
              )
            order by t.updatedAt desc
            """)
    List<MusicTrack> findTopVisibleByUpdatedAtDesc(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType,
            Pageable pageable);

    /**
     * 按 ID 集合查询用户可见曲目（个人 + 共享空间），口径与
     * {@link #findTracksVisibleToUser} 一致。
     *
     * <p>只按 owner_user_id 过滤会让别人上传到共享空间的曲目从收藏、最近播放、
     * 播放历史和歌单里消失，而主曲库列得出它们——两处必须同一判据。</p>
     *
     * @param userId 当前用户 ID
     * @param trackIds 曲目 ID 集合
     * @return 可见曲目；空集合返回空列表
     */
    default List<MusicTrack> findTracksVisibleToUserByIds(UUID userId, Collection<UUID> trackIds) {
        return findTracksVisibleToUserByIds(userId, SpaceType.SHARED, trackIds);
    }

    /**
     * 按 ID 集合查询用户可见曲目，并显式指定共享空间是否计入。
     *
     * <p>共享空间关闭或角色缺少浏览权限时传 {@code null}，只返回个人曲目。</p>
     *
     * @param userId 当前用户 ID
     * @param sharedType 共享空间类型；{@code null} 表示不计入共享空间
     * @param trackIds 曲目 ID 集合
     * @return 可见曲目；空集合返回空列表
     */
    default List<MusicTrack> findTracksVisibleToUserByIds(
            UUID userId, SpaceType sharedType, Collection<UUID> trackIds) {
        if (trackIds == null || trackIds.isEmpty()) {
            return List.of();
        }
        return findVisibleTracksByIds(userId, sharedType, trackIds);
    }

    @Query("""
            SELECT DISTINCT t FROM MusicTrack t
            JOIN FileNode f ON t.fileNodeId = f.id
            WHERE f.deleted = false
            AND t.id IN :trackIds
            AND (
                t.ownerUserId = :userId
                OR (:sharedType IS NOT NULL AND f.spaceType = :sharedType)
            )
            """)
    List<MusicTrack> findVisibleTracksByIds(
            @Param("userId") UUID userId,
            @Param("sharedType") SpaceType sharedType,
            @Param("trackIds") Collection<UUID> trackIds
    );
}
