package com.omninest.modules.reader.service;

import com.omninest.common.config.AiSidecarProperties;
import com.omninest.common.config.BaseRuntimeConfigService;
import com.omninest.common.config.ConfigValueProvider;
import com.omninest.common.config.LegacyDeploymentConfigResolver;
import com.omninest.common.config.RuntimeConfigCache;
import java.util.Locale;
import java.util.Optional;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * 阅读模块运行时配置服务。
 *
 * <p>自动导入、本地简介兜底提取与多源在线刮削开关均由配置中心热更新控制，
 * 旧键只用于迁移观察期兼容读取。
 */
@Service
public class ReaderRuntimeConfigService extends BaseRuntimeConfigService {

    public static final String AUTO_IMPORT_ENABLED = "reader.import.enabled";
    public static final String EXTRACT_INTRO_CHAPTER = "reader.local-metadata.extract-intro-chapter";
    public static final String SCRAPE_ENABLED = "reader.scrape.enabled";
    public static final String SCRAPE_AUTO_ON_IMPORT = "reader.scrape.auto-on-import";
    public static final String SCRAPE_PROXY_URL = "reader.scrape.proxy-url";
    public static final String BANGUMI_ENABLED = "reader.scrape.bangumi.enabled";
    public static final String BANGUMI_URL = "reader.scrape.bangumi.url";
    public static final String GOOGLE_BOOKS_ENABLED = "reader.scrape.google-books.enabled";
    public static final String GOOGLE_BOOKS_URL = "reader.scrape.google-books.url";
    public static final String GOOGLE_BOOKS_API_KEY = "reader.scrape.google-books.api-key";
    public static final String OPEN_LIBRARY_ENABLED = "reader.scrape.open-library.enabled";
    public static final String OPEN_LIBRARY_URL = "reader.scrape.open-library.url";
    public static final String CUSTOM_BASE_URL = "reader.scrape.custom.base-url";
    public static final String CUSTOM_API_KEY = "reader.scrape.custom.api-key";
    public static final String OPDS_ENABLED = "reader.opds.enabled";
    public static final String OPDS_PAGE_SIZE = "reader.opds.page-size";
    public static final String TTS_PROVIDER = "reader.tts.provider";
    public static final String TTS_SIDECAR_ENABLED = "reader.tts.sidecar.enabled";
    public static final String TTS_SIDECAR_VOICE = "reader.tts.sidecar.voice";
    public static final String TTS_AZURE_ENABLED = "reader.tts.azure.enabled";
    public static final String TTS_AZURE_REGION = "reader.tts.azure.region";
    public static final String TTS_AZURE_API_KEY = "reader.tts.azure.api-key";
    public static final String TTS_AZURE_VOICE = "reader.tts.azure.voice";
    public static final String TTS_OPENAI_ENABLED = "reader.tts.openai.enabled";
    public static final String TTS_OPENAI_BASE_URL = "reader.tts.openai.base-url";
    public static final String TTS_OPENAI_API_KEY = "reader.tts.openai.api-key";
    public static final String TTS_OPENAI_MODEL = "reader.tts.openai.model";
    public static final String TTS_OPENAI_VOICE = "reader.tts.openai.voice";

    public static final String DEFAULT_TTS_PROVIDER = "system";
    public static final String DEFAULT_TTS_SIDECAR_VOICE = "matcha_zh_en";
    public static final String DEFAULT_TTS_AZURE_REGION = "eastasia";
    public static final String DEFAULT_TTS_AZURE_VOICE = "zh-CN-XiaoxiaoNeural";
    public static final String DEFAULT_TTS_OPENAI_MODEL = "tts-1";
    public static final String DEFAULT_TTS_OPENAI_VOICE = "zh-CN-XiaoxiaoNeural";

    public static final String DEFAULT_BANGUMI_URL = "https://api.bgm.tv";
    public static final String DEFAULT_GOOGLE_BOOKS_URL = "https://www.googleapis.com/books/v1";
    public static final String DEFAULT_OPEN_LIBRARY_URL = "https://openlibrary.org";

    private final AiSidecarProperties sidecarProperties;
    private final LegacyDeploymentConfigResolver legacyDeploymentConfigResolver;

