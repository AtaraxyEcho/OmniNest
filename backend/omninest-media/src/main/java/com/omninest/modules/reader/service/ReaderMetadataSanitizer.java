package com.omninest.modules.reader.service;

import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.Year;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.w3c.dom.Document;
import org.w3c.dom.Element;
import org.w3c.dom.NodeList;

/**
 * 阅读器元数据清洗与多格式轻量提取工具。
 *
 * <p>集中处理 HTML 简介剥离、标签降噪、搬运站出版社过滤、ISBN-10/13 校验、
 * 多格式日期解析、语言规范化、ComicInfo.xml 安全 DOM 解析与 TXT 前言块提取，
 * 避免各解析器重复拼接正则产生不一致口径。
 */
public final class ReaderMetadataSanitizer {

    private static final int MAX_DESCRIPTION_LENGTH = 5000;
    private static final int MAX_GENRE_COUNT = 8;
    private static final int MAX_GENRE_LENGTH = 24;
    private static final int MAX_TXT_PREAMBLE_CHARS = 4096;

    private static final Pattern BLOCK_BREAK_TAGS = Pattern.compile(
            "(?i)<\\s*(?:br\\s*/?|/p|/div|/li|/h[1-6]|/blockquote)\\s*>"
    );
    private static final Pattern ANY_HTML_TAG = Pattern.compile("<[^>]+>");
    private static final Pattern NUMERIC_ENTITY = Pattern.compile("&#(x?[0-9a-fA-F]+);");
    private static final Pattern MULTI_BLANK_LINES = Pattern.compile("\\n{3,}");
    private static final Pattern MULTI_SPACES = Pattern.compile("[ \\t\\u00A0]{2,}");
    private static final Pattern GENRE_SPLIT = Pattern.compile("(?:--|[,;，；、/|]+)");
    private static final Pattern PURE_CLASSIFICATION_CODE = Pattern.compile("^[A-Za-z]{0,3}\\d[\\d.\\-/\\s]*$");
    private static final Pattern ISBN_TOKEN = Pattern.compile("(?i)(?:urn:isbn:|isbn[:\\s-]*)?([0-9Xx\\-\\s]{10,20})");
    private static final Pattern DATE_YMD = Pattern.compile("^(\\d{4})[-/.](\\d{1,2})[-/.](\\d{1,2})");
    private static final Pattern DATE_YM = Pattern.compile("^(\\d{4})[-/.](\\d{1,2})(?:$|\\D)");
    private static final Pattern DATE_Y = Pattern.compile("^(\\d{4})(?:$|\\D)");
    private static final Pattern TXT_AUTHOR_LINE = Pattern.compile(
            "^(?:作\\s*者|著\\s*者|编\\s*著|Author)\\s*[:：]\\s*(.+)$",
            Pattern.CASE_INSENSITIVE
    );
    private static final Pattern TXT_GENRE_LINE = Pattern.compile(
            "^(?:分\\s*类|类\\s*型|标\\s*签|风\\s*格|Category|Genre)\\s*[:：]\\s*(.+)$",
            Pattern.CASE_INSENSITIVE
    );
    private static final Pattern TXT_DESC_HEADER = Pattern.compile(
            "^(?:【\\s*(?:内容简介|作品简介|内容提要|故事简介|书籍简介|简介)\\s*】|(?:内容简介|作品简介|内容提要|故事简介|书籍简介|简\\s*介)\\s*[:：]?)(.*)$"
    );
    private static final Pattern TXT_META_BOUNDARY = Pattern.compile(
            "^(?:书\\s*名|作\\s*者|分\\s*类|类\\s*型|标\\s*签|字\\s*数|状\\s*态|更\\s*新|出\\s*处|来\\s*源|声\\s*明|版\\s*权)\\s*[:：]"
    );
    private static final Pattern INTRO_CHAPTER_TITLE = Pattern.compile(
            "^(?:内容简介|作品简介|图书简介|内容提要|书籍简介|关于本书|简介|导读与简介|book\\s+description|synopsis)$",
            Pattern.CASE_INSENSITIVE
    );

    private static final Set<String> NOISE_PUBLISHERS = Set.of(
            "epubw", "epubw.com", "epubee", "unknown", "未知", "无", "佚名", "网络", "网络整理", "精校", "精校版"
    );

