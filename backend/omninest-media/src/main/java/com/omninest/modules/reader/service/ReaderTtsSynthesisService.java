package com.omninest.modules.reader.service;

import com.omninest.common.ai.SpeechSynthesisGateway;
import com.omninest.common.ai.SpeechSynthesisGateway.SynthesizedSpeech;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.security.BoundedHttpResponses;
import com.omninest.common.security.OutboundEndpointRules;
import com.omninest.common.security.SafeUrlValidator;
import com.omninest.modules.reader.dto.ReaderTtsDtos.ReaderTtsConfigStatusDto;
import com.omninest.modules.reader.dto.ReaderTtsDtos.ReaderTtsProviderOptionDto;
import com.omninest.modules.reader.dto.ReaderTtsDtos.ReaderTtsSynthesizeRequest;
import com.omninest.modules.reader.dto.ReaderTtsDtos.ReaderTtsTestRequest;
import com.omninest.modules.reader.dto.ReaderTtsDtos.ReaderTtsVoiceOptionDto;
import jakarta.annotation.PreDestroy;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Duration;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.Iterator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.regex.Pattern;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * 阅读器多源神经语音代理与热句缓存服务。
 *
 * <p>统一承载三种服务端语音引擎并共享同一套热句 LRU 缓存、单飞去重与出站并发闸门：
 * <ol>
 *   <li>{@code sidecar}：复用现有本地 AI 侧车（{@code sherpa-onnx} Kokoro-int8，零新增容器、空闲自动卸载）；</li>
 *   <li>{@code azure}：微软 Azure Speech 官方 REST API（F0 免费层 50 万字/月，正版晓晓/云希/云健）；</li>
 *   <li>{@code openai}：任意 OpenAI 兼容 {@code /v1/audio/speech} 网关（CosyVoice2、Fish-Speech、云端 API）。</li>
 * </ol>
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class ReaderTtsSynthesisService {

    private static final Duration CONNECT_TIMEOUT = Duration.ofSeconds(8);
    private static final Duration REQUEST_TIMEOUT = Duration.ofSeconds(30);
    private static final int SIDECAR_TIMEOUT_SECONDS = 30;
    private static final int MAX_AUDIO_BYTES = 8 * 1024 * 1024;
    private static final int MAX_CACHE_ENTRIES = 64;
    private static final long MAX_CACHE_TOTAL_BYTES = 12L * 1024 * 1024;
    private static final int MAX_CONCURRENT_UPSTREAM = 8;
    private static final String DEFAULT_TEST_TEXT = "你好，这是 OmniNest 神经语音朗读试听。";
    private static final String USER_AGENT = "OmniNest/1.0 (ReaderTTS)";
    private static final String AZURE_OUTPUT_FORMAT = "audio-24khz-48kbitrate-mono-mp3";
    private static final Pattern SAFE_IDENTIFIER = Pattern.compile("^[A-Za-z0-9._:@/\\- ]{1,128}$");
    private static final Pattern AZURE_REGION_PATTERN = Pattern.compile("^[a-z0-9]{2,32}$");
    private static final Pattern SECRET_REDACT_PATTERN = Pattern.compile(
            "(?i)(Bearer\\s+\\S+|sk-[A-Za-z0-9_\\-]{8,}|Ocp-Apim-Subscription-Key[\"']?\\s*[:=]\\s*[\"']?\\S+|api[_-]?key[\"']?\\s*[:=]\\s*[\"']?\\S+)"
    );
    private static final Set<String> ALLOWED_AUDIO_MIME_TYPES = Set.of(
            "audio/mpeg",
            "audio/mp3",
            "audio/wav",
            "audio/x-wav",
            "audio/ogg",
            "audio/opus",
            "audio/flac",
            "audio/aac",
            "audio/mp4",
            "audio/webm"
    );

    private static final List<ReaderTtsVoiceOptionDto> SIDECAR_VOICES = List.of(
            new ReaderTtsVoiceOptionDto("matcha_zh_en", "极速中英 · Matcha", "zh-CN", "推荐 · 普通 CPU 零停顿"),
            new ReaderTtsVoiceOptionDto("zf_xiaoxiao", "晓晓 · Kokoro", "zh-CN", "温和叙事 · 女声（高精）"),
            new ReaderTtsVoiceOptionDto("zf_xiaobei", "晓北 · Kokoro", "zh-CN", "柔和亲切 · 女声（高精）"),
            new ReaderTtsVoiceOptionDto("zf_xiaoni", "晓妮 · Kokoro", "zh-CN", "清脆明快 · 女声（高精）"),
            new ReaderTtsVoiceOptionDto("zf_xiaoyi", "晓伊 · Kokoro", "zh-CN", "轻快灵动 · 女声（高精）"),
            new ReaderTtsVoiceOptionDto("zm_yunxi", "云希 · Kokoro", "zh-CN", "自然清朗 · 男声（高精）"),
            new ReaderTtsVoiceOptionDto("zm_yunjian", "云健 · Kokoro", "zh-CN", "沉稳有声书 · 男声（高精）"),
            new ReaderTtsVoiceOptionDto("zm_yunyang", "云扬 · Kokoro", "zh-CN", "专业播音 · 男声（高精）"),
            new ReaderTtsVoiceOptionDto("af_heart", "Heart · Kokoro", "en-US", "自然英文 · 女声（高精）"),
            new ReaderTtsVoiceOptionDto("am_adam", "Adam · Kokoro", "en-US", "沉稳英文 · 男声（高精）")
    );

    private static final List<ReaderTtsVoiceOptionDto> AZURE_VOICES = List.of(
            new ReaderTtsVoiceOptionDto("zh-CN-XiaoxiaoNeural", "晓晓 Neural", "zh-CN", "温暖叙事 · 女声"),
            new ReaderTtsVoiceOptionDto("zh-CN-YunxiNeural", "云希 Neural", "zh-CN", "自然清朗 · 男声"),
            new ReaderTtsVoiceOptionDto("zh-CN-YunjianNeural", "云健 Neural", "zh-CN", "沉稳有声书 · 男声"),
            new ReaderTtsVoiceOptionDto("zh-CN-XiaoyiNeural", "晓伊 Neural", "zh-CN", "轻快活泼 · 女声"),
            new ReaderTtsVoiceOptionDto("zh-CN-YunyangNeural", "云扬 Neural", "zh-CN", "新闻播音 · 男声"),
            new ReaderTtsVoiceOptionDto("zh-CN-XiaochenNeural", "晓辰 Neural", "zh-CN", "松弛对话 · 女声"),
            new ReaderTtsVoiceOptionDto("en-US-AvaMultilingualNeural", "Ava Multilingual", "en-US", "多语种 · 女声"),
            new ReaderTtsVoiceOptionDto("en-US-AndrewMultilingualNeural", "Andrew Multilingual", "en-US", "多语种 · 男声")
    );

    private static final List<ReaderTtsVoiceOptionDto> OPENAI_COMMON_VOICES = List.of(
            new ReaderTtsVoiceOptionDto("alloy", "Alloy", "multi", "均衡通用"),
            new ReaderTtsVoiceOptionDto("nova", "Nova", "multi", "温和女声"),
            new ReaderTtsVoiceOptionDto("shimmer", "Shimmer", "multi", "清亮女声"),
            new ReaderTtsVoiceOptionDto("echo", "Echo", "multi", "沉稳男声"),
            new ReaderTtsVoiceOptionDto("onyx", "Onyx", "multi", "低沉男声"),
            new ReaderTtsVoiceOptionDto("fable", "Fable", "multi", "故事叙事")
    );

    private final ReaderRuntimeConfigService configService;
    private final SafeUrlValidator safeUrlValidator;
    private final SpeechSynthesisGateway speechSynthesisGateway;
    private final HttpClient httpClient;
    private final boolean ownsHttpClient;

    private final Semaphore upstreamPermits = new Semaphore(MAX_CONCURRENT_UPSTREAM);
    private final ConcurrentHashMap<String, CompletableFuture<SynthesizedAudio>> inflight =
            new ConcurrentHashMap<>();
    private final Object cacheLock = new Object();
    private final LinkedHashMap<String, SynthesizedAudio> audioCache = new LinkedHashMap<>(64, 0.75f, true);
    private long cachedBytes = 0L;

    @Autowired
    public ReaderTtsSynthesisService(
            ReaderRuntimeConfigService configService,
            SafeUrlValidator safeUrlValidator,
            SpeechSynthesisGateway speechSynthesisGateway
    ) {
        this(
                configService,
                safeUrlValidator,
                speechSynthesisGateway,
                HttpClient.newBuilder()
                        .connectTimeout(CONNECT_TIMEOUT)
                        .followRedirects(HttpClient.Redirect.NEVER)
                        .build(),
                true
        );
    }

    ReaderTtsSynthesisService(
            ReaderRuntimeConfigService configService,
            SafeUrlValidator safeUrlValidator,
            SpeechSynthesisGateway speechSynthesisGateway,
            HttpClient httpClient
    ) {
        this(configService, safeUrlValidator, speechSynthesisGateway, httpClient, false);
    }

    private ReaderTtsSynthesisService(
            ReaderRuntimeConfigService configService,
            SafeUrlValidator safeUrlValidator,
            SpeechSynthesisGateway speechSynthesisGateway,
            HttpClient httpClient,
            boolean ownsHttpClient
    ) {
        this.configService = configService;
        this.safeUrlValidator = safeUrlValidator;
        this.speechSynthesisGateway = speechSynthesisGateway;
        this.httpClient = httpClient;
        this.ownsHttpClient = ownsHttpClient;
    }

    @PreDestroy
    void closeClient() {
        if (ownsHttpClient) {
            httpClient.close();
        }
    }

    /**
     * 已合成的音频字节载荷。
     */
    public record SynthesizedAudio(byte[] bytes, String contentType) {
    }

    private boolean isSidecarReady() {
        return configService.ttsSidecarEnabled()
                && !configService.ttsSidecarEndpoint().isBlank()
                && configService.ttsSidecarSecretConfigured();
    }

    private boolean isAzureReady() {
        return configService.ttsAzureEnabled()
                && !configService.ttsAzureRegion().isBlank()
                && !configService.ttsAzureApiKey().isBlank();
    }

    private boolean isOpenAiReady() {
        return configService.ttsOpenAiEnabled()
                && !configService.ttsOpenAiBaseUrl().isBlank();
    }

    /**
     * 查询面向阅读客户端的神经语音能力状态与全部已开放渠道清单（绝不透出内部地址或密钥）。
     *
     * <p>管理员在配置中心可同时启用多个独立渠道（本地侧车 / 微软 Azure / OpenAI 兼容），
     * 这里一次性返回全部已启用且配置就绪的渠道，交由读者在阅读器内按个人偏好自由切换。
     */
    public ReaderTtsConfigStatusDto getClientStatus() {
        List<ReaderTtsProviderOptionDto> providers = new ArrayList<>(3);
        if (isSidecarReady()) {
            String voice = configService.ttsSidecarVoice();
            String sidecarModel = voice.toLowerCase(Locale.ROOT).startsWith("matcha")
                    ? "matcha-zh-en"
                    : "kokoro";
            providers.add(new ReaderTtsProviderOptionDto(
                    "sidecar",
                    "本地离线",
                    sidecarModel,
                    voice,
                    SIDECAR_VOICES
            ));
        }
        if (isAzureReady()) {
            String voice = configService.ttsAzureVoice();
            providers.add(new ReaderTtsProviderOptionDto(
                    "azure",
                    "微软 Azure",
                    "azure-neural",
                    voice,
                    mergeWithDefaultVoice(AZURE_VOICES, voice)
            ));
        }
        if (isOpenAiReady()) {
            String voice = configService.ttsOpenAiVoice();
            providers.add(new ReaderTtsProviderOptionDto(
                    "openai",
                    "OpenAI 兼容",
                    configService.ttsOpenAiModel(),
                    voice,
                    mergeWithDefaultVoice(OPENAI_COMMON_VOICES, voice)
            ));
        }

        if (providers.isEmpty()) {
            return new ReaderTtsConfigStatusDto(false, "system", "", "", List.of(), List.of());
        }

        String preferredDefault = configService.ttsProvider();
        if ("system".equals(preferredDefault)) {
            // 管理员显式将默认推荐设为设备系统语音，但仍开放已启用的神经语音渠道供读者自选。
            return new ReaderTtsConfigStatusDto(true, "system", "", "", List.of(), providers);
        }

        ReaderTtsProviderOptionDto selectedDefault = providers.stream()
                .filter(p -> p.id().equals(preferredDefault))
                .findFirst()
                .orElse(providers.getFirst());

        return new ReaderTtsConfigStatusDto(
                true,
                selectedDefault.id(),
                selectedDefault.model(),
                selectedDefault.defaultVoice(),
                selectedDefault.voices(),
                providers
        );
    }

    /**
     * 按读者请求的渠道（或服务端默认推荐渠道）合成单句朗读音频（带热点句 LRU 缓存与单飞去重）。
     *
     * <p>服务端严格校验目标渠道已由管理员启用且配置就绪，严禁越权调用未开放渠道。
     */
    public SynthesizedAudio synthesize(ReaderTtsSynthesizeRequest request) {
        String requestedProvider = trimToNull(request.provider());
        String provider;
        if (requestedProvider != null) {
            provider = requestedProvider.toLowerCase(Locale.ROOT);
        } else {
            ReaderTtsConfigStatusDto status = getClientStatus();
            provider = status.provider();
        }
        if ("system".equals(provider)) {
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "神经语音朗读未启用");
        }
        String text = sanitizeText(request.text());
        double speed = normalizeSpeed(request.speed());

        return switch (provider) {
            case "sidecar" -> {
                if (!isSidecarReady()) {
                    throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "本地 AI 侧车离线语音渠道未启用或未就绪");
                }
                String endpoint = configService.ttsSidecarEndpoint();
                String voice = resolveVoice(request.voice(), configService.ttsSidecarVoice());
                String sidecarModel = voice.toLowerCase(Locale.ROOT).startsWith("matcha")
                        ? "matcha-zh-en"
                        : "kokoro";
                String cacheKey = buildCacheKey("sidecar|" + endpoint, sidecarModel, voice, speed, text);
                yield cachedOrSingleflight(cacheKey, () -> executeSidecarSynthesis(endpoint, voice, speed, text));
            }
            case "azure" -> {
                if (!isAzureReady()) {
                    throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "微软 Azure 语音渠道未启用或密钥未配置");
                }
                String region = validateAzureRegion(configService.ttsAzureRegion());
                String apiKey = validateApiKey(configService.ttsAzureApiKey());
                String voice = resolveVoice(request.voice(), configService.ttsAzureVoice());
                String cacheKey = buildCacheKey("azure|" + region, "azure-neural", voice, speed, text);
                yield cachedOrSingleflight(cacheKey, () -> executeAzureSynthesis(region, apiKey, voice, speed, text));
            }
            case "openai" -> {
                if (!isOpenAiReady()) {
                    throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "OpenAI 兼容语音渠道未启用或服务地址未配置");
                }
                String baseUrl = configService.ttsOpenAiBaseUrl();
                String model = resolveIdentifier(null, configService.ttsOpenAiModel(), "模型名称");
                String voice = resolveVoice(request.voice(), configService.ttsOpenAiVoice());
                String apiKey = validateApiKey(configService.ttsOpenAiApiKey());
                String cacheKey = buildCacheKey("openai|" + baseUrl, model, voice, speed, text);
                yield cachedOrSingleflight(cacheKey, () -> executeOpenAiSynthesis(baseUrl, apiKey, model, voice, speed, text));
            }
            default -> throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的神经语音渠道: " + provider);
        };
    }

    /**
     * 超级管理员试听测试：允许使用草稿参数对任意提供方验证连通性与音色，不写入缓存。
     */
    public SynthesizedAudio synthesizeTest(ReaderTtsTestRequest request) {
        String text = (request == null || request.text() == null || request.text().isBlank())
                ? DEFAULT_TEST_TEXT
                : sanitizeText(request.text());
        String draftProvider = request == null ? null : trimToNull(request.provider());
        String provider = draftProvider != null
                ? draftProvider.toLowerCase(Locale.ROOT)
                : configService.ttsProvider();
        if ("system".equals(provider)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "请先选择需要试听的神经语音提供方（本地侧车 / Azure / OpenAI 兼容）");
        }
        double speed = normalizeSpeed(request == null ? null : request.speed());
        return switch (provider) {
            case "sidecar" -> {
                String endpoint = configService.ttsSidecarEndpoint();
                if (endpoint.isBlank() || !configService.ttsSidecarSecretConfigured()) {
                    throw new BusinessException(ErrorCode.BAD_REQUEST, "本地 AI 侧车地址或密钥未配置");
                }
                String voice = resolveVoice(request == null ? null : request.voice(), configService.ttsSidecarVoice());
                yield executeSidecarSynthesis(endpoint, voice, speed, text);
            }
            case "azure" -> {
                String draftRegion = request == null ? null : trimToNull(request.azureRegion());
                String savedRegion = configService.ttsAzureRegion();
                String region = validateAzureRegion(draftRegion != null ? draftRegion : savedRegion);
                String draftKey = request == null ? null : trimToNull(request.apiKey());
                boolean sameRegionAsSaved = draftRegion == null || region.equalsIgnoreCase(savedRegion);
                String apiKey = validateApiKey(
                        draftKey != null ? draftKey : (sameRegionAsSaved ? configService.ttsAzureApiKey() : "")
                );
                if (apiKey.isBlank()) {
                    throw new BusinessException(ErrorCode.BAD_REQUEST, "请先填写微软 Azure Speech 订阅密钥");
                }
                String voice = resolveVoice(request == null ? null : request.voice(), configService.ttsAzureVoice());
                yield executeAzureSynthesis(region, apiKey, voice, speed, text);
            }
            case "openai" -> {
                String draftBaseUrl = request == null ? null : trimToNull(request.baseUrl());
                String savedBaseUrl = configService.ttsOpenAiBaseUrl();
                String baseUrl = draftBaseUrl != null ? draftBaseUrl : savedBaseUrl;
                if (baseUrl.isBlank()) {
                    throw new BusinessException(ErrorCode.BAD_REQUEST, "请先填写 TTS 服务基础地址");
                }
                String draftKey = request == null ? null : trimToNull(request.apiKey());
                boolean sameEndpointAsSaved = draftBaseUrl == null || isSameNormalizedEndpoint(draftBaseUrl, savedBaseUrl);
                String apiKey = validateApiKey(
                        draftKey != null ? draftKey : (sameEndpointAsSaved ? configService.ttsOpenAiApiKey() : "")
                );
                String model = resolveIdentifier(
                        request == null ? null : request.model(),
                        configService.ttsOpenAiModel(),
                        "模型名称"
                );
                String voice = resolveVoice(request == null ? null : request.voice(), configService.ttsOpenAiVoice());
                yield executeOpenAiSynthesis(baseUrl, apiKey, model, voice, speed, text);
            }
            default -> throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的神经语音提供方: " + provider);
        };
    }

    public String resolveAuditedProvider(ReaderTtsTestRequest request) {
        if (request != null && trimToNull(request.provider()) != null) {
            return request.provider().trim().toLowerCase(Locale.ROOT);
        }
        return configService.ttsProvider();
    }

    /**
     * 解析目标端点用于审计日志（仅返回规范化主机名，不透出路径查询或凭据）。
     */
    public String resolveAuditedHost(ReaderTtsTestRequest request) {
        String provider = resolveAuditedProvider(request);
        try {
            String host = switch (provider) {
                case "sidecar" -> URI.create(configService.ttsSidecarEndpoint()).getHost();
                case "azure" -> {
                    String region = request != null && trimToNull(request.azureRegion()) != null
                            ? request.azureRegion().trim().toLowerCase(Locale.ROOT)
                            : configService.ttsAzureRegion();
                    yield validateAzureRegion(region) + ".tts.speech.microsoft.com";
                }
                default -> {
                    String candidate = request == null ? null : trimToNull(request.baseUrl());
                    String effective = candidate != null ? candidate : configService.ttsOpenAiBaseUrl();
                    yield (effective == null || effective.isBlank())
                            ? ""
                            : resolveSpeechEndpoint(effective).getHost();
                }
            };
            return host == null ? "" : host;
        } catch (RuntimeException ignored) {
            return "";
        }
    }

    /**
     * 归一化 OpenAI 兼容语音合成接口地址。
     *
     * <p>允许填写根地址（{@code http://127.0.0.1:8880}）、{@code /v1} 前缀或完整 {@code /v1/audio/speech} 路径，
     * 严禁携带查询串、片段标识、userinfo 或 {@code ..} 路径穿越段，阻断草稿测试端点被滥用为任意路径 POST 跳板。
     */
    static URI resolveSpeechEndpoint(String configuredBaseUrl) {
        if (configuredBaseUrl == null || configuredBaseUrl.isBlank()) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "请先填写 TTS 服务基础地址");
        }
        String trimmed = configuredBaseUrl.trim();
        if (trimmed.indexOf('\\') >= 0 || trimmed.indexOf('?') >= 0 || trimmed.indexOf('#') >= 0) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "TTS 服务基础地址不能包含查询参数、片段或反斜杠");
        }
        for (int i = 0; i < trimmed.length(); i++) {
            if (Character.isISOControl(trimmed.charAt(i))) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "TTS 服务基础地址包含非法控制字符");
            }
        }
        URI base = OutboundEndpointRules.parseConfiguredBaseUrl(trimmed);
        if (base.getRawQuery() != null || base.getRawFragment() != null || base.getRawUserInfo() != null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "TTS 服务基础地址不能包含凭据、查询参数或片段");
        }
        String rawPath = base.getRawPath() == null ? "" : base.getRawPath();
        if (rawPath.contains("..") || rawPath.toLowerCase(Locale.ROOT).contains("%2e")) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "TTS 服务基础地址包含非法路径穿越段");
        }
        String cleanPath = rawPath;
        while (cleanPath.endsWith("/")) {
            cleanPath = cleanPath.substring(0, cleanPath.length() - 1);
        }
        String lowerPath = cleanPath.toLowerCase(Locale.ROOT);
        String targetPath;
        if (lowerPath.endsWith("/audio/speech")) {
            targetPath = cleanPath;
        } else if (lowerPath.endsWith("/v1")) {
            targetPath = cleanPath + "/audio/speech";
        } else {
            targetPath = cleanPath + "/v1/audio/speech";
        }
        String scheme = base.getScheme().toLowerCase(Locale.ROOT);
        String host = base.getHost().toLowerCase(Locale.ROOT);
        int port = base.getPort();
        String authority = port > 0 ? host + ":" + port : host;
        return URI.create(scheme + "://" + authority + targetPath);
    }

    /**
     * 构造严格 XML 转义后的 Azure Speech SSML 载荷。
     */
    static String buildAzureSsml(String voice, double speed, String text) {
        String lang = inferVoiceLanguage(voice);
        long ratePct = Math.round((speed - 1.0) * 100.0);
        String rateAttr = ratePct == 0 ? "0%" : (ratePct > 0 ? "+" + ratePct + "%" : ratePct + "%");
        return "<speak version='1.0' xml:lang='" + xmlEscape(lang) + "'>"
                + "<voice name='" + xmlEscape(voice) + "'>"
                + "<prosody rate='" + rateAttr + "'>"
                + xmlEscape(text)
                + "</prosody></voice></speak>";
    }

    private static String inferVoiceLanguage(String voice) {
        if (voice != null) {
            String[] parts = voice.split("-");
            if (parts.length >= 2
                    && isAsciiLetters(parts[0], 2, 3)
                    && isAsciiLetters(parts[1], 2, 2)) {
                return parts[0].toLowerCase(Locale.ROOT) + "-" + parts[1].toUpperCase(Locale.ROOT);
            }
        }
        return "zh-CN";
    }

    private static boolean isAsciiLetters(String value, int minLen, int maxLen) {
        if (value == null || value.length() < minLen || value.length() > maxLen) {
            return false;
        }
        for (int i = 0; i < value.length(); i++) {
            char ch = value.charAt(i);
            if (!((ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z'))) {
                return false;
            }
        }
        return true;
    }

    private static String xmlEscape(String raw) {
        StringBuilder sb = new StringBuilder(raw.length() + 16);
        for (int i = 0; i < raw.length(); ) {
            int cp = raw.codePointAt(i);
            int charCount = Character.charCount(cp);
            i += charCount;
            switch (cp) {
                case '&' -> sb.append("&amp;");
                case '<' -> sb.append("&lt;");
                case '>' -> sb.append("&gt;");
                case '"' -> sb.append("&quot;");
                case '\'' -> sb.append("&apos;");
                default -> {
                    // 仅保留 XML 1.0 合法字符并剔除 0x7F、孤立代理项与非字符（0xFFFE/0xFFFF）。
                    boolean legalXml = cp == 0x9 || cp == 0xA || cp == 0xD
                            || (cp >= 0x20 && cp <= 0xD7FF && cp != 0x7F)
                            || (cp >= 0xE000 && cp <= 0xFFFD)
                            || (cp >= 0x10000 && cp <= 0x10FFFF);
                    if (legalXml) {
                        sb.appendCodePoint(cp);
                    }
                }
            }
        }
        return sb.toString();
    }

    private static String validateAzureRegion(String rawRegion) {
        if (rawRegion == null || rawRegion.isBlank()) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "请先填写 Azure Speech 区域编码（例如 eastasia）");
        }
        String normalized = rawRegion.trim().toLowerCase(Locale.ROOT);
        if (!AZURE_REGION_PATTERN.matcher(normalized).matches()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "Azure 区域编码格式无效，仅允许小写字母与数字（如 eastasia）");
        }
        return normalized;
    }

    private SynthesizedAudio cachedOrSingleflight(String cacheKey, java.util.function.Supplier<SynthesizedAudio> loader) {
        SynthesizedAudio hit = getCached(cacheKey);
        if (hit != null) {
            return hit;
        }
        CompletableFuture<SynthesizedAudio> ownFuture = new CompletableFuture<>();
        CompletableFuture<SynthesizedAudio> existing = inflight.putIfAbsent(cacheKey, ownFuture);
        if (existing != null) {
            return awaitInflight(existing);
        }
        try {
            SynthesizedAudio synthesized = loader.get();
            putCached(cacheKey, synthesized);
            ownFuture.complete(synthesized);
            return synthesized;
        } catch (Throwable throwable) {
            ownFuture.completeExceptionally(throwable);
            throw throwable;
        } finally {
            inflight.remove(cacheKey, ownFuture);
        }
    }

    private SynthesizedAudio executeSidecarSynthesis(String endpoint, String voice, double speed, String text) {
        acquirePermit();
        try {
            SynthesizedSpeech speech = speechSynthesisGateway.synthesizeSpeech(
                    text,
                    voice,
                    speed,
                    endpoint,
                    SIDECAR_TIMEOUT_SECONDS
            );
            if (speech == null || speech.bytes() == null || speech.bytes().length < 44) {
                throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "本地 AI 侧车未返回有效音频数据");
            }
            String rawContentType = speech.contentType() == null
                    ? ""
                    : speech.contentType().split(";")[0].trim().toLowerCase(Locale.ROOT);
            String validatedMime = resolveValidatedAudioMimeType(rawContentType, speech.bytes(), "vision-sidecar");
            return new SynthesizedAudio(speech.bytes(), validatedMime);
        } catch (BusinessException exception) {
            throw exception;
        } catch (RuntimeException exception) {
            log.warn("本地 AI 侧车离线语音合成失败: voice={}, err={}", voice, exception.getMessage());
            String msg = exception.getMessage() != null && exception.getMessage().contains("模型尚未准备就绪")
                    ? "本地离线语音模型尚未下载，请先运行侧车模型准备脚本"
                    : "本地 AI 侧车离线语音服务不可用，请确认 vision-sidecar 已升级并启动";
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, msg);
        } finally {
            upstreamPermits.release();
        }
    }

    private SynthesizedAudio executeAzureSynthesis(
            String region,
            String apiKey,
            String voice,
            double speed,
            String text
    ) {
        URI target = URI.create("https://" + region + ".tts.speech.microsoft.com/cognitiveservices/v1");
        URI validated = OutboundEndpointRules.requirePublicEndpoint(target, safeUrlValidator);
        String ssml = buildAzureSsml(voice, speed, text);

        HttpRequest request = HttpRequest.newBuilder(validated)
                .timeout(REQUEST_TIMEOUT)
                .header("Ocp-Apim-Subscription-Key", apiKey)
                .header("Content-Type", "application/ssml+xml; charset=utf-8")
                .header("X-Microsoft-OutputFormat", AZURE_OUTPUT_FORMAT)
                .header("User-Agent", USER_AGENT)
                .POST(HttpRequest.BodyPublishers.ofString(ssml, StandardCharsets.UTF_8))
                .build();
        return sendHttpAudioRequest(request, validated, voice, text.length());
    }

    private SynthesizedAudio executeOpenAiSynthesis(
            String baseUrl,
            String apiKey,
            String model,
            String voice,
            double speed,
            String text
    ) {
        URI target = resolveSpeechEndpoint(baseUrl);
        URI validated = OutboundEndpointRules.requireConfiguredEndpoint(baseUrl, target, safeUrlValidator);

        Map<String, Object> bodyMap = new LinkedHashMap<>();
        bodyMap.put("model", model);
        bodyMap.put("input", text);
        bodyMap.put("voice", voice);
        bodyMap.put("response_format", "mp3");
        bodyMap.put("speed", speed);
        String jsonBody = JsonSupport.toJson(bodyMap);

        HttpRequest.Builder reqBuilder = HttpRequest.newBuilder(validated)
                .timeout(REQUEST_TIMEOUT)
                .header("Content-Type", "application/json; charset=UTF-8")
                .header("Accept", "audio/mpeg, audio/*;q=0.9, application/octet-stream;q=0.5")
                .header("User-Agent", USER_AGENT)
                .POST(HttpRequest.BodyPublishers.ofString(jsonBody, StandardCharsets.UTF_8));
        if (apiKey != null && !apiKey.isBlank()) {
            reqBuilder.header("Authorization", "Bearer " + apiKey);
        }
        return sendHttpAudioRequest(reqBuilder.build(), validated, voice, text.length());
    }

    private SynthesizedAudio sendHttpAudioRequest(
            HttpRequest request,
            URI validated,
            String voice,
            int textChars
    ) {
        acquirePermit();
        long startedAt = System.nanoTime();
        try {
            HttpResponse<InputStream> response = httpClient.send(
                    request,
                    HttpResponse.BodyHandlers.ofInputStream()
            );
            try (InputStream body = response.body()) {
                int status = response.statusCode();
                if (status < 200 || status >= 300) {
                    String errSnippet = readErrorSnippet(body);
                    log.warn("神经语音合成上游返回非 2xx: status={}, host={}, voice={}, chars={}, snippet={}",
                            status, validated.getHost(), voice, textChars, errSnippet);
                    throw new BusinessException(
                            ErrorCode.DEPENDENCY_UNAVAILABLE,
                            "语音合成服务返回异常状态（HTTP " + status + "）"
                    );
                }
                byte[] audioBytes = BoundedHttpResponses.readBytes(body, MAX_AUDIO_BYTES);
                if (audioBytes.length < 64) {
                    log.warn("神经语音合成上游返回空音频: host={}, bytes={}", validated.getHost(), audioBytes.length);
                    throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "语音合成服务未返回有效音频数据");
                }
                String rawContentType = response.headers()
                        .firstValue("Content-Type")
                        .map(value -> value.split(";")[0].trim().toLowerCase(Locale.ROOT))
                        .orElse("");
                String contentType = resolveValidatedAudioMimeType(rawContentType, audioBytes, validated.getHost());
                long elapsedMs = (System.nanoTime() - startedAt) / 1_000_000L;
                log.debug("神经语音合成完成: host={}, voice={}, chars={}, bytes={}, elapsedMs={}",
                        validated.getHost(), voice, textChars, audioBytes.length, elapsedMs);
                return new SynthesizedAudio(audioBytes, contentType);
            }
        } catch (BusinessException exception) {
            throw exception;
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "语音合成请求被中断");
        } catch (IOException exception) {
            log.warn("神经语音合成请求失败: host={}, err={}", validated.getHost(), exception.getMessage());
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "无法连接语音合成服务，请检查服务地址与网络");
        } finally {
            upstreamPermits.release();
        }
    }

    private void acquirePermit() {
        boolean acquired;
        try {
            acquired = upstreamPermits.tryAcquire(5, TimeUnit.SECONDS);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "语音合成请求被中断");
        }
        if (!acquired) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "语音合成服务繁忙，请稍后再试");
        }
    }

    private static List<ReaderTtsVoiceOptionDto> mergeWithDefaultVoice(
            List<ReaderTtsVoiceOptionDto> curated,
            String defaultVoice
    ) {
        if (defaultVoice == null || defaultVoice.isBlank()) {
            return curated;
        }
        boolean exists = curated.stream().anyMatch(v -> v.id().equals(defaultVoice));
        if (exists) {
            return curated;
        }
        List<ReaderTtsVoiceOptionDto> combined = new ArrayList<>(curated.size() + 1);
        combined.add(new ReaderTtsVoiceOptionDto(defaultVoice, defaultVoice, "custom", "服务端默认音色"));
        combined.addAll(curated);
        return List.copyOf(combined);
    }

    private static boolean isSameNormalizedEndpoint(String draftBaseUrl, String savedBaseUrl) {
        if (savedBaseUrl == null || savedBaseUrl.isBlank()) {
            return false;
        }
        try {
            URI draft = resolveSpeechEndpoint(draftBaseUrl);
            URI saved = resolveSpeechEndpoint(savedBaseUrl);
            return canonicalEndpointKey(draft).equals(canonicalEndpointKey(saved));
        } catch (RuntimeException ignored) {
            return false;
        }
    }

    private static String canonicalEndpointKey(URI uri) {
        String scheme = uri.getScheme().toLowerCase(Locale.ROOT);
        String host = uri.getHost().toLowerCase(Locale.ROOT);
        int port = uri.getPort();
        if (port < 0) {
            port = "https".equals(scheme) ? 443 : 80;
        }
        return scheme + "://" + host + ":" + port + uri.getRawPath();
    }

    private SynthesizedAudio awaitInflight(CompletableFuture<SynthesizedAudio> future) {
        try {
            return future.get(SIDECAR_TIMEOUT_SECONDS + 5L, TimeUnit.SECONDS);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "语音合成请求被中断");
        } catch (TimeoutException exception) {
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "语音合成请求超时，请稍后再试");
        } catch (ExecutionException exception) {
            if (exception.getCause() instanceof BusinessException businessException) {
                throw businessException;
            }
            if (exception.getCause() instanceof RuntimeException runtimeException) {
                throw runtimeException;
            }
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "语音合成服务暂时不可用");
        }
    }

    private static String resolveValidatedAudioMimeType(String rawContentType, byte[] payload, String host) {
        String detected = detectAudioMimeType(payload);
        if (ALLOWED_AUDIO_MIME_TYPES.contains(rawContentType)) {
            if (looksLikeTextErrorPayload(payload)) {
                log.warn("神经语音合成上游声明音频类型但正文为文本错误页: host={}, contentType={}", host, rawContentType);
                throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "语音合成服务返回了非音频响应");
            }
            return "audio/mp3".equals(rawContentType) ? "audio/mpeg" : rawContentType;
        }
        if (rawContentType.isEmpty() || "application/octet-stream".equals(rawContentType)) {
            if (detected != null) {
                return detected;
            }
            log.warn("神经语音合成上游返回未知二进制非音频数据: host={}, contentType={}", host, rawContentType);
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "语音合成服务返回了非音频响应");
        }
        log.warn("神经语音合成上游返回非法内容类型: host={}, contentType={}", host, rawContentType);
        throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "语音合成服务返回了非音频响应");
    }

    private static boolean looksLikeTextErrorPayload(byte[] payload) {
        int i = 0;
        while (i < payload.length && i < 32 && Character.isWhitespace(payload[i] & 0xFF)) {
            i++;
        }
        if (i >= payload.length) {
            return true;
        }
        int first = payload[i] & 0xFF;
        return first == '{' || first == '[' || first == '<';
    }

    static String detectAudioMimeType(byte[] b) {
        if (b == null || b.length < 4 || looksLikeTextErrorPayload(b)) {
            return null;
        }
        if (b[0] == 'I' && b[1] == 'D' && b[2] == '3') {
            return "audio/mpeg";
        }
        if ((b[0] & 0xFF) == 0xFF && (b[1] & 0xE0) == 0xE0) {
            return "audio/mpeg";
        }
        if (b.length >= 12
                && b[0] == 'R' && b[1] == 'I' && b[2] == 'F' && b[3] == 'F'
                && b[8] == 'W' && b[9] == 'A' && b[10] == 'V' && b[11] == 'E') {
            return "audio/wav";
        }
        if (b[0] == 'O' && b[1] == 'g' && b[2] == 'g' && b[3] == 'S') {
            return "audio/ogg";
        }
        if (b[0] == 'f' && b[1] == 'L' && b[2] == 'a' && b[3] == 'C') {
            return "audio/flac";
        }
        return null;
    }

    private static String validateApiKey(String rawApiKey) {
        if (rawApiKey == null || rawApiKey.isBlank()) {
            return "";
        }
        String trimmed = rawApiKey.trim();
        if (trimmed.length() > 512) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "鉴权密钥长度超出限制");
        }
        for (int i = 0; i < trimmed.length(); i++) {
            char ch = trimmed.charAt(i);
            if (ch < 0x20 || ch >= 0x7F) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "鉴权密钥包含非法字符");
            }
        }
        return trimmed;
    }

    private static String sanitizeText(String raw) {
        if (raw == null || raw.trim().isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "待朗读文本不能为空");
        }
        String trimmed = raw.trim();
        if (trimmed.length() > 1200) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "单次语音合成文本不能超过 1200 字符");
        }
        return trimmed;
    }

    private static double normalizeSpeed(Double rawSpeed) {
        if (rawSpeed == null || !Double.isFinite(rawSpeed)) {
            return 1.0;
        }
        double clamped = Math.max(0.5, Math.min(2.0, rawSpeed));
        return Math.round(clamped * 100.0) / 100.0;
    }

    private static String resolveVoice(String override, String fallback) {
        return resolveIdentifier(override, fallback, "音色名称");
    }

    private static String resolveIdentifier(String override, String fallback, String label) {
        String candidate = trimToNull(override);
        String resolved = candidate != null ? candidate : trimToNull(fallback);
        if (resolved == null) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, label + "不能为空");
        }
        if (!SAFE_IDENTIFIER.matcher(resolved).matches()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, label + "包含非法字符");
        }
        return resolved;
    }

    private static String trimToNull(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private static String readErrorSnippet(InputStream body) {
        try {
            String text = BoundedHttpResponses.readUtf8(body, 2048);
            StringBuilder cleaned = new StringBuilder(Math.min(text.length(), 256));
            for (int i = 0; i < text.length(); i++) {
                char ch = text.charAt(i);
                cleaned.append(Character.isISOControl(ch) ? ' ' : ch);
            }
            String redacted = SECRET_REDACT_PATTERN.matcher(cleaned.toString().trim()).replaceAll("[REDACTED]");
            return redacted.length() > 180 ? redacted.substring(0, 180) + "..." : redacted;
        } catch (IOException ignored) {
            return "";
        }
    }

    private static String buildCacheKey(String providerScope, String model, String voice, double speed, String text) {
        String raw = providerScope + "\n" + model + "\n" + voice + "\n" + speed + "\n" + text;
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(raw.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest);
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 unavailable", exception);
        }
    }

    private SynthesizedAudio getCached(String key) {
        synchronized (cacheLock) {
            return audioCache.get(key);
        }
    }

    private void putCached(String key, SynthesizedAudio audio) {
        if (audio.bytes().length > 2 * 1024 * 1024) {
            return;
        }
        synchronized (cacheLock) {
            SynthesizedAudio previous = audioCache.put(key, audio);
            if (previous != null) {
                cachedBytes -= previous.bytes().length;
            }
            cachedBytes += audio.bytes().length;
            Iterator<Map.Entry<String, SynthesizedAudio>> it = audioCache.entrySet().iterator();
            while ((audioCache.size() > MAX_CACHE_ENTRIES || cachedBytes > MAX_CACHE_TOTAL_BYTES) && it.hasNext()) {
                Map.Entry<String, SynthesizedAudio> eldest = it.next();
                cachedBytes -= eldest.getValue().bytes().length;
                it.remove();
            }
        }
    }
}
