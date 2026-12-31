package com.omninest.modules.reader.service;

import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.commonmark.Extension;
import org.commonmark.ext.gfm.tables.TablesExtension;
import org.commonmark.node.Node;
import org.commonmark.parser.Parser;
import org.commonmark.renderer.html.HtmlRenderer;

/**
 * 纯 JVM Markdown（`.md` / `.markdown`）电子书解析器。
 *
 * <p>基于 CommonMark + GFM 表格扩展：提取可选 YAML Frontmatter 元数据，
 * 在正确忽略围栏代码块（``` / ~~~）的前提下按一级/二级 ATX 标题切分章节，
 * 并将各节渲染为干净的安全 HTML（禁用原始内联 HTML 以防 XSS），供阅读器全套能力直接复用。</p>
 *
 * @author OmniNest
 */
public final class ReaderMarkdownParser {

    private static final Pattern ATX_HEADING = Pattern.compile("^(#{1,2})\\s+(.+?)\\s*#*\\s*$");
    private static final Pattern HTML_TAG_STRIP = Pattern.compile("<[^>]+>");
    private static final List<Extension> EXTENSIONS = List.of(TablesExtension.create());
    private static final Parser PARSER = Parser.builder().extensions(EXTENSIONS).build();
    private static final HtmlRenderer HTML_RENDERER = HtmlRenderer.builder()
            .extensions(EXTENSIONS)
            .escapeHtml(true)
            .sanitizeUrls(true)
            .build();

    private ReaderMarkdownParser() {
    }

    public record MarkdownChapter(
            String title,
            int level,
            String htmlContent,
            int charCount
    ) {
    }

    public record MarkdownParseResult(
            String title,
            String author,
            ReaderExtractedMetadata metadata,
            List<MarkdownChapter> chapters
    ) {
    }

    public static MarkdownParseResult parse(String rawMarkdown, String fallbackFileName) {
        String normalized = rawMarkdown == null ? "" : rawMarkdown.replace("\r\n", "\n").replace("\r", "\n");
        if (normalized.startsWith("\uFEFF")) {
            normalized = normalized.substring(1);
        }

        FrontmatterSplit split = extractFrontmatter(normalized);
        Map<String, String> fm = split.fields();
        String body = split.body();

        List<RawSection> rawSections = splitSections(body);
        String defaultTitle = stripExtension(fallbackFileName);
        String title = firstNonBlank(fm.get("title"), inferTitleFromSections(rawSections), defaultTitle);
        String author = firstNonBlank(fm.get("author"), null, null);
        String description = ReaderMetadataSanitizer.sanitizeDescription(fm.get("description"));
        String language = ReaderMetadataSanitizer.normalizeLanguage(fm.get("language"));
        LocalDate releaseDate = ReaderMetadataSanitizer.parseFlexibleDate(fm.get("date"));
        List<String> genres = parseTags(fm.get("tags"));

        List<MarkdownChapter> chapters = new ArrayList<>();
        for (RawSection section : rawSections) {
            String sectionMd = section.markdown().trim();
            if (sectionMd.isEmpty() && section.title().isBlank()) {
                continue;
            }
            List<String> mdChunks = splitOversizedMarkdown(sectionMd, 120_000);
            for (int chunkIdx = 0; chunkIdx < mdChunks.size(); chunkIdx++) {
                Node doc = PARSER.parse(mdChunks.get(chunkIdx));
                String html = HTML_RENDERER.render(doc).trim();
                String plain = HTML_TAG_STRIP.matcher(html).replaceAll(" ").replaceAll("\\s+", " ").trim();
                if (html.isEmpty() && plain.isEmpty()) {
                    continue;
                }
                String baseTitle = section.title().isBlank()
                        ? (chapters.isEmpty() ? title : "第 " + (chapters.size() + 1) + " 节")
                        : section.title();
                String chapterTitle = mdChunks.size() > 1
                        ? baseTitle + "（" + (chunkIdx + 1) + "/" + mdChunks.size() + "）"
                        : baseTitle;
                chapters.add(new MarkdownChapter(
                        clampTitle(chapterTitle),
                        section.level(),
                        html,
                        Math.max(1, plain.length())
                ));
            }
        }

        if (chapters.isEmpty()) {
            List<String> mdChunks = splitOversizedMarkdown(body, 120_000);
            for (int i = 0; i < mdChunks.size(); i++) {
                Node doc = PARSER.parse(mdChunks.get(i));
                String html = HTML_RENDERER.render(doc).trim();
                String plain = HTML_TAG_STRIP.matcher(html).replaceAll(" ").replaceAll("\\s+", " ").trim();
                String chapterTitle = mdChunks.size() > 1 ? title + "（" + (i + 1) + "/" + mdChunks.size() + "）" : title;
                chapters.add(new MarkdownChapter(
                        clampTitle(chapterTitle),
                        0,
                        html.isEmpty() ? "<p></p>" : html,
                        Math.max(1, plain.length())
                ));
            }
        }

        ReaderExtractedMetadata metadata = new ReaderExtractedMetadata(
                title,
                author,
                description,
                null,
                language,
                releaseDate,
                null,
                genres,
                null,
                null,
                null,
                null,
                "LOCAL_MD"
        );
        return new MarkdownParseResult(title, author, metadata, chapters);
    }

