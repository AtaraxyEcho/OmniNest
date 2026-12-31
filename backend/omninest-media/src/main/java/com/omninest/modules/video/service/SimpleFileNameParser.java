package com.omninest.modules.video.service;

import java.time.Year;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

@Slf4j
@Component
public class SimpleFileNameParser {
    private static final Pattern YEAR_PATTERN = Pattern.compile("\\b(19\\d{2}|20\\d{2})\\b");

    /** 中文季: 第一季、第3季 等。「部」单列，只有带集数标记时才算季。 */
    private static final Pattern CN_SEASON_PATTERN = Pattern.compile(
            "第([一二三四五六七八九十百\\d]+)季");

    /** 中文分部和集数标记：用于判断「第X部」是否属于剧集。 */
    private static final Pattern CN_PART_PATTERN = Pattern.compile(
            "第([一二三四五六七八九十百\\d]+)部");

    /** 中文集: 第01集、第一集、第十二话、第一百零五集、第2話、第3回 等，支持阿拉伯数字与中文数字 */
    private static final Pattern CN_EPISODE_PATTERN = Pattern.compile(
            "第([零〇一二三四五六七八九十百\\d]{1,6})[集话話回]");

    /** 中文季+集组合: 第1季03、第1季EP02 等；末尾必须不是字母或数字，避免吃掉年份前三位。 */
    private static final Pattern CN_SEASON_EPISODE_PATTERN = Pattern.compile(
            "第([一二三四五六七八九十百\\d]+)[季部][\\s.\\-_]*(?:[Ee][Pp]?)?(\\d{1,4})(?![\\dA-Za-z])");

    /** 西方格式: S01E02、s1e2、S01.E02、S01EP105、S01E01E02 多集连写，集号放宽至 1~4 位 */
    private static final Pattern WESTERN_EPISODE_PATTERN = Pattern.compile(
            "(?i)[Ss](\\d{1,2})[ ._-]?[Ee][Pp]?(\\d{1,4})(?=$|[^\\dA-Za-z]|[Ee]\\d)");

    /** 显式单集格式: EP01、E01、EP 1089、E12v2 等（无季号时识别为分集） */
    private static final Pattern EXPLICIT_EPISODE_PATTERN = Pattern.compile(
            "(?i)(?:^|[\\s.\\-_\\[【(])(?:ep|e)[\\s.\\-_]?(\\d{1,4})(?:v\\d+)?(?=$|[\\s.\\-_\\]】)])");

    /** 字幕组方括号纯集号: [SubGroup][Title][01][1080p] */
    private static final Pattern BRACKETED_EPISODE_PATTERN = Pattern.compile(
            "[\\[【]\\s*(\\d{1,4})(?:v\\d+)?\\s*[\\]】]");

    /** 字幕组短横线集号格式: [Fansub] Title - 01 [1080p]、Title - 12v2 等 */
    private static final Pattern FANSUB_DASH_EPISODE_PATTERN = Pattern.compile(
            "(?:^|\\s)-\\s*(\\d{1,4})(?:v\\d+)?(?=$|[\\s.\\-_\\[【(])");

    /** 裸集数: 仅当已识别到季时，匹配末尾的 -01、_02、.03 等 */
    private static final Pattern BARE_EPISODE_PATTERN = Pattern.compile(
            "[\\s.\\-_](\\d{1,4})(?![\\dA-Za-z])\\s*$");

    /** 字幕组/分辨率方括号标签 */
    private static final Pattern BRACKETED_TAG_PATTERN = Pattern.compile("\\[[^]]*]|【[^】]*】");

    /** 常见视频标签 */
    private static final Pattern TAG_PATTERN = Pattern.compile(
            "(?i)\\b(480p|720p|1080p|2160p|4k|8k|"
            + "web[- ]?dl|webrip|bluray|brrip|hdrip|"
            + "x264|x265|h264|h265|hevc|aac|dts|atmos|proper|repack)\\b");