    private static final Set<String> NOISE_GENRE_TOKENS = Set.of(
            "epub", "epub下载", "kindle", "kindle推送", "mobi", "azw3", "pdf", "txt",
            "电子书", "电子书下载", "精校", "精校版", "完整版", "全本", "实体书", "中文", "简体", "繁体",
            "unknown", "general", "fiction / general", "non-classifiable",
            // 过滤常见众包非题材标签（产地、连载期刊、完结态等）
            "国产", "中国", "日本", "欧美", "美国", "英国", "法国", "俄国", "苏联",
            "周刊少年jump", "少年jump", "jump", "集英社", "讲谈社", "小学馆", "角川",
            "已完结", "完结", "连载中", "单行本", "全集", "套装"
    );

    private ReaderMetadataSanitizer() {
    }

    /**
     * 清洗简介：剥离 HTML/XML 标签、保留自然段换行并限长至 5000 字符。
     */
    public static String sanitizeDescription(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String text = raw.replace("\r\n", "\n").replace('\r', '\n');
        text = BLOCK_BREAK_TAGS.matcher(text).replaceAll("\n");
        text = ANY_HTML_TAG.matcher(text).replaceAll("");
        text = decodeHtmlEntities(text);
        String[] lines = text.split("\n", -1);
        StringBuilder normalized = new StringBuilder(text.length());
        for (int i = 0; i < lines.length; i++) {
            String cleaned = MULTI_SPACES.matcher(lines[i].strip()).replaceAll(" ");
            if (i > 0) {
                normalized.append('\n');
            }
            normalized.append(cleaned);
        }
        String result = MULTI_BLANK_LINES.matcher(normalized.toString().strip()).replaceAll("\n\n");
        if (result.isBlank()) {
            return null;
        }
        if (result.length() > MAX_DESCRIPTION_LENGTH) {
            return result.substring(0, MAX_DESCRIPTION_LENGTH).strip();
        }
        return result;
    }

    /**
     * 清洗并拆分分类/标签列表，过滤搬运站广告词、纯分类号与超长句子。
     */
    public static List<String> sanitizeGenres(Collection<String> rawSubjects) {
        return sanitizeGenres(rawSubjects, null, null);
    }

    /**
     * 清洗并拆分分类/标签列表，同时剔除与书名、作者名重复的众包噪声标签。
     */
    public static List<String> sanitizeGenres(
            Collection<String> rawSubjects,
            String bookTitle,
            String authorName
    ) {
        if (rawSubjects == null || rawSubjects.isEmpty()) {
            return List.of();
        }
        String normTitle = normalizeIdentityToken(bookTitle);
        Set<String> normAuthors = splitIdentityTokens(authorName);
        LinkedHashSet<String> result = new LinkedHashSet<>();
        for (String subject : rawSubjects) {
            if (subject == null || subject.isBlank()) {
                continue;
            }
            String decoded = decodeHtmlEntities(ANY_HTML_TAG.matcher(subject).replaceAll(""));
            for (String token : GENRE_SPLIT.split(decoded)) {
                String cleaned = token.strip();
                if (cleaned.length() < 2 || cleaned.length() > MAX_GENRE_LENGTH) {
                    continue;
                }
                String lower = cleaned.toLowerCase(Locale.ROOT);
                String normToken = normalizeIdentityToken(cleaned);
                if (NOISE_GENRE_TOKENS.contains(lower)
                        || lower.contains("epubw")
                        || lower.contains("下载")
                        || PURE_CLASSIFICATION_CODE.matcher(cleaned).matches()
                        || (normTitle != null && normTitle.equals(normToken))
                        || (!normAuthors.isEmpty() && normAuthors.contains(normToken))) {
                    continue;
                }
                result.add(cleaned);
                if (result.size() >= MAX_GENRE_COUNT) {
                    return List.copyOf(result);
                }
            }
        }
        return List.copyOf(result);
    }

    private static String normalizeIdentityToken(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String stripped = raw.strip().toLowerCase(Locale.ROOT)
                .replaceAll("[\\s·•・\\-_《》()（）\\[\\]【】]", "");
        return stripped.isEmpty() ? null : stripped;
    }

