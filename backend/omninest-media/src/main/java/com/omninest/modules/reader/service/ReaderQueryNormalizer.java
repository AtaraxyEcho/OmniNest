package com.omninest.modules.reader.service;

import com.omninest.modules.reader.domain.ReaderItem;
import java.util.List;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 图书与漫画刮削查询归一化及候选中标打分器。
 *
 * <p>清洗文件名/书名中常见的丛书括号、压制组标签、卷号与扩展名，
 * 提取干净书名与作者；打分规则严格区分“ISBN 精确命中 / 书名+作者双核验 / 仅书名命中”，
 * 防止无 ISBN 中文书因同名误匹配自动污染元数据。
 */
public final class ReaderQueryNormalizer {

    public static final int AUTO_APPLY_THRESHOLD = 85;
    public static final int CANDIDATE_MIN_SCORE = 50;

    private static final Pattern FILE_EXTENSION = Pattern.compile(
            "(?i)\\.(?:epub|txt|pdf|cbz|zip|mobi|azw3)$"
    );
    private static final Pattern LEADING_BRACKET_AUTHOR = Pattern.compile(
            "^\\s*[\\[【(（]([^\\]】)）]{1,24})[\\]】)）]\\s*(.+)$"
    );
    private static final Pattern TRAILING_PARENS = Pattern.compile(
            "\\s*[\\[【(（]([^\\]】)）]{1,40})[\\]】)）]\\s*$"
    );
    private static final Pattern VOLUME_SUFFIX = Pattern.compile(
            "(?i)(?:\\s*(?:vol\\.?|v\\.?|book|part|#|第)\\s*0*(\\d{1,4})\\s*(?:卷|册|话|集)?|\\s+0*(\\d{1,3})\\s*)$"
    );
    private static final Pattern AUTHOR_NOISE = Pattern.compile(
            "(?i)(?:\\[(?:日|美|英|法|德|俄|中|台|港|韩)]|（(?:日|美|英|法|德|俄|中|台|港|韩)）|\\((?:日|美|英|法|德|俄|中|台|港|韩)\\)|\\s*(?:著|编著|译|主编|绘|原作|作)$)"
    );
    private static final Pattern NON_COMPARE_CHARS = Pattern.compile("[\\s\\p{P}\\p{S}]+");

    private ReaderQueryNormalizer() {
    }

    public record NormalizedBookQuery(
            String isbn,
            String cleanTitle,
            String rawTitle,
            String author,
            Integer volumeNumber,
            String contentKind,
            String language
    ) {
    }

    public static NormalizedBookQuery fromItem(ReaderItem item, String customQuery, String customIsbn) {
        String rawTitle = (customQuery != null && !customQuery.isBlank())
                ? customQuery.strip()
                : (item.getTitle() == null ? "" : item.getTitle().strip());
        String isbn = ReaderMetadataSanitizer.extractValidIsbn(List.of(
                customIsbn == null ? "" : customIsbn,
                extractExternalIsbn(item)
        ));
        String author = item.getAuthorName();
        Integer volumeNumber = ReaderMetadataService.volumeNumber(item);
        return normalize(
                rawTitle,
                author,
                isbn,
                volumeNumber,
                item.getContentKind(),
                item.getLanguage()
        );
    }

    public static NormalizedBookQuery normalize(
            String rawTitle,
            String rawAuthor,
            String rawIsbn,
            Integer existingVolume,
            String contentKind,
            String language
    ) {
        String working = rawTitle == null ? "" : FILE_EXTENSION.matcher(rawTitle.strip()).replaceFirst("").strip();
        String author = cleanAuthor(rawAuthor);
        Integer volume = existingVolume;

        Matcher leading = LEADING_BRACKET_AUTHOR.matcher(working);
        if (leading.matches()) {
            String bracketToken = leading.group(1).strip();
            String remainder = leading.group(2).strip();
            if (remainder.length() >= 2) {
                if (author == null && !isEditionNoise(bracketToken)) {
                    author = cleanAuthor(bracketToken);
                }
                working = remainder;
            }
        }

        for (int i = 0; i < 4; i++) {
            boolean changed = false;
            Matcher trailing = TRAILING_PARENS.matcher(working);
            if (trailing.find()) {
                String candidate = working.substring(0, trailing.start()).strip();
                if (candidate.length() >= 2) {
                    working = candidate;
                    changed = true;
                }
            }
            Matcher volMatcher = VOLUME_SUFFIX.matcher(working);
            if (volMatcher.find()) {
                String numStr = volMatcher.group(1) != null ? volMatcher.group(1) : volMatcher.group(2);
                String withoutVol = working.substring(0, volMatcher.start()).strip();
                if (withoutVol.length() >= 2) {
                    working = withoutVol;
                    if (volume == null && numStr != null) {
                        volume = ReaderMetadataSanitizer.parsePositiveInt(numStr);
                    }
                    changed = true;
                }
            }
            if (!changed) {
                break;
            }
        }

        String cleanTitle = working.isBlank() ? (rawTitle == null ? "" : rawTitle.strip()) : working;
        String validIsbn = ReaderMetadataSanitizer.extractValidIsbn(List.of(rawIsbn == null ? "" : rawIsbn));
        String kind = (contentKind == null || contentKind.isBlank()) ? "TEXT" : contentKind.toUpperCase(Locale.ROOT);
        return new NormalizedBookQuery(
                validIsbn,
                cleanTitle,
                rawTitle == null ? "" : rawTitle.strip(),
                author,
                volume,
                kind,
                ReaderMetadataSanitizer.normalizeLanguage(language)
        );
    }