    /** 中文数字 → 阿拉伯数字映射 */
    private static final Map<String, Integer> CN_DIGITS = Map.ofEntries(
            Map.entry("一", 1), Map.entry("二", 2), Map.entry("三", 3),
            Map.entry("四", 4), Map.entry("五", 5), Map.entry("六", 6),
            Map.entry("七", 7), Map.entry("八", 8), Map.entry("九", 9),
            Map.entry("十", 10), Map.entry("十一", 11), Map.entry("十二", 12));

    public FileNameGuess parse(String fileName) {
        String baseName = removeExtension(fileName == null ? "" : fileName.trim());

        Integer season = null;
        Integer episode = null;
        int titleEnd = baseName.length();

        // 1. 中文季/部 + 集数组合（最高优先级；排除紧随其后的 4 位年份或分辨率）
        Matcher cnComboMatcher = CN_SEASON_EPISODE_PATTERN.matcher(baseName);
        if (cnComboMatcher.find()) {
            int candidate = Integer.parseInt(cnComboMatcher.group(2));
            if (!isYearOrResolution(candidate)) {
                season = parseChineseNumber(cnComboMatcher.group(1));
                episode = candidate;
                titleEnd = cnComboMatcher.start();
            }
        }

        // 2. 中文季（独立）
        if (season == null) {
            Matcher cnSeasonMatcher = CN_SEASON_PATTERN.matcher(baseName);
            if (cnSeasonMatcher.find()) {
                season = parseChineseNumber(cnSeasonMatcher.group(1));
                titleEnd = cnSeasonMatcher.start();
            }
        }

        // 3. 中文集（独立，无季信息时；兼容「第一集」「第十二话」等中文数字）
        Matcher cnEpMatcher = CN_EPISODE_PATTERN.matcher(baseName);
        if (cnEpMatcher.find()) {
            episode = parseChineseNumber(cnEpMatcher.group(1));
            if (season == null) {
                season = 1;
            }
            titleEnd = Math.min(titleEnd, cnEpMatcher.start());
        }

        // 4. 「第X部」只有同时出现明确集数标记时才算剧集，否则是电影名的一部分。
        if (episode != null) {
            Matcher cnPartMatcher = CN_PART_PATTERN.matcher(baseName);
            if (cnPartMatcher.find()) {
                if (season == null) {
                    season = parseChineseNumber(cnPartMatcher.group(1));
                }
                titleEnd = Math.min(titleEnd, cnPartMatcher.start());
            }
        }

        // 5. 西方格式 S##E##
        Matcher westernMatcher = WESTERN_EPISODE_PATTERN.matcher(baseName);
        if (westernMatcher.find()) {
            season = Integer.parseInt(westernMatcher.group(1));
            episode = Integer.parseInt(westernMatcher.group(2));
            titleEnd = Math.min(titleEnd, westernMatcher.start());
        }

        // 6. 显式单集格式 EP## / E##
        if (episode == null) {
            Matcher explicitMatcher = EXPLICIT_EPISODE_PATTERN.matcher(baseName);
            if (explicitMatcher.find()) {
                int candidate = Integer.parseInt(explicitMatcher.group(1));
                if (!isYearOrResolution(candidate)) {
                    episode = candidate;
                    titleEnd = Math.min(titleEnd, explicitMatcher.start());
                }
            }
        }

        // 7. 字幕组常见格式 [Fansub] Title - 01
        if (episode == null) {
            Matcher dashMatcher = FANSUB_DASH_EPISODE_PATTERN.matcher(baseName);
            while (dashMatcher.find()) {
                int candidate = Integer.parseInt(dashMatcher.group(1));
                if (!isYearOrResolution(candidate)) {
                    episode = candidate;
                    titleEnd = Math.min(titleEnd, dashMatcher.start());
                    break;
                }
            }
        }

        // 7b. 字幕组方括号纯集号格式 [SubGroup][Title][01][1080p] 或 [SubGroup] Title [05][1080p]。
        // 要求集号方括号不在片名最开头，且需前导补零或同文件存在其他方括号标签，避免将 Movie [1] 或 [42] Movie 误判为剧集。
        if (episode == null) {
            int bracketCount = countBracketedSegments(baseName);
            Matcher bracketEpMatcher = BRACKETED_EPISODE_PATTERN.matcher(baseName);
            while (bracketEpMatcher.find()) {
                if (bracketEpMatcher.start() == 0) {
                    continue;
                }
                String rawDigits = bracketEpMatcher.group(1);
                boolean zeroPadded = rawDigits.length() >= 2 && rawDigits.startsWith("0");
                if (!zeroPadded && bracketCount < 2) {
                    continue;
                }
                int candidate = Integer.parseInt(rawDigits);
                if (!isYearOrResolution(candidate)) {
                    episode = candidate;
                    titleEnd = Math.min(titleEnd, bracketEpMatcher.start());
                    break;
                }
            }
        }

        // 8. 有季无集时，尝试末尾裸集数
        if (season != null && episode == null) {
            Matcher bareMatcher = BARE_EPISODE_PATTERN.matcher(baseName);
            if (bareMatcher.find()) {
                int candidate = Integer.parseInt(bareMatcher.group(1));
                if (!isYearOrResolution(candidate)) {
                    episode = candidate;
                    titleEnd = Math.min(titleEnd, bareMatcher.start());
                }
            }
        }

        // 年份：取最后一个非起始位置的合法年份，保护《1917.2019》《2001太空漫游.1968》这类片名。
        Matcher yearMatcher = YEAR_PATTERN.matcher(baseName);
        Integer year = null;
        int yearStart = -1;
        int maxYear = Year.now().getValue() + 1;
        while (yearMatcher.find()) {
            int candidate = Integer.parseInt(yearMatcher.group(1));
            if (candidate <= maxYear) {
                year = candidate;
                yearStart = yearMatcher.start();
            }
        }
        if (year != null && yearStart > 0) {
            titleEnd = Math.min(titleEnd, yearStart);
        }

        // 提取标题（先剥离方括号字幕组/清晰度标签；若全在方括号内如 [SubGroup][Title]，取最后一个非字幕组片段）
        String rawTitlePrefix = baseName.substring(0, titleEnd);
        String title = BRACKETED_TAG_PATTERN.matcher(rawTitlePrefix).replaceAll(" ")
                .replace('.', ' ')
                .replace('_', ' ')
                .replace('-', ' ');
        title = TAG_PATTERN.matcher(title).replaceAll(" ");
        title = title.replaceAll("\\s+", " ").trim();

        if (title.isEmpty()) {
            String bracketTitle = extractBracketedTitleFallback(rawTitlePrefix);
            if (!bracketTitle.isEmpty()) {
                title = bracketTitle;
            }
        }
        if (title.isEmpty()) {
            title = removeExtension(fileName == null ? "" : fileName).replaceAll("[._-]+", " ").trim();
        }
        if (title.isEmpty()) {
            title = "Untitled";
        }
        return new FileNameGuess(toDisplayTitle(title), year, season, episode);
    }

