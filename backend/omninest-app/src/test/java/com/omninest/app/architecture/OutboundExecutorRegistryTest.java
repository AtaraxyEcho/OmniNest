package com.omninest.app.architecture;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Pattern;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;

/**
 * 出网执行体登记守卫。
 *
 * <p>本项目"会被不可信输入驱动出网"的位置不是一处，而是两类：rclone 远端，
 * 以及后端自己起的 ffmpeg/ffprobe 子进程与 JVM HTTP 客户端。SEC-10 的教训是：
 * 只盯住某一处出网点会漏掉其余位置（ffprobe 会跟随媒体内容里的播放列表引用出网，
 * rclone 会跟随重定向），而新增下一个出网点时没有任何东西会提醒开发者它需要闸门。</p>
 *
 * <p>本测试要求每个出网位置都在登记表里写明它的闸门；闸门说明缺失、或出现未登记的新出网位置，
 * 都让构建变红。登记表只覆盖主源码，测试与端口接口不参与。</p>
 *
 * @author OmniNest
 */
class OutboundExecutorRegistryTest {

    /** 出网位置的识别标记：自建 HTTP 客户端、起子进程、驱动下载器/远端网关、直连 SMTP。都是代码形状，不匹配注释里的词。 */
    private static final Pattern OUTBOUND_MARKER = Pattern.compile(
            "^import java\\.net\\.http\\.HttpClient;|HttpClient\\.(newBuilder|newHttpClient)"
                    + "|^import java\\.net\\.Socket;|new Socket\\("
                    + "|new ProcessBuilder|VideoProcessExecutor|\\.exec\\("
                    + "|\\bRestTemplate\\b|\\bRestClient\\b"
                    + "|RcloneGateway|RcloneRcClient"
                    + "|ExternalS3Gateway|AwsExternalS3Gateway"
                    + "|^import org\\.springframework\\.mail\\.javamail\\.JavaMailSenderImpl;",
            Pattern.MULTILINE
    );

    /** 地址可由数据（而非硬编码常量）决定的位置：必须声明一个真实的地址闸门。 */
    private static final Set<String> DATA_ADDRESSED_SOURCES = Set.of(
            "omninest-file/src/main/java/com/omninest/modules/file/service/DerivedAssetStorageService.java",
            "omninest-file/src/main/java/com/omninest/modules/file/service/ExternalStorageService.java",
            "omninest-file/src/main/java/com/omninest/modules/file/service/ExternalImportExecutionService.java",
            "omninest-file/src/main/java/com/omninest/modules/file/service/ExternalS3ConfigResolver.java",
            "omninest-file/src/main/java/com/omninest/modules/file/service/S3ExternalContentProvider.java",
            "omninest-file/src/main/java/com/omninest/modules/file/service/RcloneContentProvider.java",
            "omninest-file/src/main/java/com/omninest/modules/file/service/ExternalContentDirectAccessService.java",
            "omninest-file/src/main/java/com/omninest/modules/file/service/RemoteStorageDirectoryService.java",
            "omninest-file/src/main/java/com/omninest/modules/file/service/RemoteMediaDiscoveryService.java",
            "omninest-media/src/main/java/com/omninest/modules/music/service/MusicOutboundHttpClient.java",
            "omninest-media/src/main/java/com/omninest/modules/music/service/MusicStreamGatewayService.java",
            "omninest-media/src/main/java/com/omninest/modules/reader/service/ReaderOutboundHttpClient.java",
            "omninest-media/src/main/java/com/omninest/modules/reader/service/ReaderTtsSynthesisService.java"
    );

    private static final Set<String> ADDRESS_GATES = Set.of(
            "SafeUrlValidator",
            "ExternalStorageEndpointGuard",
            "MusicOnlineSourceUrlPolicy",
            "OutboundEndpointRules"
    );