    /**
     * 计算候选结果与目标书籍的匹配置信分（0-100）。
     */
    public static int scoreCandidate(
            NormalizedBookQuery query,
            String candidateTitle,
            String candidateAuthor,
            String candidateIsbn
    ) {
        String normalizedCandidateIsbn = ReaderMetadataSanitizer.extractValidIsbn(
                List.of(candidateIsbn == null ? "" : candidateIsbn));
        if (query.isbn() != null && normalizedCandidateIsbn != null
                && query.isbn().equalsIgnoreCase(normalizedCandidateIsbn)) {
            return 100;
        }

        double titleSim = similarity(query.cleanTitle(), candidateTitle);
        if (titleSim < 0.35) {
            double rawSim = similarity(query.rawTitle(), candidateTitle);
            titleSim = Math.max(titleSim, rawSim);
        }
        boolean authorMatched = hasAuthorOverlap(query.author(), candidateAuthor);

        if (titleSim >= 0.96 && authorMatched) {
            return 90;
        }
        if (titleSim >= 0.85 && authorMatched) {
            return 85;
        }
        if (titleSim >= 0.96) {
            // 无作者交叉印证时封顶 75 分，进入候选清单供人工确认，不自动覆盖。
            return 75;
        }
        if (titleSim >= 0.72 && authorMatched) {
            return 78;
        }
        if (titleSim >= 0.60) {
            return 55 + (int) Math.round((titleSim - 0.60) * 50);
        }
        if (authorMatched && titleSim >= 0.42) {
            return 52;
        }
        return (int) Math.round(titleSim * 80);
    }

    static double similarity(String left, String right) {
        String a = normalizeForCompare(left);
        String b = normalizeForCompare(right);
        if (a.isEmpty() || b.isEmpty()) {
            return 0.0;
        }
        if (a.equals(b)) {
            return 1.0;
        }
        if (a.contains(b) || b.contains(a)) {
            int shorter = Math.min(a.length(), b.length());
            int longer = Math.max(a.length(), b.length());
            if (shorter >= 2) {
                return Math.min(0.95, 0.75 + 0.20 * ((double) shorter / longer));
            }
        }
        int dist = levenshtein(a, b);
        int maxLen = Math.max(a.length(), b.length());
        return Math.max(0.0, 1.0 - ((double) dist / maxLen));
    }

    private static boolean hasAuthorOverlap(String queryAuthor, String candidateAuthor) {
        String a = normalizeForCompare(cleanAuthor(queryAuthor));
        String b = normalizeForCompare(cleanAuthor(candidateAuthor));
        if (a.isEmpty() || b.isEmpty()) {
            return false;
        }
        return a.equals(b) || a.contains(b) || b.contains(a) || similarity(a, b) >= 0.78;
    }

    private static String cleanAuthor(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String cleaned = AUTHOR_NOISE.matcher(raw.strip()).replaceAll("").strip();
        return cleaned.isEmpty() ? null : cleaned;
    }

    private static boolean isEditionNoise(String token) {
        String lower = token.toLowerCase(Locale.ROOT);
        return lower.contains("精校")
                || lower.contains("汉化")
                || lower.contains("扫描")
                || lower.contains("经典")
                || lower.contains("合集")
                || lower.contains("全本")
                || lower.contains("epub")
                || lower.contains("txt");
    }

    private static String extractExternalIsbn(ReaderItem item) {
        if (item == null || item.getExternalIds() == null) {
            return "";
        }
        Object raw = item.getExternalIds().get("isbn");
        return raw == null ? "" : raw.toString();
    }

    private static String normalizeForCompare(String value) {
        if (value == null || value.isBlank()) {
            return "";
        }
        return NON_COMPARE_CHARS.matcher(value.toLowerCase(Locale.ROOT)).replaceAll("");
    }

    private static int levenshtein(String a, String b) {
        int m = a.length();
        int n = b.length();
        int[] prev = new int[n + 1];
        int[] curr = new int[n + 1];
        for (int j = 0; j <= n; j++) {
            prev[j] = j;
        }
        for (int i = 1; i <= m; i++) {
            curr[0] = i;
            for (int j = 1; j <= n; j++) {
                int cost = a.charAt(i - 1) == b.charAt(j - 1) ? 0 : 1;
                curr[j] = Math.min(Math.min(curr[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
            }
            int[] tmp = prev;
            prev = curr;
            curr = tmp;
        }
        return prev[n];
    }
}
