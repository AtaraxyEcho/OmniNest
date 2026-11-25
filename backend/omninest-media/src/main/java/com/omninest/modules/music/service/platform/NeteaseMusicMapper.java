package com.omninest.modules.music.service.platform;

import com.omninest.modules.music.dto.OnlineMusicDtos.OnlinePlaylistDto;
import com.omninest.modules.music.dto.OnlineMusicDtos.OnlineTrackDto;
import com.omninest.modules.music.dto.OnlineMusicDtos.PlatformUserInfo;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import tools.jackson.databind.JsonNode;

/** 网易云平台响应与 Cookie 的纯协议映射。 */
final class NeteaseMusicMapper {

    private static final String PARAM_SIZE_KEY = "paramSize";
    private static final String THUMBNAIL_SIZE = "300x300";
    private static final Set<String> COOKIE_ATTRIBUTE_NAMES = Set.of(
            "domain",
            "expires",
            "httponly",
            "max-age",
            "partitioned",
            "path",
            "priority",
            "samesite",
            "secure"
    );

    private NeteaseMusicMapper() {
    }

    static PlatformUserInfo parseUserInfo(JsonNode json) {
        if (json == null) {
            return emptyUserInfo();
        }
        JsonNode payload = json.path("data");
        if (!payload.isObject()) {
            payload = json;
        }
        JsonNode profile = payload.path("profile");
        JsonNode account = payload.path("account");
        if (!account.isObject() && payload != json) {
            account = json.path("account");
        }
        boolean profilePresent = profile.isObject();
        boolean accountPresent = account.isObject();
        String userId = valueOrEmpty(profilePresent ? profile.path("userId").asString(null) : null);
        String nickname = valueOrEmpty(profilePresent ? profile.path("nickname").asString(null) : null);
        String avatarUrl = valueOrEmpty(profilePresent ? profile.path("avatarUrl").asString(null) : null);
        if (userId.isBlank() && accountPresent) {
            userId = valueOrEmpty(account.path("id").asString(null));
        }
        if (nickname.isBlank() && accountPresent) {
            nickname = valueOrEmpty(account.path("userName").asString(null));
        }
        boolean vip = (accountPresent && account.path("vipType").asInt() > 0)
                || (profilePresent && profile.path("vipType").asInt() > 0);
        return new PlatformUserInfo(
                MusicPlatform.NETEASE.apiValue(),
                userId,
                nickname,
                avatarUrl,
                vip
        );
    }

    static OnlineTrackDto parseSearchResult(JsonNode song) {
        String songId = String.valueOf(song.path("id").asLong());
        String title = song.path("name").asString(null);
        if (songId.isBlank() || title == null || title.isBlank()) {
            return null;
        }
        JsonNode artists = song.path("ar");
        String artistName = "";
        if (artists.isArray() && !artists.isEmpty()) {
            List<String> names = new ArrayList<>();
            for (int index = 0; index < artists.size(); index++) {
                String name = artists.get(index).path("name").asString(null);
                if (name != null && !name.isBlank()) {
                    names.add(name);
                }
            }
            artistName = String.join(", ", names);
        }
        JsonNode album = song.path("al");
        String albumTitle = "";
        String coverUrl = null;
        if (album.isObject()) {
            albumTitle = album.path("name").asString(null);
            coverUrl = album.path("picUrl").asString(null);
        }
        Integer durationSeconds = null;
        long durationMillis = song.path("dt").asLong();
        if (durationMillis > 0) {
            durationSeconds = (int) (durationMillis / 1000);
        }
        Map<String, Object> extra = new LinkedHashMap<>();
        extra.put("albumId", album.isObject() ? album.path("id").asLong() : null);
        return new OnlineTrackDto(
                "netease",
                songId,
                title,
                artistName,
                albumTitle,
                coverUrl,
                durationSeconds,
                null,
                extra,
                thumbnailUrl(coverUrl)
        );
    }

    static OnlinePlaylistDto parsePlaylist(JsonNode playlist) {
        if (playlist == null) {
            return null;
        }
        String playlistId = playlist.path("id").asString(null);
        String name = playlist.path("name").asString(null);
        if (playlistId == null || playlistId.isBlank() || name == null || name.isBlank()) {
            return null;
        }
        JsonNode creator = playlist.path("creator");
        boolean creatorPresent = creator.isObject();
        Map<String, Object> extra = new LinkedHashMap<>();
        if (creatorPresent) {
            extra.put("creatorUserId", creator.path("userId").asString(null));
        }
        return new OnlinePlaylistDto(
                MusicPlatform.NETEASE.apiValue(),
                playlistId,
                name,
                playlist.path("description").asString(null),
                playlist.path("coverImgUrl").asString(null),
                playlist.hasNonNull("trackCount") ? playlist.path("trackCount").asInt() : null,
                creatorPresent ? creator.path("nickname").asString(null) : null,
                playlist.path("subscribed").asBoolean(),
                extra,
                thumbnailUrl(playlist.path("coverImgUrl").asString(null))
        );
    }