    private static final Map<String, String> REGISTERED_OUTBOUND_SOURCES = Map.ofEntries(
            Map.entry("omninest-common/src/main/java/com/omninest/common/rclone/RcloneGateway.java",
                    "端口：唯一实现是 RcloneRcClient，远端地址由外部存储账户凭证决定"),
            Map.entry("omninest-common/src/main/java/com/omninest/common/storage/ExternalS3Gateway.java",
                    "端口：唯一实现是 AwsExternalS3Gateway，所有端点在 ExternalS3ConfigResolver 经 ExternalStorageEndpointGuard 校验"),
            Map.entry("omninest-infrastructure/src/main/java/com/omninest/common/storage/AwsExternalS3Gateway.java",
                    "AWS SDK v2 外部 S3 网关实现；调用方通过 ExternalS3ConfigResolver 经 ExternalStorageEndpointGuard 校验端点"),
            Map.entry("omninest-infrastructure/src/main/java/com/omninest/common/rclone/RcloneRcClient.java",
                    "RC 端点来自配置；远端地址在文件模块过 ExternalStorageEndpointGuard"),
            Map.entry("omninest-infrastructure/src/main/java/com/omninest/common/ai/AiSidecarClient.java",
                    "端点来自 config-center 的 superAdminOnly 键，自持内网 sidecar 属认可形态"),
            Map.entry("omninest-system/src/main/java/com/omninest/modules/notification/service/NotificationEmailSender.java",
                    "SMTP 端点与凭据来自 config-center 的 notification.email.* （superAdminOnly，与 clamav.host 同档）；"
                            + "内网自建中继属认可形态，证书链默认严格校验，放宽只在 trust-hosts 显式列出时发生"),
            Map.entry("omninest-file/src/main/java/com/omninest/modules/file/service/DerivedAssetStorageService.java",
                    "SafeUrlValidator.requireSafeHttpUrl 逐跳校验后取回派生资源"),
            Map.entry("omninest-file/src/main/java/com/omninest/modules/file/service/ExternalStorageService.java",
                    "ExternalStorageEndpointGuard 校验用户填写的 S3/WebDAV 端点"),
            Map.entry("omninest-file/src/main/java/com/omninest/modules/file/service/ExternalImportExecutionService.java",
                    "沿用 ExternalStorageEndpointGuard 校验过的账户端点；下载产物经 File 入库链路"),
            Map.entry("omninest-file/src/main/java/com/omninest/modules/file/service/ExternalS3ConfigResolver.java",
                    "ExternalStorageEndpointGuard 每次解密后实时校验外部 S3 端点协议、端口与内网策略"),
            Map.entry("omninest-file/src/main/java/com/omninest/modules/file/service/S3ExternalContentProvider.java",
                    "经 ExternalS3ConfigResolver 与 ExternalStorageEndpointGuard 校验后通过 ExternalS3Gateway 签发预签名或受控 Range 读取"),
            Map.entry("omninest-file/src/main/java/com/omninest/modules/file/service/RcloneContentProvider.java",
                    "经 ExternalStorageService.prepareUsableRemote 与 ExternalStorageEndpointGuard 校验后通过 RcloneGateway 切片/Range 读取"),
            Map.entry("omninest-file/src/main/java/com/omninest/modules/file/service/ExternalContentDirectAccessService.java",
                    "实时校验账户归属与 ACTIVE 状态，并经 ExternalS3ConfigResolver / ExternalStorageEndpointGuard 后提供外部文件直览与下载"),
            Map.entry("omninest-file/src/main/java/com/omninest/modules/file/service/RemoteStorageDirectoryService.java",
                    "经 ExternalS3ConfigResolver / ExternalStorageEndpointGuard 校验后列举远程存储位置子目录"),
            Map.entry("omninest-file/src/main/java/com/omninest/modules/file/service/RemoteMediaDiscoveryService.java",
                    "经 ExternalS3ConfigResolver / ExternalStorageEndpointGuard 校验后分页或递归发现远程视频文件"),
            Map.entry("omninest-file/src/main/java/com/omninest/modules/file/service/ExternalStorageOAuthTokenClient.java",
                    "提供方端点为常量；redirect_uri 只作表单字段不外连"),
            Map.entry("omninest-file/src/main/java/com/omninest/modules/file/service/MediaProbeService.java",
                    "ffprobe 子进程；输入是 MediaProbeSourceStager 取出的本地稀疏文件，不吃预签名地址，"
                            + "因此内容里内嵌的远程引用不会被跟随"),
            Map.entry("omninest-infrastructure/src/main/java/com/omninest/common/security/SsrfSafeUrlValidator.java",
                    "闸门本体"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/music/service/LrclibLyricsService.java",
                    "OutboundEndpointRules.requirePublicEndpoint + Redirect.NEVER"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/music/service/MusicBrainzMetadataProvider.java",
                    "OutboundEndpointRules.requireConfiguredEndpoint"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/music/service/MusicOutboundHttpClient.java",
                    "OutboundEndpointRules.requireConfiguredEndpoint + SafeUrlValidator.requireSafeHttpUrl + Redirect.NEVER"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/music/service/MusicStreamGatewayService.java",
                    "MusicOnlineSourceUrlPolicy + 逐跳重定向校验，禁自动跟随"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/music/service/platform/NeteaseMusicProxy.java",
                    "OutboundEndpointRules.requireConfiguredEndpoint"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/reader/service/ReaderOutboundHttpClient.java",
                    "OutboundEndpointRules.requireConfiguredEndpoint + SafeUrlValidator.requireSafeHttpUrl + Redirect.NEVER"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/reader/service/ReaderTtsSynthesisService.java",
                    "OutboundEndpointRules.requireConfiguredEndpoint + Redirect.NEVER，管理员配置的 OpenAI 兼容 TTS 接口代理"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/photos/service/PhotoGeoService.java",
                    "硬编码 Nominatim 端点，仅追加数值坐标"),
            Map.entry("omninest-worker/src/main/java/com/omninest/worker/photos/PhotoVideoPosterService.java",
                    "FileProbeSourceService.stageOwned 校验所有者并落地本地路径；ffprobe 与 "
                            + "VideoFfmpegRuntime.localCommand 仅放行 file/crypto/data，"
                            + "VideoProcessExecutor 限制超时与输出"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/video/service/TmdbMetadataProvider.java",
                    "OutboundEndpointRules.requireConfiguredEndpoint"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/video/service/VideoProbeService.java",
                    "ffprobe 子进程；先部分下载到本地临时文件再探测"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/video/service/VideoProcessExecutor.java",
                    "子进程执行、超时与输出回收的统一出口"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/video/service/VideoFfmpegRuntime.java",
                    "ffmpeg/docker CLI 可用性探测；不处理用户输入地址，仅本地或容器内固定命令"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/video/service/VideoStreamService.java",
                    "ffmpeg 实时 remux；输入为我们自己的预签名地址（L2：待评估本地暂存）"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/video/service/VideoPreviewThumbnailService.java",
                    "ffmpeg 单帧缩略图抽取；经 VideoProcessExecutor 与 VideoFfmpegRuntime 协议白名单受控执行，产物仅落 TempStagingPort"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/video/service/VideoPreviewClipService.java",
                    "ffmpeg Animated WebP 预览动图生成；经 VideoProcessExecutor 与逐输入 VideoFfmpegRuntime 协议白名单受控执行，产物仅落 TempStagingPort 有界 LRU 缓存"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/video/service/VideoTranscodeService.java",
                    "ffmpeg 转码；输入为我们自己的预签名地址（L2：待评估本地暂存）"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/video/service/WebpThumbnailEncoder.java",
                    "ffmpeg 静态 WebP 缩略图编码；仅读本地受控临时文件，经 VideoFfmpegRuntime 协议白名单与 VideoProcessExecutor 超时受控执行"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/backdrop/service/BackdropVideoThumbnailExtractor.java",
                    "ffmpeg 截帧；优先读本地 staging 文件"),
            Map.entry("omninest-media/src/main/java/com/omninest/modules/weather/service/WeatherService.java",
                    "RestTemplate 端点来自 config-center 的 weather.qweather.url（管理员维护的专属 API Host）；"
                            + "仅拼接固定 Weather v1 / Air Quality v1 / GeoAPI 路径与归一化经纬度或编码后的查询参数"),
            Map.entry("omninest-infrastructure/src/main/java/com/omninest/common/security/ClamAvScanner.java",
                    "TCP Socket 连接 clamd；主机与端口来自 config-center 的 clamav.* （内网自建服务属认可形态）"),
            Map.entry("omninest-worker/src/main/java/com/omninest/worker/runtime/WorkerRuntimeReporter.java",
                    "端点来自 config-center 的 superAdminOnly 键")
    );