    public boolean isVideoFile(String fileName, String mimeType) {
        if (mimeType != null && mimeType.toLowerCase(Locale.ROOT).startsWith("video/")) {
            return true;
        }
        String lower = fileName == null ? "" : fileName.toLowerCase(Locale.ROOT);
        return lower.endsWith(".mp4")
                || lower.endsWith(".m4v")
                || lower.endsWith(".mkv")
                || lower.endsWith(".avi")
                || lower.endsWith(".mov")
                || lower.endsWith(".webm")
                || lower.endsWith(".ts")
                || lower.endsWith(".m2ts")
                || lower.endsWith(".flv")
                || lower.endsWith(".wmv")
                || lower.endsWith(".3gp")
                || lower.endsWith(".rmvb")
                || lower.endsWith(".mpg")
                || lower.endsWith(".mpeg")
                || lower.endsWith(".vob")
                || lower.endsWith(".ogv")
                || lower.endsWith(".f4v");
    }

    private boolean isYearOrResolution(int value) {
        return (value >= 1900 && value <= 2099)
                || value == 480
                || value == 720
                || value == 1080
                || value == 2160;
    }

    private int parseChineseNumber(String text) {
        if (text == null || text.isBlank()) {
            return 1;
        }
        String trimmed = text.trim();
        Integer mapped = CN_DIGITS.get(trimmed);
        if (mapped != null) {
            return mapped;
        }
        if (trimmed.chars().allMatch(Character::isDigit)) {
            try {
                return Integer.parseInt(trimmed);
            } catch (NumberFormatException ignored) {
                log.debug("忽略超长数字季号: {}", trimmed);
            }
        }
        // 支持一百..九百九十九及十三..九十九组合中文数字（如「第十三季」「第一百二十集」「第一百零五集」）。
        int hundredIndex = trimmed.indexOf('百');
        if (hundredIndex >= 0) {
            int hundreds = hundredIndex == 0 ? 1 : CN_DIGITS.getOrDefault(trimmed.substring(0, hundredIndex), 0);
            String remainder = trimmed.substring(hundredIndex + 1).replace("零", "");
            int tail = remainder.isEmpty() ? 0 : parseChineseUnderHundred(remainder);
            int combined = hundreds * 100 + tail;
            if (combined > 0) {
                return combined;
            }
        }
        int underHundred = parseChineseUnderHundred(trimmed);
        return underHundred > 0 ? underHundred : 1;
    }