    private static Set<String> splitIdentityTokens(String authorName) {
        if (authorName == null || authorName.isBlank()) {
            return Set.of();
        }
        LinkedHashSet<String> tokens = new LinkedHashSet<>();
        String whole = normalizeIdentityToken(authorName);
        if (whole != null) {
            tokens.add(whole);
        }
        for (String part : authorName.split("[,;，；、/|]+")) {
            String norm = normalizeIdentityToken(part);
            if (norm != null) {
                tokens.add(norm);
            }
        }
        return tokens;
    }

    /**
     * 过滤搬运站噪声后的出版社名称。
     */
    public static String sanitizePublisher(String raw) {
        String trimmed = trimToNull(decodeHtmlEntities(raw));
        if (trimmed == null) {
            return null;
        }
        String lower = trimmed.toLowerCase(Locale.ROOT);
        if (NOISE_PUBLISHERS.contains(lower) || lower.contains("epubw.com")) {
            return null;
        }
        return trimmed.length() > 300 ? trimmed.substring(0, 300).strip() : trimmed;
    }

    /**
     * 从标识符集合中提取并校验有效的 ISBN（优先 ISBN-13，次选 ISBN-10）。
     */
    public static String extractValidIsbn(Collection<String> rawIdentifiers) {
        if (rawIdentifiers == null || rawIdentifiers.isEmpty()) {
            return null;
        }
        String isbn10Fallback = null;
        for (String raw : rawIdentifiers) {
            if (raw == null || raw.isBlank()) {
                continue;
            }
            Matcher matcher = ISBN_TOKEN.matcher(raw);
            while (matcher.find()) {
                String digits = matcher.group(1).replaceAll("[^0-9Xx]", "").toUpperCase(Locale.ROOT);
                if (digits.length() == 13 && isValidIsbn13(digits)) {
                    return digits;
                }
                if (digits.length() == 10 && isbn10Fallback == null && isValidIsbn10(digits)) {
                    isbn10Fallback = digits;
                }
            }
        }
        return isbn10Fallback;
    }

    /**
     * 解析灵活的出版日期字符串（支持 YYYY / YYYY-MM / YYYY-MM-DD / ISO 时间戳）。
     */
    public static LocalDate parseFlexibleDate(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String trimmed = raw.strip();
        Matcher ymd = DATE_YMD.matcher(trimmed);
        if (ymd.find()) {
            try {
                int year = Integer.parseInt(ymd.group(1));
                int month = Integer.parseInt(ymd.group(2));
                int day = Integer.parseInt(ymd.group(3));
                if (year >= 1000 && year <= 2100) {
                    return LocalDate.of(year, month, day);
                }
            } catch (RuntimeException ignored) {
                return null;
            }
        }
        Matcher ym = DATE_YM.matcher(trimmed);
        if (ym.find()) {
            try {
                int year = Integer.parseInt(ym.group(1));
                int month = Integer.parseInt(ym.group(2));
                if (year >= 1000 && year <= 2100) {
                    return YearMonth.of(year, month).atDay(1);
                }
            } catch (RuntimeException ignored) {
                return null;
            }
        }
        Matcher y = DATE_Y.matcher(trimmed);
        if (y.find()) {
            try {
                int year = Integer.parseInt(y.group(1));
                if (year >= 1000 && year <= 2100) {
                    return Year.of(year).atDay(1);
                }
            } catch (RuntimeException ignored) {
                return null;
            }
        }
        return null;
    }

    /**
     * 规范化语言码为简明 BCP-47（忽略字符集编码如 UTF-8 / GB18030）。
     */
    public static String normalizeLanguage(String raw) {
        String trimmed = trimToNull(raw);
        if (trimmed == null) {
            return null;
        }
        String lower = trimmed.toLowerCase(Locale.ROOT).replace('_', '-');
        if (lower.startsWith("utf-") || lower.startsWith("gb") || lower.equals("big5") || lower.equals("ascii")) {
            return null;
        }
        if (lower.equals("zh") || lower.equals("chi") || lower.equals("zho")
                || lower.startsWith("zh-cn") || lower.startsWith("zh-hans") || lower.startsWith("zh-sg")) {
            return "zh-CN";
        }
        if (lower.startsWith("zh-tw") || lower.startsWith("zh-hk") || lower.startsWith("zh-hant")) {
            return "zh-TW";
        }
        if (lower.equals("en") || lower.equals("eng") || lower.startsWith("en-")) {
            return "en";
        }
        if (lower.equals("ja") || lower.equals("jpn") || lower.startsWith("ja-")) {
            return "ja";
        }
        if (lower.equals("ko") || lower.equals("kor") || lower.startsWith("ko-")) {
            return "ko";
        }
        return trimmed.length() > 16 ? trimmed.substring(0, 16) : trimmed;
    }

