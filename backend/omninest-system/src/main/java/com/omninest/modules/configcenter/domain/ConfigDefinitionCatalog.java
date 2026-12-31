package com.omninest.modules.configcenter.domain;

import java.math.BigDecimal;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;

/**
 * 配置中心唯一可编辑目录。
 *
 * <p>目录只包含经过批准、适合由管理员动态调整的业务配置。未列入目录的部署边界、
 * 凭据托管和算法内部参数由 application 配置或业务代码提供稳定默认值。旧键保留在隐藏集合中，
 * 用于阻止旧客户端继续写入。
 */
public final class ConfigDefinitionCatalog {
    private static final List<String> BOOLEAN_VALUES = List.of("true", "false");
    private static final Map<String, ConfigDefinition> DEFINITIONS = buildDefinitions();
    private static final Map<String, Integer> ORDER_INDEX = buildOrderIndex();
    private static final Set<String> HIDDEN_KEYS = Set.of(
            "media.metadata-providers.enabled",
            "media.metadata-provider.tmdb.enabled",
            "media.metadata-provider.tmdb.api-key",
            "media.metadata-provider.tmdb.access-token",
            "media.metadata-provider.tmdb.base-url",
            "media.metadata-provider.tmdb.language",
            "media.metadata-provider.tmdb.timeout-seconds",
            "media.metadata-provider.tmdb.search-queries-strategy",
            "media.metadata-provider.tmdb.max-results",
            "media.metadata-provider.tmdb.include-adult",
            "media.auto-import.enabled",
            "transcode.enabled",
            "reader.metadata-providers.enabled",
            "reader.metadata-provider.google-books.enabled",
            "reader.metadata-provider.google-books.base-url",
            "reader.metadata-provider.google-books.language",
            "reader.metadata-provider.google-books.max-results",
            "reader.metadata-provider.google-books.timeout-seconds",
            "reader.metadata-provider.google-books.api-key",
            "reader.metadata-provider.open-library.enabled",
            "reader.metadata-provider.open-library.base-url",
            "reader.metadata-provider.open-library.language",
            "reader.metadata-provider.open-library.timeout-seconds",
            "reader.metadata-provider.open-library.max-results",
            "reader.auto-import.enabled",
            "music.metadata-providers.enabled",
            "music.metadata-provider.musicbrainz.enabled",
            "music.metadata-provider.musicbrainz.base-url",
            "music.metadata-provider.musicbrainz.user-agent",
            "music.metadata-provider.musicbrainz.cover-base-url",
            "music.metadata-provider.musicbrainz.request-delay-ms",
            "music.auto-import.enabled",
            "music.platform.online.enabled",
            "music.platform.netease.enabled",
            "music.platform.netease.base-url",
            "music.platform.netease.request-delay-ms",
            "music.platform.netease.playback-host-suffixes",
            "music.platform.qq.enabled",
            "music.platform.qq.u-url",
            "music.platform.qq.c-url",
            "music.platform.qq.playback-host-suffixes",
            "music.qq.enabled",
            "music.qq.u-url",
            "music.qq.c-url",
            "music.qq.hosts",
            "photo.ai.endpoint",
            "photo.ai.timeout-seconds",
            "photo.geo.rate-limit-per-second",
            "photo.geo.cache-enabled",
            "storage.quota.warning.percent",
            "storage.quota.default.gb",
            "shared_space.enabled",
            "shared_space.max_bytes",
            "upload.bandwidth.enabled",
            "upload.bandwidth.max-parts-per-second",
            "upload.bandwidth.burst-capacity",
            "rate-limit.default-limit",
            "security.clamav.enabled",
            "security.clamav.host",
            "security.clamav.port",
            "security.clamav.timeout-millis",
            "weather.qweather.project-id",
            "weather.qweather.credential-id",
            "weather.qweather.base-url",
            "weather.qweather.private-key",
            "file.local-media.enabled",
            "file.local-media.max-files-per-scan",
            "file.local-media.max-scan-depth"
    );

    private ConfigDefinitionCatalog() {
    }

