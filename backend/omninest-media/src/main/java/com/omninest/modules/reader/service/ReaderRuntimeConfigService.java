package com.omninest.modules.reader.service;

import com.omninest.common.config.BaseRuntimeConfigService;
import com.omninest.common.config.ConfigValueProvider;
import com.omninest.common.config.RuntimeConfigCache;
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

    public static final String DEFAULT_BANGUMI_URL = "https://api.bgm.tv";
    public static final String DEFAULT_GOOGLE_BOOKS_URL = "https://www.googleapis.com/books/v1";
    public static final String DEFAULT_OPEN_LIBRARY_URL = "https://openlibrary.org";

    public ReaderRuntimeConfigService(
            ConfigValueProvider configValueProvider,
            RuntimeConfigCache runtimeConfigCache
    ) {
        super(configValueProvider, runtimeConfigCache);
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
}