    /**
     * 解析 Calibre / 外部评分（0-10 分制，保留 1 位小数）。
     */
    public static BigDecimal parseRating(String raw) {
        String trimmed = trimToNull(raw);
        if (trimmed == null) {
            return null;
        }
        try {
            BigDecimal value = new BigDecimal(trimmed);
            if (value.compareTo(BigDecimal.ZERO) <= 0 || value.compareTo(BigDecimal.TEN) > 0) {
                return null;
            }
            return value.setScale(1, RoundingMode.HALF_UP);
        } catch (NumberFormatException ignored) {
            return null;
        }
    }

    /**
     * 解析正整数卷号（兼容 Calibre 的 "1.0" 浮点写法）。
     */
    public static Integer parsePositiveInt(String raw) {
        String trimmed = trimToNull(raw);
        if (trimmed == null) {
            return null;
        }
        try {
            double parsed = Double.parseDouble(trimmed);
            if (!Double.isFinite(parsed) || parsed < 1.0 || parsed > 99999.0) {
                return null;
            }
            return (int) Math.floor(parsed);
        } catch (NumberFormatException ignored) {
            return null;
        }
    }

    /**
     * 判断 EPUB 章节标题是否明确为内容简介页（用于 OPF 缺失 dc:description 时的弱兜底）。
     */
    public static boolean isIntroChapterTitle(String title) {
        if (title == null || title.isBlank()) {
            return false;
        }
        return INTRO_CHAPTER_TITLE.matcher(title.strip()).matches();
    }