    @Autowired
    public ReaderRuntimeConfigService(
            ConfigValueProvider configValueProvider,
            RuntimeConfigCache runtimeConfigCache,
            AiSidecarProperties sidecarProperties,
            LegacyDeploymentConfigResolver legacyDeploymentConfigResolver
    ) {
        super(configValueProvider, runtimeConfigCache);
        this.sidecarProperties = sidecarProperties;
        this.legacyDeploymentConfigResolver = legacyDeploymentConfigResolver;
    }

    public ReaderRuntimeConfigService(
            ConfigValueProvider configValueProvider,
            RuntimeConfigCache runtimeConfigCache
    ) {
        this(configValueProvider, runtimeConfigCache, null, null);
    }

    public boolean autoImportEnabled() {
        return cachedConfigValue(AUTO_IMPORT_ENABLED)
                .or(() -> cachedConfigValue("reader.auto-import.enabled"))
                .map(value -> parseBoolean(value, true))
                .orElse(true);
    }

    public boolean extractIntroChapterEnabled() {
        return cachedConfigValue(EXTRACT_INTRO_CHAPTER)
                .map(value -> parseBoolean(value, true))
                .orElse(true);
    }

    public boolean scrapeEnabled() {
        return cachedConfigValue(SCRAPE_ENABLED)
                .map(value -> parseBoolean(value, false))
                .orElse(false);
    }

    public boolean scrapeAutoOnImport() {
        return cachedConfigValue(SCRAPE_AUTO_ON_IMPORT)
                .map(value -> parseBoolean(value, false))
                .orElse(false);
    }

    public String scrapeProxyUrl() {
        return cachedConfigValue(SCRAPE_PROXY_URL)
                .map(String::trim)
                .orElse("");
    }

    public boolean bangumiEnabled() {
        return cachedConfigValue(BANGUMI_ENABLED)
                .map(value -> parseBoolean(value, true))
                .orElse(true);
    }

    public String bangumiUrl() {
        return cachedConfigValue(BANGUMI_URL)
                .map(String::trim)
                .filter(value -> !value.isEmpty())
                .orElse(DEFAULT_BANGUMI_URL);
    }

    public boolean googleBooksEnabled() {
        return cachedConfigValue(GOOGLE_BOOKS_ENABLED)
                .map(value -> parseBoolean(value, false))
                .orElse(false);
    }

    public String googleBooksUrl() {
        return cachedConfigValue(GOOGLE_BOOKS_URL)
                .map(String::trim)
                .filter(value -> !value.isEmpty())
                .orElse(DEFAULT_GOOGLE_BOOKS_URL);
    }

    public String googleBooksApiKey() {
        return cachedConfigValue(GOOGLE_BOOKS_API_KEY)
                .map(String::trim)
                .orElse("");
    }

    public boolean openLibraryEnabled() {
        return cachedConfigValue(OPEN_LIBRARY_ENABLED)
                .map(value -> parseBoolean(value, false))
                .orElse(false);
    }

    public String openLibraryUrl() {
        return cachedConfigValue(OPEN_LIBRARY_URL)
                .map(String::trim)
                .filter(value -> !value.isEmpty())
                .orElse(DEFAULT_OPEN_LIBRARY_URL);
    }

    public String customBaseUrl() {
        return cachedConfigValue(CUSTOM_BASE_URL)
                .map(String::trim)
                .orElse("");
    }

    public String customApiKey() {
        return cachedConfigValue(CUSTOM_API_KEY)
                .map(String::trim)
                .orElse("");
    }

    public boolean opdsEnabled() {
        return cachedConfigValue(OPDS_ENABLED)
                .map(value -> parseBoolean(value, false))
                .orElse(false);
    }

    public int opdsPageSize() {
        return cachedConfigValue(OPDS_PAGE_SIZE)
                .map(value -> {
                    try {
                        int parsed = Integer.parseInt(value.trim());
                        return Math.max(10, Math.min(200, parsed));
                    } catch (NumberFormatException ignored) {
                        return 50;
                    }
                })
                .orElse(50);
    }