    @Test
    void everyOutboundExecutorIsRegisteredWithItsGate() throws IOException {
        Path root = findBackendRoot();
        Set<String> violations = new HashSet<>();
        for (String module : List.of(
                "omninest-common", "omninest-infrastructure", "omninest-system",
                "omninest-file", "omninest-media", "omninest-worker", "omninest-app")) {
            Path sourceRoot = root.resolve(module).resolve("src/main/java");
            if (!Files.isDirectory(sourceRoot)) {
                continue;
            }
            try (Stream<Path> files = Files.walk(sourceRoot)) {
                files.filter(path -> path.toString().endsWith(".java")).forEach(path -> {
                    String relative = normalize(root.relativize(path));
                    try {
                        if (OUTBOUND_MARKER.matcher(Files.readString(path)).find()
                                && !REGISTERED_OUTBOUND_SOURCES.containsKey(relative)) {
                            violations.add(relative);
                        }
                    } catch (IOException exception) {
                        throw new IllegalStateException("读取源码失败: " + relative, exception);
                    }
                });
            }
        }
        assertEquals(Set.of(), violations,
                "新增出网位置必须先进登记表并写明闸门，否则视为未评审的出网面");
    }

    @Test
    void dataAddressedSourcesDeclareARealGate() {
        DATA_ADDRESSED_SOURCES.forEach(relative -> {
            String gate = REGISTERED_OUTBOUND_SOURCES.get(relative);
            assertTrue(gate != null && ADDRESS_GATES.stream().anyMatch(gate::contains),
                    "地址来自数据的出网位置必须声明真实存在的地址闸门: " + relative);
        });
    }

    @Test
    void registryEntriesStillExist() throws IOException {
        Path root = findBackendRoot();
        assertEquals(List.of(), REGISTERED_OUTBOUND_SOURCES.keySet().stream()
                .filter(entry -> !Files.isRegularFile(root.resolve(entry)))
                .toList(), "登记表条目必须对应仍存在的源文件");
    }

    private Path findBackendRoot() {
        Path current = Path.of("").toAbsolutePath();
        while (current != null) {
            if (Files.isDirectory(current.resolve("omninest-file")) && Files.isRegularFile(current.resolve("pom.xml"))) {
                return current;
            }
            current = current.getParent();
        }
        throw new IllegalStateException("未找到 backend 根目录");
    }

    private String normalize(Path path) {
        return path.toString().replace('\\', '/');
    }
}