    private int parseChineseUnderHundred(String text) {
        if (text == null || text.isBlank()) {
            return 0;
        }
        Integer direct = CN_DIGITS.get(text);
        if (direct != null) {
            return direct;
        }
        int tenIndex = text.indexOf('十');
        if (tenIndex >= 0) {
            int tens = tenIndex == 0 ? 1 : CN_DIGITS.getOrDefault(text.substring(0, tenIndex), 0);
            int ones = tenIndex == text.length() - 1
                    ? 0
                    : CN_DIGITS.getOrDefault(text.substring(tenIndex + 1), 0);
            return tens * 10 + ones;
        }
        return 0;
    }

    private int countBracketedSegments(String text) {
        Matcher matcher = BRACKETED_TAG_PATTERN.matcher(text);
        int count = 0;
        while (matcher.find()) {
            count++;
        }
        return count;
    }

    private String extractBracketedTitleFallback(String prefix) {
        Matcher matcher = BRACKETED_TAG_PATTERN.matcher(prefix);
        String first = "";
        String last = "";
        int count = 0;
        while (matcher.find()) {
            String segment = matcher.group();
            String inner = segment.substring(1, segment.length() - 1)
                    .replace('.', ' ')
                    .replace('_', ' ')
                    .replace('-', ' ');
            inner = TAG_PATTERN.matcher(inner).replaceAll(" ").replaceAll("\\s+", " ").trim();
            if (inner.isEmpty() || inner.chars().allMatch(Character::isDigit)) {
                continue;
            }
            if (count == 0) {
                first = inner;
            }
            last = inner;
            count++;
        }
        // [SubGroup][Title] 场景取后面的标题段；仅有单段方括号时退回该段。
        return count >= 2 ? last : first;
    }

    private String removeExtension(String fileName) {
        int index = fileName.lastIndexOf('.');
        if (index <= 0) {
            return fileName;
        }
        return fileName.substring(0, index);
    }

    private String toDisplayTitle(String value) {
        StringBuilder result = new StringBuilder();
        for (String word : value.split(" ")) {
            if (word.isBlank()) {
                continue;
            }
            if (!result.isEmpty()) {
                result.append(' ');
            }
            result.append(word.substring(0, 1).toUpperCase(Locale.ROOT));
            if (word.length() > 1) {
                result.append(word.substring(1));
            }
        }
        return result.toString();
    }
}