    /**
     * 解析当前生效的阅读器语音提供方（{@code system} / {@code sidecar} / {@code azure} / {@code openai}）。
     *
     * <p>显式配置 {@code reader.tts.provider=system} 时严格停用服务端神经语音；仅当该键尚未配置或为空时，
     * 才按旧版 {@code reader.tts.openai.enabled=true} + 非空地址平滑回退到 {@code openai}。
     */
    public String ttsProvider() {
        Optional<String> configured = cachedConfigValue(TTS_PROVIDER)
                .map(v -> v.trim().toLowerCase(Locale.ROOT))
                .filter(v -> !v.isEmpty());
        if (configured.isPresent()) {
            String raw = configured.get();
            if ("system".equals(raw) || "sidecar".equals(raw) || "azure".equals(raw) || "openai".equals(raw)) {
                return raw;
            }
            return DEFAULT_TTS_PROVIDER;
        }
        if (ttsOpenAiEnabled() && !ttsOpenAiBaseUrl().isBlank()) {
            return "openai";
        }
        return DEFAULT_TTS_PROVIDER;
    }

    public boolean ttsSidecarEnabled() {
        return cachedConfigValue(TTS_SIDECAR_ENABLED)
                .map(v -> Boolean.parseBoolean(v.trim()))
                .orElseGet(() -> "sidecar".equals(ttsProvider()));
    }

    public boolean ttsAzureEnabled() {
        return cachedConfigValue(TTS_AZURE_ENABLED)
                .map(v -> Boolean.parseBoolean(v.trim()))
                .orElseGet(() -> "azure".equals(ttsProvider()));
    }

    /** 复用本地 AI 侧车配置端点（与照片分析侧车同源，零重复配置）。 */
    public String ttsSidecarEndpoint() {
        return nonDefaultConfigValue("photo.ai.url", "http://localhost:8090")
                .or(() -> nonDefaultConfigValue("photo.ai.endpoint", "http://localhost:8090"))
                .orElseGet(() -> {
                    String propEndpoint = sidecarProperties == null ? null : sidecarProperties.getEndpoint();
                    if (legacyDeploymentConfigResolver != null) {
                        return legacyDeploymentConfigResolver.stringValue(
                                "OMNINEST_PHOTO_AI_ENDPOINT",
                                "photo.ai.url",
                                propEndpoint,
                                "http://localhost:8090"
                        );
                    }
                    return propEndpoint == null || propEndpoint.isBlank() ? "http://localhost:8090" : propEndpoint;
                });
    }

    public boolean ttsSidecarSecretConfigured() {
        return sidecarProperties != null
                && sidecarProperties.getSecret() != null
                && !sidecarProperties.getSecret().isBlank();
    }

    public String ttsSidecarVoice() {
        return cachedConfigValue(TTS_SIDECAR_VOICE)
                .map(String::trim)
                .filter(value -> !value.isEmpty())
                .orElse(DEFAULT_TTS_SIDECAR_VOICE);
    }

    public String ttsAzureRegion() {
        return cachedConfigValue(TTS_AZURE_REGION)
                .map(v -> v.trim().toLowerCase(Locale.ROOT))
                .filter(value -> !value.isEmpty())
                .orElse(DEFAULT_TTS_AZURE_REGION);
    }

    public String ttsAzureApiKey() {
        return cachedConfigValue(TTS_AZURE_API_KEY)
                .map(String::trim)
                .orElse("");
    }

    public String ttsAzureVoice() {
        return cachedConfigValue(TTS_AZURE_VOICE)
                .map(String::trim)
                .filter(value -> !value.isEmpty())
                .orElse(DEFAULT_TTS_AZURE_VOICE);
    }

    public boolean ttsOpenAiEnabled() {
        return cachedConfigValue(TTS_OPENAI_ENABLED)
                .map(value -> parseBoolean(value, false))
                .orElse(false);
    }

    public String ttsOpenAiBaseUrl() {
        return cachedConfigValue(TTS_OPENAI_BASE_URL)
                .map(String::trim)
                .orElse("");
    }

    public String ttsOpenAiApiKey() {
        return cachedConfigValue(TTS_OPENAI_API_KEY)
                .map(String::trim)
                .orElse("");
    }

    public String ttsOpenAiModel() {
        return cachedConfigValue(TTS_OPENAI_MODEL)
                .map(String::trim)
                .filter(value -> !value.isEmpty())
                .orElse(DEFAULT_TTS_OPENAI_MODEL);
    }

    public String ttsOpenAiVoice() {
        return cachedConfigValue(TTS_OPENAI_VOICE)
                .map(String::trim)
                .filter(value -> !value.isEmpty())
                .orElse(DEFAULT_TTS_OPENAI_VOICE);
    }
}