    /**
     * 基于样本文本粗检语言，避免把 TXT 文件编码误写入 language 列。
     */
    public static String detectScriptLanguage(String sampleText) {
        if (sampleText == null || sampleText.isBlank()) {
            return null;
        }
        int cjk = 0;
        int kana = 0;
        int latin = 0;
        int inspected = 0;
        for (int i = 0; i < sampleText.length() && inspected < 400; i++) {
            char ch = sampleText.charAt(i);
            if (Character.isWhitespace(ch)) {
                continue;
            }
            inspected++;
            Character.UnicodeBlock block = Character.UnicodeBlock.of(ch);
            if (block == Character.UnicodeBlock.HIRAGANA || block == Character.UnicodeBlock.KATAKANA) {
                kana++;
            } else if (block == Character.UnicodeBlock.CJK_UNIFIED_IDEOGRAPHS
                    || block == Character.UnicodeBlock.CJK_UNIFIED_IDEOGRAPHS_EXTENSION_A) {
                cjk++;
            } else if ((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z')) {
                latin++;
            }
        }
        if (kana >= 8) {
            return "ja";
        }
        if (cjk >= 12) {
            return "zh-CN";
        }
        if (latin >= 24) {
            return "en";
        }
        return null;
    }

    /**
     * 从 TXT 首章之前的前言文本提取作者、类型与简介（上限 4KB，高信噪比模式）。
     */
    public static ReaderExtractedMetadata extractTxtPreambleMetadata(String rawPreamble) {
        if (rawPreamble == null || rawPreamble.isBlank()) {
            return ReaderExtractedMetadata.empty("LOCAL_TXT");
        }
        String sample = rawPreamble.length() > MAX_TXT_PREAMBLE_CHARS
                ? rawPreamble.substring(0, MAX_TXT_PREAMBLE_CHARS)
                : rawPreamble;
        String language = detectScriptLanguage(sample);
        String author = null;
        List<String> rawGenres = new ArrayList<>();
        StringBuilder descBuf = new StringBuilder();
        boolean inDesc = false;

        String[] lines = sample.replace("\r\n", "\n").replace('\r', '\n').split("\n");
        for (String rawLine : lines) {
            String line = rawLine.strip();
            if (line.isEmpty()) {
                if (inDesc && !descBuf.isEmpty()) {
                    descBuf.append('\n');
                }
                continue;
            }
            if (line.startsWith("====") || line.startsWith("----") || line.startsWith("****")) {
                if (inDesc && !descBuf.isEmpty()) {
                    break;
                }
                continue;
            }
            Matcher authorMatcher = TXT_AUTHOR_LINE.matcher(line);
            if (authorMatcher.matches()) {
                inDesc = false;
                if (author == null) {
                    author = trimToNull(authorMatcher.group(1));
                }
                continue;
            }
            Matcher genreMatcher = TXT_GENRE_LINE.matcher(line);
            if (genreMatcher.matches()) {
                inDesc = false;
                rawGenres.add(genreMatcher.group(1));
                continue;
            }
            Matcher descMatcher = TXT_DESC_HEADER.matcher(line);
            if (descMatcher.matches()) {
                inDesc = true;
                String inline = descMatcher.group(1).strip();
                if (!inline.isEmpty()) {
                    descBuf.append(inline).append('\n');
                }
                continue;
            }
            if (inDesc) {
                if (TXT_META_BOUNDARY.matcher(line).find()) {
                    break;
                }
                descBuf.append(line).append('\n');
                if (descBuf.length() >= 1800) {
                    break;
                }
            }
        }

        String description = sanitizeDescription(descBuf.toString());
        if (description != null && description.length() < 8) {
            description = null;
        }
        return new ReaderExtractedMetadata(
                null,
                author,
                description,
                null,
                language,
                null,
                null,
                sanitizeGenres(rawGenres),
                null,
                null,
                null,
                null,
                "LOCAL_TXT"
        );
    }

    /**
     * 安全 DOM 解析 ComicInfo.xml，一次性提取简介、作者、出版社、系列、卷号、标签、语言与阅读方向。
     */
    public static ReaderExtractedMetadata parseComicInfoXml(String xml) {
        if (xml == null || xml.isBlank()) {
            return ReaderExtractedMetadata.empty("LOCAL_COMICINFO");
        }
        try {
            Document doc = ReaderXmlSafety.parse(xml);
            String title = firstTagText(doc, "Title");
            String series = firstTagText(doc, "Series");
            Integer volumeNumber = parsePositiveInt(firstTagText(doc, "Number"));
            if (volumeNumber == null) {
                volumeNumber = parsePositiveInt(firstTagText(doc, "Volume"));
            }
            String summary = sanitizeDescription(firstTagText(doc, "Summary"));
            String writer = firstTagText(doc, "Writer");
            String penciller = firstTagText(doc, "Penciller");
            String author = joinDistinctAuthors(List.of(
                    writer == null ? "" : writer,
                    penciller == null ? "" : penciller
            ));
            String publisher = sanitizePublisher(firstTagText(doc, "Publisher"));
            String language = normalizeLanguage(firstTagText(doc, "LanguageISO"));
            LocalDate releaseDate = parseComicInfoDate(
                    firstTagText(doc, "Year"),
                    firstTagText(doc, "Month"),
                    firstTagText(doc, "Day")
            );
            List<String> rawGenres = new ArrayList<>();
            String genreText = firstTagText(doc, "Genre");
            if (genreText != null) {
                rawGenres.add(genreText);
            }
            String tagsText = firstTagText(doc, "Tags");
            if (tagsText != null) {
                rawGenres.add(tagsText);
            }
            String manga = firstTagText(doc, "Manga");
            String readingDirection = null;
            if (manga != null) {
                String lower = manga.trim().toLowerCase(Locale.ROOT);
                if ("yes".equals(lower) || "yesandrighttoleft".equals(lower)) {
                    readingDirection = "rtl";
                } else if ("no".equals(lower)) {
                    readingDirection = "ltr";
                }
            }
            String effectiveTitle = trimToNull(title) != null ? trimToNull(title) : trimToNull(series);
            return new ReaderExtractedMetadata(
                    effectiveTitle,
                    author,
                    summary,
                    publisher,
                    language,
                    releaseDate,
                    null,
                    sanitizeGenres(rawGenres),
                    null,
                    trimToNull(series),
                    volumeNumber,
                    readingDirection,
                    "LOCAL_COMICINFO"
            );
        } catch (RuntimeException ignored) {
            return ReaderExtractedMetadata.empty("LOCAL_COMICINFO");
        }
    }

    /**
     * 拼接多作者列表并去重（支持中英文分隔）。
     */
    public static String joinDistinctAuthors(Collection<String> authors) {
        if (authors == null || authors.isEmpty()) {
            return null;
        }
        LinkedHashSet<String> unique = new LinkedHashSet<>();
        for (String raw : authors) {
            String trimmed = trimToNull(decodeHtmlEntities(raw));
            if (trimmed != null) {
                unique.add(trimmed);
            }
        }
        if (unique.isEmpty()) {
            return null;
        }
        String joined = String.join("、", unique);
        return joined.length() > 300 ? joined.substring(0, 300).strip() : joined;
    }

    private static LocalDate parseComicInfoDate(String yearRaw, String monthRaw, String dayRaw) {
        Integer year = parsePositiveInt(yearRaw);
        if (year == null || year < 1000 || year > 2100) {
            return null;
        }
        Integer month = parsePositiveInt(monthRaw);
        Integer day = parsePositiveInt(dayRaw);
        int safeMonth = (month != null && month >= 1 && month <= 12) ? month : 1;
        int safeDay = (day != null && day >= 1 && day <= 31) ? day : 1;
        try {
            return LocalDate.of(year, safeMonth, Math.min(safeDay, YearMonth.of(year, safeMonth).lengthOfMonth()));
        } catch (RuntimeException ignored) {
            return Year.of(year).atDay(1);
        }
    }

    private static String firstTagText(Document doc, String tagName) {
        NodeList nodes = doc.getElementsByTagNameNS("*", tagName);
        if (nodes.getLength() == 0) {
            nodes = doc.getElementsByTagName(tagName);
        }
        for (int i = 0; i < nodes.getLength(); i++) {
            if (nodes.item(i) instanceof Element el) {
                String text = el.getTextContent();
                if (text != null && !text.isBlank()) {
                    return text.strip();
                }
            }
        }
        return null;
    }

    private static boolean isValidIsbn13(String isbn) {
        int sum = 0;
        for (int i = 0; i < 13; i++) {
            char ch = isbn.charAt(i);
            if (ch < '0' || ch > '9') {
                return false;
            }
            int digit = ch - '0';
            sum += (i % 2 == 0) ? digit : digit * 3;
        }
        return sum % 10 == 0 && (isbn.startsWith("978") || isbn.startsWith("979"));
    }

    private static boolean isValidIsbn10(String isbn) {
        int sum = 0;
        for (int i = 0; i < 10; i++) {
            char ch = isbn.charAt(i);
            int value;
            if (i == 9 && ch == 'X') {
                value = 10;
            } else if (ch >= '0' && ch <= '9') {
                value = ch - '0';
            } else {
                return false;
            }
            sum += value * (10 - i);
        }
        return sum % 11 == 0;
    }

    private static String decodeHtmlEntities(String input) {
        if (input == null || !input.contains("&")) {
            return input;
        }
        String text = input
                .replace("&nbsp;", " ")
                .replace("&amp;", "&")
                .replace("&lt;", "<")
                .replace("&gt;", ">")
                .replace("&quot;", "\"")
                .replace("&apos;", "'")
                .replace("&#39;", "'")
                .replace("&mdash;", "—")
                .replace("&ndash;", "–")
                .replace("&hellip;", "…")
                .replace("&ldquo;", "“")
                .replace("&rdquo;", "”");
        Matcher matcher = NUMERIC_ENTITY.matcher(text);
        StringBuilder out = new StringBuilder(text.length());
        while (matcher.find()) {
            String token = matcher.group(1);
            try {
                int codePoint = token.startsWith("x") || token.startsWith("X")
                        ? Integer.parseInt(token.substring(1), 16)
                        : Integer.parseInt(token, 10);
                if (Character.isValidCodePoint(codePoint) && codePoint >= 32) {
                    matcher.appendReplacement(out, Matcher.quoteReplacement(new String(Character.toChars(codePoint))));
                    continue;
                }
            } catch (NumberFormatException ignored) {
                // 保留原始文本
            }
            matcher.appendReplacement(out, Matcher.quoteReplacement(matcher.group(0)));
        }
        matcher.appendTail(out);
        return out.toString();
    }

    private static String trimToNull(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return value.strip();
    }
}