    private static List<String> splitOversizedMarkdown(String markdown, int maxChars) {
        if (markdown == null || markdown.length() <= maxChars) {
            return List.of(markdown == null ? "" : markdown);
        }
        List<String> chunks = new ArrayList<>();
        int start = 0;
        int len = markdown.length();
        while (start < len) {
            int end = Math.min(start + maxChars, len);
            if (end < len) {
                int paraBreak = markdown.lastIndexOf("\n\n", end);
                if (paraBreak > start + maxChars / 2) {
                    end = paraBreak + 2;
                } else {
                    int lineBreak = markdown.lastIndexOf('\n', end);
                    if (lineBreak > start + maxChars / 2) {
                        end = lineBreak + 1;
                    }
                }
            }
            chunks.add(markdown.substring(start, end));
            start = end;
        }
        return chunks;
    }

    private static List<RawSection> splitSections(String body) {
        String[] lines = body.split("\n", -1);
        List<RawSection> sections = new ArrayList<>();
        String currentTitle = "";
        int currentLevel = 0;
        StringBuilder currentBody = new StringBuilder();
        boolean inFence = false;
        char fenceChar = 0;

        for (String line : lines) {
            String trimmed = line.trim();
            if (!inFence && (trimmed.startsWith("```") || trimmed.startsWith("~~~"))) {
                inFence = true;
                fenceChar = trimmed.charAt(0);
                currentBody.append(line).append('\n');
                continue;
            }
            if (inFence) {
                currentBody.append(line).append('\n');
                final char expectedFence = fenceChar;
                if (trimmed.length() >= 3 && trimmed.charAt(0) == expectedFence
                        && trimmed.chars().allMatch(c -> c == expectedFence)) {
                    inFence = false;
                }
                continue;
            }

            Matcher heading = ATX_HEADING.matcher(trimmed);
            if (heading.matches()) {
                if (!currentTitle.isBlank() || !currentBody.toString().isBlank()) {
                    sections.add(new RawSection(currentTitle, currentLevel, currentBody.toString()));
                }
                int hashes = heading.group(1).length();
                currentTitle = heading.group(2).trim();
                currentLevel = hashes == 1 ? 0 : 1;
                currentBody.setLength(0);
                continue;
            }
            currentBody.append(line).append('\n');
        }

        if (!currentTitle.isBlank() || !currentBody.toString().isBlank()) {
            sections.add(new RawSection(currentTitle, currentLevel, currentBody.toString()));
        }
        return sections;
    }

    private static FrontmatterSplit extractFrontmatter(String text) {
        if (!text.startsWith("---\n")) {
            return new FrontmatterSplit(Map.of(), text);
        }
        int end = text.indexOf("\n---\n", 4);
        if (end < 0) {
            return new FrontmatterSplit(Map.of(), text);
        }
        String block = text.substring(4, end);
        Map<String, String> fields = new LinkedHashMap<>();
        for (String line : block.split("\n")) {
            int colon = line.indexOf(':');
            if (colon <= 0) {
                continue;
            }
            String key = line.substring(0, colon).trim().toLowerCase(Locale.ROOT);
            String value = line.substring(colon + 1).trim();
            if ((value.startsWith("\"") && value.endsWith("\""))
                    || (value.startsWith("'") && value.endsWith("'"))) {
                value = value.substring(1, value.length() - 1).trim();
            }
            if (!value.isEmpty()) {
                fields.putIfAbsent(key, value);
            }
        }
        return new FrontmatterSplit(fields, text.substring(end + 5));
    }

    private static List<String> parseTags(String raw) {
        if (raw == null || raw.isBlank()) {
            return List.of();
        }
        String cleaned = raw.trim();
        if (cleaned.startsWith("[") && cleaned.endsWith("]")) {
            cleaned = cleaned.substring(1, cleaned.length() - 1);
        }
        List<String> tags = new ArrayList<>();
        for (String part : cleaned.split("[,，;；]")) {
            String t = part.trim().replaceAll("^['\"]|['\"]$", "").trim();
            if (!t.isEmpty()) {
                tags.add(t);
            }
        }
        return ReaderMetadataSanitizer.sanitizeGenres(tags);
    }

    private static String inferTitleFromSections(List<RawSection> sections) {
        for (RawSection s : sections) {
            if (!s.title().isBlank()) {
                return s.title();
            }
        }
        return null;
    }

    private static String stripExtension(String name) {
        if (name == null || name.isBlank()) {
            return "未命名文档";
        }
        return name.replaceFirst("(?i)\\.(md|markdown)$", "").trim();
    }

    private static String firstNonBlank(String a, String b, String c) {
        if (a != null && !a.isBlank()) {
            return a.trim();
        }
        if (b != null && !b.isBlank()) {
            return b.trim();
        }
        return c == null ? "未命名文档" : c.trim();
    }

    private static String clampTitle(String title) {
        if (title == null || title.isBlank()) {
            return "正文";
        }
        return title.length() <= 200 ? title : title.substring(0, 200);
    }

    private record RawSection(String title, int level, String markdown) {
    }

    private record FrontmatterSplit(Map<String, String> fields, String body) {
    }
}