    static List<OnlineTrackDto> parseDailyRecommendedTracks(JsonNode payload) {
        JsonNode data = payload == null ? null : payload.path("data");
        JsonNode songs = data == null ? null : data.path("dailySongs");
        List<OnlineTrackDto> tracks = parseSongs(songs);
        List<OnlineTrackDto> deduplicated = new ArrayList<>();
        Set<String> seenSongIds = new HashSet<>();
        for (OnlineTrackDto track : tracks) {
            if (track.songId() != null && seenSongIds.add(track.songId())) {
                deduplicated.add(track);
            }
        }
        return List.copyOf(deduplicated);
    }

    static List<OnlineTrackDto> parseSongs(JsonNode songs) {
        if (songs == null || !songs.isArray() || songs.isEmpty()) {
            return List.of();
        }
        List<OnlineTrackDto> results = new ArrayList<>();
        for (int index = 0; index < songs.size(); index++) {
            OnlineTrackDto track = parseSearchResult(songs.get(index));
            if (track != null) {
                results.add(track);
            }
        }
        return results;
    }

    static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value;
    }

    static String playbackUrl(JsonNode json) {
        if (json == null) {
            return null;
        }
        JsonNode data = json.path("data");
        if (!data.isArray() || data.isEmpty()) {
            return null;
        }
        String url = data.get(0).path("url").asString(null);
        return url == null || url.isBlank() ? null : url;
    }

    static String normalizeCookieHeader(String rawCookie) {
        if (rawCookie == null || rawCookie.isBlank()) {
            return "";
        }
        Map<String, String> cookies = new LinkedHashMap<>();
        for (String segment : rawCookie.split(";")) {
            putCookiePair(cookies, segment);
        }
        return String.join("; ", cookies.values());
    }

    static String responseCookies(Iterable<String> setCookieHeaders) {
        Map<String, String> cookies = new LinkedHashMap<>();
        for (String setCookie : setCookieHeaders) {
            int separator = setCookie.indexOf(';');
            String pair = separator < 0 ? setCookie : setCookie.substring(0, separator);
            putCookiePair(cookies, pair);
        }
        return String.join("; ", cookies.values());
    }

    static String mergeCookieHeaders(String first, String second) {
        return normalizeCookieHeader(valueOrEmpty(first) + ";" + valueOrEmpty(second));
    }

    private static void putCookiePair(Map<String, String> cookies, String rawPair) {
        String pair = rawPair == null ? "" : rawPair.trim();
        int separator = pair.indexOf('=');
        if (separator <= 0 || separator == pair.length() - 1) {
            return;
        }
        String name = pair.substring(0, separator).trim();
        if (COOKIE_ATTRIBUTE_NAMES.contains(name.toLowerCase(Locale.ROOT))) {
            return;
        }
        String value = pair.substring(separator + 1).trim();
        cookies.put(name, name + "=" + value);
    }

    static boolean hasCookie(String cookieHeader, String name) {
        if (cookieHeader == null || cookieHeader.isBlank()) {
            return false;
        }
        for (String segment : cookieHeader.split(";")) {
            int separator = segment.indexOf('=');
            if (separator > 0 && name.equals(segment.substring(0, separator).trim())) {
                return true;
            }
        }
        return false;
    }

    static PlatformUserInfo emptyUserInfo() {
        return new PlatformUserInfo(MusicPlatform.NETEASE.apiValue(), "", "", "", false);
    }

    static PlatformUserInfo fallbackUserInfo() {
        return new PlatformUserInfo(MusicPlatform.NETEASE.apiValue(), "", "网易云账号", "", false);
    }

    /**
     * 网易云图片 CDN 通过 paramSize 提供缩放位图，列表缩略位因此不必下载原图。
     */
    static String thumbnailUrl(String coverUrl) {
        if (coverUrl == null || coverUrl.isBlank() || coverUrl.contains(PARAM_SIZE_KEY)) {
            return coverUrl;
        }
        return coverUrl
                + (coverUrl.contains("?") ? "&" : "?")
                + PARAM_SIZE_KEY
                + "="
                + THUMBNAIL_SIZE;
    }

    private static String valueOrEmpty(String value) {
        return value == null ? "" : value;
    }
}