    public static List<ConfigDefinition> definitions() {
        return List.copyOf(DEFINITIONS.values());
    }

    public static Optional<ConfigDefinition> find(String key) {
        return Optional.ofNullable(DEFINITIONS.get(key));
    }

    public static boolean isKnownHidden(String key) {
        return HIDDEN_KEYS.contains(key);
    }

    /** 返回配置项在受控目录中的逻辑排序序号，供配置中心列表稳定按分组与重要度展示。 */
    public static int orderIndex(String key) {
        return ORDER_INDEX.getOrDefault(key, Integer.MAX_VALUE);
    }

    private static Map<String, Integer> buildOrderIndex() {
        Map<String, Integer> index = new LinkedHashMap<>(DEFINITIONS.size());
        int order = 0;
        for (String key : DEFINITIONS.keySet()) {
            index.put(key, order++);
        }
        return Map.copyOf(index);
    }

    private static Map<String, ConfigDefinition> buildDefinitions() {
        Map<String, ConfigDefinition> values = new LinkedHashMap<>();

        // 一般/系统（版本分发与日志清理）。
        add(values, string("app.version.latest", "", "general", ConfigSurface.GENERAL,
                "config.appVersion.latest", "客户端最新版本号（留空表示已最新）", false, 64));
        add(values, string("app.version.release-notes-url", "", "general", ConfigSurface.GENERAL,
                "config.appVersion.releaseNotesUrl", "当前版本发布说明地址", false, 512));
        add(values, string("app.version.download-url", "", "general", ConfigSurface.GENERAL,
                "config.appVersion.downloadUrl", "安装包下载页地址", false, 512));
        add(values, bool("log-retention.enabled", true, "general", ConfigSurface.GENERAL,
                "config.logRetention.enabled", "是否启用日志与临时文件保留清理任务"));
        add(values, number("log-retention.retention-days", "14", "general", ConfigSurface.GENERAL,
                "config.logRetention.retentionDays", "日志归档与临时文件保留天数", 1, 365));
        add(values, string("log-retention.scan-paths", "logs", "general", ConfigSurface.GENERAL,
                "config.logRetention.scanPaths", "保留清理扫描目录（逗号分隔的运行目录相对路径）", false, 500));

        // 安全与扫描（开关 -> 连接主机/端口 -> 超时 -> 滞留策略）。
        add(values, bool("clamav.enabled", false, "security", ConfigSurface.GENERAL,
                "config.security.clamav.enabled", "是否启用 ClamAV 文件安全扫描（公网生产需在配置中心改为 true）"));
        add(values, string("clamav.host", "localhost", "security", ConfigSurface.GENERAL,
                "config.security.clamav.host", "ClamAV 服务主机", false, 255));
        add(values, number("clamav.port", "3310", "security", ConfigSurface.GENERAL,
                "config.security.clamav.port", "ClamAV 服务端口", 1, 65_535));
        add(values, number("clamav.timeout-millis", "2000000", "security", ConfigSurface.GENERAL,
                "config.security.clamav.timeout", "单文件安全扫描时限（毫秒，活性护栏）", 1_000, 3_600_000));
        add(values, number("security.quarantine.retention-days", "7", "security", ConfigSurface.GENERAL,
                "config.security.quarantine.retentionDays", "隔离滞留对象保留天数", 1, 90));

        // 存储与上传（配额 -> 共享空间 -> 上传限速）。
        add(values, number("storage.quota.default", "10", "storage", ConfigSurface.GENERAL,
                "config.storage.defaultQuota", "新用户默认存储配额（GB，0 表示无限制）", 0, 1_048_576));
        add(values, number("storage.quota.warning", "80", "storage", ConfigSurface.GENERAL,
                "config.storage.warningPercent", "存储配额预警阈值百分比", 1, 100));
        add(values, bool("share.enabled", true, "storage", ConfigSurface.GENERAL,
                "config.storage.sharedSpace", "是否启用共享空间"));
        add(values, number("share.max-bytes", "322122547200", "storage", ConfigSurface.GENERAL,
                "config.storage.sharedSpaceLimit", "共享空间最大容量（字节，0 表示无限制）", 0, Long.MAX_VALUE));
        add(values, bool("upload.rate.enabled", true, "storage", ConfigSurface.GENERAL,
                "config.upload.rate", "是否启用上传签发限速"));

        // 影视媒体（自动导入/转码 -> TMDB 开关、凭据、端点与搜索策略）。
        add(values, bool("media.import.enabled", true, "media", ConfigSurface.GENERAL,
                "config.media.autoImport", "是否启用媒体自动导入"));
        add(values, bool("media.transcode.enabled", false, "media", ConfigSurface.GENERAL,
                "config.media.transcode", "是否启用媒体转码"));
        add(values, bool("media.tmdb.enabled", true, "media", ConfigSurface.INTEGRATION,
                "config.integration.tmdb.enabled", "是否启用 TMDB"));
        add(values, sensitive("media.tmdb.key", "", "media", ConfigSurface.INTEGRATION,
                "config.integration.tmdb.apiKey", "TMDB v3 API Key", 1024));
        add(values, sensitive("media.tmdb.token", "", "media", ConfigSurface.INTEGRATION,
                "config.integration.tmdb.accessToken", "TMDB v4 Access Token", 2048));
        add(values, string("media.tmdb.url", "https://api.themoviedb.org/3", "media", ConfigSurface.INTEGRATION,
                "config.integration.tmdb.baseUrl", "TMDB API 基础地址", false, 512));
        add(values, string("media.tmdb.image-url", "https://image.tmdb.org/t/p", "media",
                ConfigSurface.INTEGRATION, "config.integration.tmdb.imageUrl",
                "TMDB 图床基础地址", false, 512));
        add(values, string("media.tmdb.proxy-url", "", "media", ConfigSurface.INTEGRATION,
                "config.integration.tmdb.proxyUrl",
                "TMDB 出站代理（http://host:port，留空直连）", false, 512));
        add(values, string("media.tmdb.lang", "zh-CN", "media", ConfigSurface.INTEGRATION,
                "config.integration.tmdb.language", "TMDB 返回语言", false, 32));
        add(values, enumString("media.tmdb.strategy", "NORMALIZED_AND_FALLBACKS", "media",
                ConfigSurface.INTEGRATION, "config.integration.tmdb.strategy", "TMDB 搜索策略",
                List.of("NORMALIZED_ONLY", "NORMALIZED_AND_FALLBACKS", "RAW_ONLY"), 64));
        add(values, number("media.tmdb.limit", "8", "media", ConfigSurface.INTEGRATION,
                "config.integration.tmdb.maxResults", "TMDB 单次搜索结果上限", 1, 20));
        add(values, number("media.tmdb.timeout", "15", "media", ConfigSurface.INTEGRATION,
                "config.integration.tmdb.timeout", "TMDB 请求超时（秒）", 3, 120));
        add(values, bool("media.tmdb.adult", false, "media", ConfigSurface.INTEGRATION,
                "config.integration.tmdb.includeAdult", "TMDB 是否包含成人内容"));

        // 音乐与音频（导入/在线总开关 -> 网易云音乐 -> MusicBrainz）。
        add(values, bool("music.import.enabled", true, "music", ConfigSurface.GENERAL,
                "config.music.import", "是否启用音乐自动导入"));
        add(values, bool("music.online.enabled", true, "music", ConfigSurface.INTEGRATION,
                "config.integration.music.online", "是否启用在线音乐"));
        add(values, bool("music.netease.enabled", true, "music", ConfigSurface.INTEGRATION,
                "config.integration.netease.enabled", "网易云音乐平台开关"));
        add(values, string("music.netease.url", "http://localhost:3001", "music", ConfigSurface.INTEGRATION,
                "config.integration.netease.baseUrl", "网易云音乐 API 地址", false, 512));
        add(values, string("music.netease.hosts", "music.126.net,music.163.com", "music", ConfigSurface.INTEGRATION,
                "config.integration.netease.hosts", "网易云音乐播放域名后缀", false, 512));
        add(values, bool("music.musicbrainz.enabled", true, "music", ConfigSurface.INTEGRATION,
                "config.integration.musicbrainz.enabled", "是否启用 MusicBrainz"));
        add(values, string("music.musicbrainz.url", "https://musicbrainz.org/ws/2", "music",
                ConfigSurface.INTEGRATION, "config.integration.musicbrainz.baseUrl", "MusicBrainz API 地址", false, 512));
        add(values, string("music.musicbrainz.cover-url", "https://coverartarchive.org/release", "music",
                ConfigSurface.INTEGRATION, "config.integration.musicbrainz.coverBaseUrl", "MusicBrainz 封面地址", false, 512));
        add(values, string("music.musicbrainz.ua", "OmniNest/0.1.0 (music@omninest.local)", "music",
                ConfigSurface.INTEGRATION, "config.integration.musicbrainz.userAgent", "MusicBrainz User-Agent", false, 512));

        // 照片与图像（AI 图像分析 -> GeoNames 地理编码）。
        add(values, bool("photo.ai.enabled", false, "photo", ConfigSurface.INTEGRATION,
                "config.integration.photoAi.enabled", "是否启用图像分析"));
        add(values, string("photo.ai.url", "http://localhost:8090", "photo", ConfigSurface.INTEGRATION,
                "config.integration.photoAi.endpoint", "图像分析服务地址", false, 512));
        add(values, number("photo.ai.timeout", "30", "photo", ConfigSurface.INTEGRATION,
                "config.integration.photoAi.timeout", "图像分析请求超时（秒）", 3, 120));
        add(values, string("photo.ai.pipeline-version", "", "photo", ConfigSurface.INTEGRATION,
                "config.integration.photoAi.pipelineVersion",
                "图像分析流水线版本覆盖值（留空则自动探测侧车）", false, 128));
        add(values, bool("photo.geo.offline", true, "photo", ConfigSurface.GENERAL,
                "config.photo.geo.offline", "是否启用 GeoNames 离线逆地理编码"));
        add(values, bool("photo.geo.nominatim", false, "photo", ConfigSurface.GENERAL,
                "config.photo.geo.nominatim", "离线未命中时是否回退 Nominatim 在线服务"));
        add(values, number("photo.geo.rate", "1", "photo", ConfigSurface.GENERAL,
                "config.photo.geo.rate", "地理编码每秒请求上限", 1, 10));
        add(values, number("photo.geo.max-distance-km", "100", "photo", ConfigSurface.GENERAL,
                "config.photo.geo.maxDistance", "离线最近城市最大可信距离（公里，0 表示不限制）", 0, 2000));
        add(values, bool("photo.geo.import.auto", true, "photo", ConfigSurface.GENERAL,
                "config.photo.geo.importAuto", "启动时无已发布数据集且文件齐全时自动触发 GeoNames 导入"));
        add(values, number("photo.geo.import.batch-size", "1000", "photo", ConfigSurface.GENERAL,
                "config.photo.geo.importBatchSize", "GeoNames 导入每批写入行数", 100, 10_000));

        // 阅读（本地提取与自动导入 -> 多源在线刮削集成）。
        add(values, bool("reader.import.enabled", true, "reader", ConfigSurface.GENERAL,
                "config.reader.import", "是否启用阅读内容自动导入"));
        add(values, bool("reader.local-metadata.extract-intro-chapter", true, "reader", ConfigSurface.GENERAL,
                "config.reader.localMetadataIntroChapter",
                "EPUB OPF 缺失简介时是否扫描前3节内明确题为内容简介的页面作为兜底"));
        add(values, bool("reader.scrape.enabled", false, "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.enabled", "是否启用阅读器在线元数据刮削"));
        add(values, bool("reader.scrape.auto-on-import", false, "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.autoOnImport", "导入并提取本地元数据后仍缺少简介时是否自动排队在线刮削"));
        add(values, string("reader.scrape.proxy-url", "", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.proxyUrl", "阅读刮削出站代理，如 http://127.0.0.1:7897（留空直连）",
                false, 512));
        add(values, bool("reader.scrape.bangumi.enabled", true, "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.bangumiEnabled", "是否启用 Bangumi 书籍/漫画刮削（国内直连可用）"));
        add(values, string("reader.scrape.bangumi.url", "https://api.bgm.tv", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.bangumiUrl", "Bangumi API 基础地址", false, 512));
        add(values, bool("reader.scrape.google-books.enabled", false, "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.googleBooksEnabled", "是否启用 Google Books 刮削（国内需配置代理或反代地址）"));
        add(values, string("reader.scrape.google-books.url", "https://www.googleapis.com/books/v1", "reader",
                ConfigSurface.INTEGRATION, "config.integration.reader.googleBooksUrl",
                "Google Books API 基础地址", false, 512));
        add(values, sensitive("reader.scrape.google-books.api-key", "", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.googleBooksApiKey", "Google Books API Key（可选）", 512));
        add(values, bool("reader.scrape.open-library.enabled", false, "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.openLibraryEnabled", "是否启用 Open Library 刮削（外版书开源兜底）"));
        add(values, string("reader.scrape.open-library.url", "https://openlibrary.org", "reader",
                ConfigSurface.INTEGRATION, "config.integration.reader.openLibraryUrl",
                "Open Library API 基础地址", false, 512));
        add(values, string("reader.scrape.custom.base-url", "", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.customBaseUrl", "自定义图书元数据聚合网关基础地址（可选）", false, 512));
        add(values, sensitive("reader.scrape.custom.api-key", "", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.customApiKey", "自定义图书元数据聚合网关鉴权密钥（可选）", 512));
        add(values, bool("reader.opds.enabled", false, "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.opdsEnabled",
                "是否启用 OPDS 1.2 / 2.0 外部电子书目录服务（默认关闭，强制使用独立 OPDS 令牌）"));
        add(values, number("reader.opds.page-size", "50", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.opdsPageSize",
                "OPDS 目录单页返回条目数上限（10-200）", 10, 200));
        add(values, enumString("reader.tts.provider", "system", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.ttsProvider",
                "阅读器新用户默认推荐语音渠道（system=设备系统语音, sidecar=本地AI侧车, azure=微软Azure, openai=OpenAI兼容）",
                List.of("system", "sidecar", "azure", "openai"), 32));
        add(values, bool("reader.tts.sidecar.enabled", false, "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.ttsSidecarEnabled",
                "是否开放本地 AI 侧车（离线 Matcha / Kokoro）语音朗读渠道"));
        add(values, string("reader.tts.sidecar.voice", "matcha_zh_en", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.ttsSidecarVoice",
                "本地 AI 侧车默认发音人音色（例如 matcha_zh_en、zf_xiaoxiao、zm_yunxi、zm_yunjian）",
                false, 128));
        add(values, bool("reader.tts.azure.enabled", false, "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.ttsAzureEnabled",
                "是否开放微软 Azure Speech 神经语音朗读渠道（官方 F0 免费层每月 50 万字符免费）"));
        add(values, string("reader.tts.azure.region", "eastasia", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.ttsAzureRegion",
                "微软 Azure Speech 区域编码（例如 eastasia、southeastasia、eastus）",
                false, 64));
        add(values, sensitive("reader.tts.azure.api-key", "", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.ttsAzureApiKey",
                "微软 Azure Speech 订阅密钥（F0 免费层每月 50 万字符免费）", 512));
        add(values, string("reader.tts.azure.voice", "zh-CN-XiaoxiaoNeural", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.ttsAzureVoice",
                "微软 Azure Speech 默认发音人音色（例如 zh-CN-XiaoxiaoNeural、zh-CN-YunxiNeural）",
                false, 128));
        add(values, bool("reader.tts.openai.enabled", false, "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.ttsOpenAiEnabled",
                "是否启用 OpenAI 兼容神经语音 TTS 代理（支持自托管 Kokoro/Edge-TTS/CosyVoice 容器或云端 API）"));
        add(values, string("reader.tts.openai.base-url", "", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.ttsOpenAiBaseUrl",
                "OpenAI 兼容 TTS 服务基础地址（例如 http://127.0.0.1:8880 或 https://api.openai.com）",
                false, 512));
        add(values, sensitive("reader.tts.openai.api-key", "", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.ttsOpenAiApiKey",
                "OpenAI 兼容 TTS 鉴权密钥（可选，自托管无鉴权容器可留空）", 512));
        add(values, string("reader.tts.openai.model", "tts-1", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.ttsOpenAiModel",
                "语音合成模型名称（例如 kokoro、tts-1、gpt-4o-mini-tts）", false, 128));
        add(values, string("reader.tts.openai.voice", "zh-CN-XiaoxiaoNeural", "reader", ConfigSurface.INTEGRATION,
                "config.integration.reader.ttsOpenAiVoice",
                "默认发音人音色名称（例如 zf_xiaoxiao、zh-CN-XiaoxiaoNeural、alloy）", false, 128));

        // 背景库（大小限制 -> 数量与频次限制）。视频上界低于 spring.servlet.multipart 的 512MB，留出信封开销余量。
        add(values, number("backdrop.max-image-bytes", "20971520", "backdrop", ConfigSurface.GENERAL,
                "config.backdrop.maxImageBytes", "背景图片单文件大小上限（字节）", 1024 * 1024, 128 * 1024 * 1024));
        add(values, number("backdrop.max-video-bytes", "469762048", "backdrop", ConfigSurface.GENERAL,
                "config.backdrop.maxVideoBytes", "背景视频单文件大小上限（字节）", 1024 * 1024, 480 * 1024 * 1024));
        add(values, number("backdrop.max-assets-per-user", "30", "backdrop", ConfigSurface.GENERAL,
                "config.backdrop.maxAssetsPerUser", "每用户背景素材数量上限", 1, 200));
        add(values, number("backdrop.upload.rate-per-hour", "20", "backdrop", ConfigSurface.GENERAL,
                "config.backdrop.uploadRatePerHour", "每用户每小时上传次数上限", 1, 1000));

        // 天气服务（开关与默认地区 -> 和风天气端点与认证凭据）。
        add(values, bool("weather.enabled", true, "weather", ConfigSurface.INTEGRATION,
                "config.weather.enabled", "是否启用天气服务"));
        add(values, string("weather.location", "北京", "weather", ConfigSurface.INTEGRATION,
                "config.integration.qweather.location", "天气默认位置", false, 128));
        add(values, string("weather.qweather.url", "", "weather",
                ConfigSurface.INTEGRATION, "config.integration.qweather.baseUrl",
                "和风天气专属 API Host（在和风天气控制台查看，例如 https://xxxx.qweatherapi.com）", false, 512));
        add(values, string("weather.qweather.project", "", "weather", ConfigSurface.INTEGRATION,
                "config.integration.qweather.projectId", "和风天气项目 ID", false, 255));
        add(values, string("weather.qweather.credential", "", "weather", ConfigSurface.INTEGRATION,
                "config.integration.qweather.credentialId", "和风天气凭据 ID", false, 255));
        add(values, sensitive("weather.qweather.key", "", "weather", ConfigSurface.INTEGRATION,
                "config.integration.qweather.privateKey", "和风天气 Ed25519 私钥", 8192));

        // 邮件与通知（开关 -> 服务器与连接安全 -> 认证凭据 -> 模板与频次）。
        add(values, bool("notification.email.enabled", false, "notification", ConfigSurface.INTEGRATION,
                "config.integration.mail.enabled", "是否启用通知邮件投递"));
        add(values, string("notification.email.host", "", "notification", ConfigSurface.INTEGRATION,
                "config.integration.mail.host", "SMTP 服务器主机（内网地址允许）", false, 255));
        add(values, number("notification.email.port", "587", "notification", ConfigSurface.INTEGRATION,
                "config.integration.mail.port", "SMTP 服务器端口", 1, 65_535));
        add(values, enumString("notification.email.security", "STARTTLS", "notification",
                ConfigSurface.INTEGRATION, "config.integration.mail.security", "SMTP 连接加密方式",
                List.of("NONE", "STARTTLS", "SSL"), 16));
        add(values, string("notification.email.username", "", "notification", ConfigSurface.INTEGRATION,
                "config.integration.mail.username", "SMTP 登录账号", false, 255));
        add(values, sensitive("notification.email.password", "", "notification", ConfigSurface.INTEGRATION,
                "config.integration.mail.password", "SMTP 登录口令", 512));
        add(values, string("notification.email.from", "", "notification", ConfigSurface.INTEGRATION,
                "config.integration.mail.from", "发件人地址（留空时使用登录账号）", false, 320));
        add(values, enumString("notification.email.format", "PLAIN", "notification",
                ConfigSurface.INTEGRATION, "config.integration.mail.format", "邮件正文格式",
                List.of("PLAIN", "RICH"), 16));
        add(values, string("notification.email.web-base-url", "", "notification", ConfigSurface.INTEGRATION,
                "config.integration.mail.webBaseUrl", "邮件内链接指向的站点地址（留空则不带链接）", false, 512));
        add(values, string("notification.email.trust-hosts", "", "notification", ConfigSurface.INTEGRATION,
                "config.integration.mail.trustHosts", "跳过证书校验的主机清单（逗号分隔，仅内网自签证书场景）",
                false, 512));
        add(values, number("notification.email.timeout-millis", "10000", "notification", ConfigSurface.INTEGRATION,
                "config.integration.mail.timeout", "SMTP 连接与读取时限（毫秒）", 1_000, 120_000));
        add(values, number("notification.email.rate-per-hour", "30", "notification", ConfigSurface.INTEGRATION,
                "config.integration.mail.ratePerHour", "每用户每小时邮件投递上限（0 表示不限制）", 0, 100_000));
        // notification...
        return Collections.unmodifiableMap(values);
    }

    private static ConfigDefinition bool(
            String key, boolean defaultValue, String category, ConfigSurface surface,
            String displayCode, String description
    ) {
        return new ConfigDefinition(
                key, Boolean.toString(defaultValue), ConfigValueType.BOOLEAN, category, RefreshScope.HOT,
                surface, displayCode, description, false, null, null, 5, BOOLEAN_VALUES
        );
    }

    private static ConfigDefinition number(
            String key, String defaultValue, String category, ConfigSurface surface,
            String displayCode, String description, long minValue, long maxValue
    ) {
        return new ConfigDefinition(
                key, defaultValue, ConfigValueType.NUMBER, category, RefreshScope.HOT, surface, displayCode,
                description, false, BigDecimal.valueOf(minValue), BigDecimal.valueOf(maxValue), 32, List.of()
        );
    }

    private static ConfigDefinition string(
            String key, String defaultValue, String category, ConfigSurface surface,
            String displayCode, String description, boolean sensitive, int maxLength
    ) {
        return new ConfigDefinition(
                key, defaultValue, ConfigValueType.STRING, category, RefreshScope.HOT, surface, displayCode,
                description, sensitive, null, null, maxLength, List.of()
        );
    }

    private static ConfigDefinition sensitive(
            String key, String defaultValue, String category, ConfigSurface surface,
            String displayCode, String description, int maxLength
    ) {
        return string(key, defaultValue, category, surface, displayCode, description, true, maxLength);
    }

    private static ConfigDefinition enumString(
            String key, String defaultValue, String category, ConfigSurface surface,
            String displayCode, String description, List<String> allowedValues, int maxLength
    ) {
        return new ConfigDefinition(
                key, defaultValue, ConfigValueType.STRING, category, RefreshScope.HOT, surface, displayCode,
                description, false, null, null, maxLength, allowedValues
        );
    }

    private static void add(Map<String, ConfigDefinition> values, ConfigDefinition definition) {
        if (values.put(definition.key(), definition) != null) {
            throw new IllegalStateException("配置目录存在重复键: " + definition.key());
        }
    }
}
