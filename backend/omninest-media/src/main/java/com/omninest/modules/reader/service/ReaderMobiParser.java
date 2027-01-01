package com.omninest.modules.reader.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.reader.service.model.ReaderCoverDraft;
import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import java.io.ByteArrayOutputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 纯 JVM 无 DRM MOBI / AZW3 (PalmDB + PalmDOC + MOBI/EXTH) 解析器。
 *
 * <p>支持解析无加密的 PalmDOC 未压缩与 LZ77 压缩正文、EXTH 结构化元数据
 * （作者/出版社/简介/ISBN/主题标签/语言/发行日期/封面偏移）与内嵌封面提取；
 * 若检测到 DRM 加密位（{@code encryptionType != 0}），立即抛出携带
 * {@code UNSUPPORTED_DRM_PROTECTED} 标识的业务异常明确告知用户。</p>
 *
 * @author OmniNest
 */
public final class ReaderMobiParser {

    public static final String DRM_ERROR_TAG = "UNSUPPORTED_DRM_PROTECTED";

    private static final int COMPRESSION_NONE = 1;
    private static final int COMPRESSION_PALMDOC = 2;
    private static final int COMPRESSION_HUFFCDIC = 17480;
    private static final int MAX_DECOMPRESSED_BYTES = 32 * 1024 * 1024;
    private static final int MAX_CHAPTER_CHARS = 30_000;

    private static final Pattern PAGE_BREAK_SPLIT = Pattern.compile(
            "(?i)<mbp:pagebreak\\b[^>]*+/?>|<div\\b[^>]*+page-break-before\\s*+:\\s*+always[^>]*+>");
    private static final Pattern BLOCK_BREAK = Pattern.compile(
            "(?i)</?(?:p|div|br|h[1-6]|li|blockquote|tr|hr)[^>]*+>");
    private static final Pattern HTML_TAG = Pattern.compile("<[^>]+>");

    private ReaderMobiParser() {
    }

    public record MobiChapter(
            String title,
            String htmlContent,
            int charCount
    ) {
    }

    public record MobiParseResult(
            String title,
            String author,
            ReaderExtractedMetadata metadata,
            ReaderCoverDraft cover,
            List<MobiChapter> chapters
    ) {
    }

    public static MobiParseResult parse(byte[] fileBytes, String fallbackFileName) {
        if (fileBytes == null || fileBytes.length < 86) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "MOBI/AZW3 文件头不完整");
        }
        ByteBuffer buf = ByteBuffer.wrap(fileBytes).order(ByteOrder.BIG_ENDIAN);

        // PalmDB 头部：0..31 名称，76..77 记录数，78 起每条 8 字节（4 字节偏移 + 4 字节属性）
        String pdbName = readNullTerminatedAscii(fileBytes, 0, 32);
        int recordCount = buf.getShort(76) & 0xFFFF;
        if (recordCount < 2 || 78 + recordCount * 8 > fileBytes.length) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "MOBI/AZW3 PalmDB 记录表损坏");
        }
        int[] offsets = new int[recordCount];
        for (int i = 0; i < recordCount; i++) {
            offsets[i] = buf.getInt(78 + i * 8);
            if (offsets[i] < 0 || offsets[i] > fileBytes.length) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "MOBI/AZW3 记录偏移越界");
            }
        }

        byte[] rec0 = sliceRecord(fileBytes, offsets, 0);
        if (rec0.length < 16) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "MOBI/AZW3 PalmDOC 头损坏");
        }
        ByteBuffer r0 = ByteBuffer.wrap(rec0).order(ByteOrder.BIG_ENDIAN);
        int compression = r0.getShort(0) & 0xFFFF;
        int textRecordCount = r0.getShort(8) & 0xFFFF;
        int encryptionType = r0.getShort(12) & 0xFFFF;

        if (encryptionType != 0) {
            throw new BusinessException(
                    ErrorCode.PARAM_ERROR,
                    DRM_ERROR_TAG + ": 该 MOBI/AZW3 文件受 DRM 加密保护，暂不支持解析");
        }
        if (compression == COMPRESSION_HUFFCDIC) {
            throw new BusinessException(
                    ErrorCode.PARAM_ERROR,
                    "该 MOBI 文件使用 HUFF/CDIC 压缩编码，暂不支持直接解析，建议转换为 EPUB");
        }
        if (compression != COMPRESSION_NONE && compression != COMPRESSION_PALMDOC) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的 MOBI/AZW3 压缩类型: " + compression);
        }

        Charset textCharset = StandardCharsets.UTF_8;
        String mobiFullTitle = null;
        int firstImageIndex = -1;
        int extraDataFlags = 0;
        ExthData exth = ExthData.EMPTY;

        if (rec0.length >= 132
                && rec0[16] == 'M' && rec0[17] == 'O' && rec0[18] == 'B' && rec0[19] == 'I') {
            int mobiHeaderLen = r0.getInt(20);
            int encodingCode = r0.getInt(28);
            textCharset = encodingCode == 1252 ? Charset.forName("windows-1252") : StandardCharsets.UTF_8;

            if (rec0.length >= 92) {
                int fullNameOffset = r0.getInt(84);
                int fullNameLen = r0.getInt(88);
                if (fullNameOffset > 0 && fullNameLen > 0
                        && fullNameOffset < rec0.length
                        && fullNameLen <= rec0.length - fullNameOffset) {
                    mobiFullTitle = new String(rec0, fullNameOffset, fullNameLen, textCharset).trim();
                }
            }
            if (rec0.length >= 112) {
                firstImageIndex = r0.getInt(108);
            }
            if (mobiHeaderLen >= 228 && rec0.length >= 244) {
                extraDataFlags = r0.getInt(240);
            }
            int exthFlags = rec0.length >= 132 ? r0.getInt(128) : 0;
            if ((exthFlags & 0x40) != 0 && mobiHeaderLen > 0
                    && rec0.length >= 28
                    && mobiHeaderLen <= rec0.length - 28) {
                exth = parseExth(rec0, 16 + mobiHeaderLen, textCharset);
            }
        }

        int readableTextRecords = Math.min(textRecordCount, recordCount - 1);
        ByteArrayOutputStream textOut = new ByteArrayOutputStream(Math.min(64 * 1024, fileBytes.length));
        for (int i = 1; i <= readableTextRecords; i++) {
            byte[] rawRec = sliceRecord(fileBytes, offsets, i);
            byte[] trimmed = trimExtraRecordData(rawRec, extraDataFlags);
            int remainingBudget = MAX_DECOMPRESSED_BYTES - textOut.size();
            if (remainingBudget <= 0) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "MOBI/AZW3 解压后正文超出安全体积上限");
            }
            byte[] decoded = compression == COMPRESSION_PALMDOC
                    ? decompressPalmDoc(trimmed, remainingBudget)
                    : trimmed;
            if (decoded.length > remainingBudget) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "MOBI/AZW3 解压后正文超出安全体积上限");
            }
            textOut.write(decoded, 0, decoded.length);
        }

        String rawText = textOut.toString(textCharset);
        String title = firstNonBlank(exth.title(), mobiFullTitle,
                firstNonBlank(pdbName, stripExtension(fallbackFileName), "未命名电子书"));
        String author = exth.author();
        ReaderCoverDraft cover = extractCover(fileBytes, offsets, firstImageIndex, exth.coverOffset());
        List<MobiChapter> chapters = buildChapters(rawText, title);

        ReaderExtractedMetadata metadata = new ReaderExtractedMetadata(
                title,
                author,
                ReaderMetadataSanitizer.sanitizeDescription(exth.description()),
                ReaderMetadataSanitizer.sanitizePublisher(exth.publisher()),
                ReaderMetadataSanitizer.normalizeLanguage(exth.language()),
                ReaderMetadataSanitizer.parseFlexibleDate(exth.publishDate()),
                null,
                ReaderMetadataSanitizer.sanitizeGenres(exth.subjects()),
                ReaderMetadataSanitizer.extractValidIsbn(exth.isbn() == null ? List.of() : List.of(exth.isbn())),
                null,
                null,
                null,
                "LOCAL_MOBI"
        );
        return new MobiParseResult(title, author, metadata, cover, chapters);
    }

    /**
     * 仅解析 Record 0（PalmDOC / MOBI / EXTH）快速提取元数据，不解压正文记录。
     */
    public static ReaderExtractedMetadata extractMetadataOnly(byte[] fileBytes, String fallbackFileName) {
        if (fileBytes == null || fileBytes.length < 86) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "无效的 MOBI/AZW3 文件（文件头过短）");
        }
        ByteBuffer header = ByteBuffer.wrap(fileBytes).order(ByteOrder.BIG_ENDIAN);
        String pdbName = readNullTerminatedAscii(fileBytes, 0, 32);
        int recordCount = header.getShort(76) & 0xFFFF;
        if (recordCount < 1 || 78 + recordCount * 8 > fileBytes.length) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "无效的 MOBI/AZW3 记录索引表");
        }
        int[] offsets = new int[recordCount];
        for (int i = 0; i < recordCount; i++) {
            int off = header.getInt(78 + i * 8);
            if (off < 0 || off > fileBytes.length || (i > 0 && off < offsets[i - 1])) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "无效的 MOBI/AZW3 记录偏移");
            }
            offsets[i] = off;
        }
        byte[] rec0 = sliceRecord(fileBytes, offsets, 0);
        if (rec0.length < 16) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "MOBI/AZW3 Record 0 头结构损坏");
        }
        ByteBuffer r0 = ByteBuffer.wrap(rec0).order(ByteOrder.BIG_ENDIAN);
        int encryptionType = r0.getShort(12) & 0xFFFF;
        if (encryptionType != 0) {
            throw new BusinessException(
                    ErrorCode.PARAM_ERROR,
                    DRM_ERROR_TAG + ": 该 MOBI/AZW3 文件受 DRM 加密保护，暂不支持解析");
        }
        Charset textCharset = StandardCharsets.UTF_8;
        String mobiFullTitle = null;
        ExthData exth = ExthData.EMPTY;
        if (rec0.length >= 132
                && rec0[16] == 'M' && rec0[17] == 'O' && rec0[18] == 'B' && rec0[19] == 'I') {
            int mobiHeaderLen = r0.getInt(20);
            int encodingCode = r0.getInt(28);
            textCharset = encodingCode == 1252 ? Charset.forName("windows-1252") : StandardCharsets.UTF_8;
            if (rec0.length >= 92) {
                int fullNameOffset = r0.getInt(84);
                int fullNameLen = r0.getInt(88);
                if (fullNameOffset > 0 && fullNameLen > 0
                        && fullNameOffset < rec0.length
                        && fullNameLen <= rec0.length - fullNameOffset) {
                    mobiFullTitle = new String(rec0, fullNameOffset, fullNameLen, textCharset).trim();
                }
            }
            int exthFlags = r0.getInt(128);
            if ((exthFlags & 0x40) != 0 && mobiHeaderLen > 0
                    && rec0.length >= 28
                    && mobiHeaderLen <= rec0.length - 28) {
                exth = parseExth(rec0, 16 + mobiHeaderLen, textCharset);
            }
        }
        String title = firstNonBlank(exth.title(), mobiFullTitle,
                firstNonBlank(pdbName, stripExtension(fallbackFileName), "未命名电子书"));
        return new ReaderExtractedMetadata(
                title,
                exth.author(),
                ReaderMetadataSanitizer.sanitizeDescription(exth.description()),
                ReaderMetadataSanitizer.sanitizePublisher(exth.publisher()),
                ReaderMetadataSanitizer.normalizeLanguage(exth.language()),
                ReaderMetadataSanitizer.parseFlexibleDate(exth.publishDate()),
                null,
                ReaderMetadataSanitizer.sanitizeGenres(exth.subjects()),
                ReaderMetadataSanitizer.extractValidIsbn(exth.isbn() == null ? List.of() : List.of(exth.isbn())),
                null,
                null,
                null,
                "LOCAL_MOBI"
        );
    }

    private static List<MobiChapter> buildChapters(String rawHtmlOrText, String bookTitle) {
        String cleaned = stripTagBlocks(stripTagBlocks(rawHtmlOrText, "script"), "style");
        String[] segments = PAGE_BREAK_SPLIT.split(cleaned);
        List<MobiChapter> chapters = new ArrayList<>();

        for (String segment : segments) {
            String trimmed = segment.trim();
            if (trimmed.isEmpty()) {
                continue;
            }
            String heading = extractFirstHeading(trimmed);
            String plainParagraphs = htmlToParagraphHtml(trimmed);
            String plainText = HTML_TAG.matcher(plainParagraphs).replaceAll(" ").replaceAll("\\s+", " ").trim();
            if (plainText.isEmpty()) {
                continue;
            }
            if (plainText.length() > MAX_CHAPTER_CHARS * 2) {
                appendChunkedChapters(chapters, plainParagraphs, heading, bookTitle);
            } else {
                String chapterTitle = heading != null && !heading.isBlank()
                        ? heading
                        : (chapters.isEmpty() ? bookTitle : "第 " + (chapters.size() + 1) + " 章");
                chapters.add(new MobiChapter(clampTitle(chapterTitle), plainParagraphs, plainText.length()));
            }
        }

        if (chapters.isEmpty()) {
            String fallbackHtml = htmlToParagraphHtml(cleaned);
            String plain = HTML_TAG.matcher(fallbackHtml).replaceAll(" ").replaceAll("\\s+", " ").trim();
            chapters.add(new MobiChapter(
                    clampTitle(bookTitle),
                    fallbackHtml.isEmpty() ? "<p></p>" : fallbackHtml,
                    Math.max(1, plain.length())
            ));
        }
        return chapters;
    }

    private static void appendChunkedChapters(
            List<MobiChapter> out,
            String paragraphHtml,
            String baseHeading,
            String bookTitle
    ) {
        String[] parts = paragraphHtml.split("(?<=</p>)");
        StringBuilder current = new StringBuilder();
        int currentChars = 0;
        int subIndex = 1;
        for (String part : parts) {
            String plain = HTML_TAG.matcher(part).replaceAll("").trim();
            if (currentChars > 0 && currentChars + plain.length() > MAX_CHAPTER_CHARS) {
                String label = (baseHeading != null && !baseHeading.isBlank() ? baseHeading : bookTitle)
                        + " (" + subIndex++ + ")";
                out.add(new MobiChapter(clampTitle(label), current.toString(), currentChars));
                current.setLength(0);
                currentChars = 0;
            }
            current.append(part);
            currentChars += plain.length();
        }
        if (currentChars > 0) {
            String label = subIndex == 1 && baseHeading != null && !baseHeading.isBlank()
                    ? baseHeading
                    : (baseHeading != null && !baseHeading.isBlank() ? baseHeading : bookTitle) + " (" + subIndex + ")";
            out.add(new MobiChapter(clampTitle(label), current.toString(), currentChars));
        }
    }

    /**
     * 线性扫描剔除 script/style 区块，避免恶意未闭合标签触发 `.*?` 回溯导致 O(N^2) ReDoS。
     */
    private static String stripTagBlocks(String html, String tagName) {
        if (html == null || html.isEmpty()) {
            return "";
        }
        String lower = html.toLowerCase(Locale.ROOT);
        String openPrefix = "<" + tagName;
        String closeTag = "</" + tagName;
        int first = lower.indexOf(openPrefix);
        if (first < 0) {
            return html;
        }
        StringBuilder out = new StringBuilder(html.length());
        int cursor = 0;
        while (cursor < html.length()) {
            int start = lower.indexOf(openPrefix, cursor);
            if (start < 0) {
                out.append(html, cursor, html.length());
                break;
            }
            int afterName = start + openPrefix.length();
            if (afterName < html.length() && Character.isLetterOrDigit(html.charAt(afterName))) {
                out.append(html, cursor, afterName);
                cursor = afterName;
                continue;
            }
            int openEnd = html.indexOf('>', afterName);
            if (openEnd < 0) {
                out.append(html, cursor, html.length());
                break;
            }
            out.append(html, cursor, start);
            int closeStart = lower.indexOf(closeTag, openEnd + 1);
            if (closeStart < 0) {
                break;
            }
            int closeEnd = html.indexOf('>', closeStart + closeTag.length());
            if (closeEnd < 0) {
                break;
            }
            cursor = closeEnd + 1;
        }
        return out.toString();
    }

    /**
     * 线性扫描提取首个 h1..h3 标题文本，避免未闭合标题标签引发正则二次回溯。
     */
    private static String extractFirstHeading(String html) {
        String lower = html.toLowerCase(Locale.ROOT);
        int cursor = 0;
        while (cursor < html.length()) {
            int open = lower.indexOf("<h", cursor);
            if (open < 0 || open + 3 >= html.length()) {
                return null;
            }
            char level = lower.charAt(open + 2);
            char next = lower.charAt(open + 3);
            if (level < '1' || level > '3' || (next != '>' && !Character.isWhitespace(next))) {
                cursor = open + 2;
                continue;
            }
            int openEnd = html.indexOf('>', open + 3);
            if (openEnd < 0) {
                return null;
            }
            String closeTag = "</h" + level + ">";
            int close = lower.indexOf(closeTag, openEnd + 1);
            if (close < 0) {
                return null;
            }
            String inner = html.substring(openEnd + 1, Math.min(close, openEnd + 1 + 1024));
            String text = decodeHtmlEntities(HTML_TAG.matcher(inner).replaceAll(" "))
                    .replaceAll("\\s+", " ")
                    .trim();
            if (!text.isEmpty() && text.length() <= 120) {
                return text;
            }
            cursor = close + closeTag.length();
        }
        return null;
    }

    private static String htmlToParagraphHtml(String html) {
        String withBreaks = BLOCK_BREAK.matcher(html).replaceAll("\n");
        String stripped = HTML_TAG.matcher(withBreaks).replaceAll("");
        String decoded = decodeHtmlEntities(stripped);
        StringBuilder out = new StringBuilder(decoded.length() + 128);
        for (String line : decoded.split("\n")) {
            String p = line.strip();
            if (!p.isEmpty()) {
                out.append("<p>").append(escapeHtml(p)).append("</p>\n");
            }
        }
        return out.toString();
    }

    private static ReaderCoverDraft extractCover(
            byte[] fileBytes,
            int[] offsets,
            int firstImageIndex,
            Integer coverOffset
    ) {
        if (firstImageIndex <= 0 || coverOffset == null || coverOffset < 0) {
            return null;
        }
        int targetRecord = firstImageIndex + coverOffset;
        if (targetRecord < 0 || targetRecord >= offsets.length) {
            return null;
        }
        byte[] img = sliceRecord(fileBytes, offsets, targetRecord);
        if (img.length < 16) {
            return null;
        }
        String mime = detectImageMime(img);
        if (mime == null) {
            return null;
        }
        String ext = switch (mime) {
            case "image/png" -> ".png";
            case "image/gif" -> ".gif";
            case "image/webp" -> ".webp";
            default -> ".jpg";
        };
        return new ReaderCoverDraft(img, mime, "cover" + ext);
    }

    private static String detectImageMime(byte[] bytes) {
        if (bytes.length >= 3 && bytes[0] == (byte) 0xFF && bytes[1] == (byte) 0xD8 && bytes[2] == (byte) 0xFF) {
            return "image/jpeg";
        }
        if (bytes.length >= 8 && bytes[0] == (byte) 0x89 && bytes[1] == 'P' && bytes[2] == 'N' && bytes[3] == 'G') {
            return "image/png";
        }
        if (bytes.length >= 6 && bytes[0] == 'G' && bytes[1] == 'I' && bytes[2] == 'F') {
            return "image/gif";
        }
        if (bytes.length >= 12 && bytes[0] == 'R' && bytes[1] == 'I' && bytes[2] == 'F' && bytes[3] == 'F'
                && bytes[8] == 'W' && bytes[9] == 'E' && bytes[10] == 'B' && bytes[11] == 'P') {
            return "image/webp";
        }
        return null;
    }

    private static ExthData parseExth(byte[] rec0, int exthOffset, Charset charset) {
        if (exthOffset + 12 > rec0.length
                || rec0[exthOffset] != 'E' || rec0[exthOffset + 1] != 'X'
                || rec0[exthOffset + 2] != 'T' || rec0[exthOffset + 3] != 'H') {
            return ExthData.EMPTY;
        }
        ByteBuffer buf = ByteBuffer.wrap(rec0).order(ByteOrder.BIG_ENDIAN);
        int recordCount = buf.getInt(exthOffset + 8);
        int pos = exthOffset + 12;

        String title = null;
        String author = null;
        String publisher = null;
        String description = null;
        String isbn = null;
        String language = null;
        String publishDate = null;
        Integer coverOffset = null;
        List<String> subjects = new ArrayList<>();

        for (int i = 0; i < recordCount && pos <= rec0.length - 8; i++) {
            int type = buf.getInt(pos);
            int len = buf.getInt(pos + 4);
            if (len < 8 || len > rec0.length - pos) {
                break;
            }
            int dataLen = len - 8;
            int dataPos = pos + 8;
            switch (type) {
                case 100 -> author = firstNonBlank(author, new String(rec0, dataPos, dataLen, charset).trim(), null);
                case 101 -> publisher = firstNonBlank(publisher, new String(rec0, dataPos, dataLen, charset).trim(), null);
                case 103 -> description = firstNonBlank(description, new String(rec0, dataPos, dataLen, charset).trim(), null);
                case 104 -> isbn = firstNonBlank(isbn, new String(rec0, dataPos, dataLen, charset).trim(), null);
                case 105 -> {
                    String s = new String(rec0, dataPos, dataLen, charset).trim();
                    if (!s.isEmpty()) {
                        subjects.add(s);
                    }
                }
                case 106 -> publishDate = firstNonBlank(publishDate, new String(rec0, dataPos, dataLen, charset).trim(), null);
                case 201 -> {
                    if (dataLen == 4) {
                        coverOffset = buf.getInt(dataPos);
                    }
                }
                case 503 -> title = firstNonBlank(title, new String(rec0, dataPos, dataLen, charset).trim(), null);
                case 524 -> language = firstNonBlank(language, new String(rec0, dataPos, dataLen, charset).trim(), null);
                default -> {
                    // 忽略其它 EXTH 扩展字段
                }
            }
            pos += len;
        }
        return new ExthData(title, author, publisher, description, isbn, language, publishDate, coverOffset, subjects);
    }

    /**
     * PalmDOC LZ77 解压算法（O(N) 线性缓冲，带严格输出字节上限防压缩炸弹）。
     */
    static byte[] decompressPalmDoc(byte[] input) {
        return decompressPalmDoc(input, MAX_DECOMPRESSED_BYTES);
    }

    static byte[] decompressPalmDoc(byte[] input, int maxOutputBytes) {
        byte[] out = new byte[Math.min(Math.max(256, input.length * 2), Math.max(256, maxOutputBytes))];
        int outLen = 0;
        int i = 0;
        while (i < input.length) {
            int c = input[i++] & 0xFF;
            if (c == 0x00 || (c >= 0x09 && c <= 0x7F)) {
                out = ensureCapacity(out, outLen + 1, maxOutputBytes);
                out[outLen++] = (byte) c;
            } else if (c >= 0x01 && c <= 0x08) {
                int count = Math.min(c, input.length - i);
                out = ensureCapacity(out, outLen + count, maxOutputBytes);
                System.arraycopy(input, i, out, outLen, count);
                outLen += count;
                i += count;
            } else if (c >= 0xC0) {
                out = ensureCapacity(out, outLen + 2, maxOutputBytes);
                out[outLen++] = ' ';
                out[outLen++] = (byte) (c ^ 0x80);
            } else {
                // 0x80..0xBF: 2-byte distance-length back-reference
                if (i >= input.length) {
                    break;
                }
                int next = input[i++] & 0xFF;
                int pair = ((c << 8) | next) & 0x3FFF;
                int distance = pair >> 3;
                int length = (pair & 0x07) + 3;
                if (distance <= 0 || distance > outLen) {
                    continue;
                }
                out = ensureCapacity(out, outLen + length, maxOutputBytes);
                for (int k = 0; k < length; k++) {
                    out[outLen] = out[outLen - distance];
                    outLen++;
                }
            }
        }
        return Arrays.copyOf(out, outLen);
    }

    private static byte[] ensureCapacity(byte[] buffer, int needed, int maxOutputBytes) {
        if (needed > maxOutputBytes) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "MOBI/AZW3 解压后正文超出安全体积上限");
        }
        if (needed <= buffer.length) {
            return buffer;
        }
        int nextCap = Math.min(maxOutputBytes, Math.max(needed, buffer.length * 2));
        return Arrays.copyOf(buffer, nextCap);
    }

    /**
     * 剥离 MOBI 记录尾部的多字节重叠或附加标记（由 extraDataFlags 位掩码指示）。
     */
    private static byte[] trimExtraRecordData(byte[] record, int extraFlags) {
        if (extraFlags == 0 || record.length == 0) {
            return record;
        }
        int end = record.length;
        int flags = extraFlags >> 1;
        while (flags != 0 && end > 0) {
            if ((flags & 1) != 0) {
                int trailLen = readTrailingVarInt(record, end);
                if (trailLen > 0 && trailLen < end) {
                    end -= trailLen;
                }
            }
            flags >>= 1;
        }
        if ((extraFlags & 1) != 0 && end > 0) {
            int overlap = (record[end - 1] & 0x03) + 1;
            if (overlap < end) {
                end -= overlap;
            }
        }
        if (end == record.length) {
            return record;
        }
        byte[] trimmed = new byte[end];
        System.arraycopy(record, 0, trimmed, 0, end);
        return trimmed;
    }

    private static int readTrailingVarInt(byte[] data, int end) {
        int value = 0;
        int shift = 0;
        int pos = end - 1;
        while (pos >= 0 && shift < 28) {
            int b = data[pos--] & 0xFF;
            value |= (b & 0x7F) << shift;
            shift += 7;
            if ((b & 0x80) != 0) {
                break;
            }
        }
        return value;
    }

    private static byte[] sliceRecord(byte[] fileBytes, int[] offsets, int index) {
        int start = offsets[index];
        int end = (index + 1 < offsets.length) ? offsets[index + 1] : fileBytes.length;
        if (end < start) {
            return new byte[0];
        }
        byte[] slice = new byte[end - start];
        System.arraycopy(fileBytes, start, slice, 0, slice.length);
        return slice;
    }

    private static String readNullTerminatedAscii(byte[] bytes, int offset, int maxLen) {
        int len = 0;
        while (len < maxLen && offset + len < bytes.length && bytes[offset + len] != 0) {
            len++;
        }
        return new String(bytes, offset, len, StandardCharsets.US_ASCII).trim();
    }

    private static String decodeHtmlEntities(String input) {
        return input.replace("&nbsp;", " ")
                .replace("&amp;", "&")
                .replace("&lt;", "<")
                .replace("&gt;", ">")
                .replace("&quot;", "\"")
                .replace("&#39;", "'")
                .replace("&apos;", "'");
    }

    private static String escapeHtml(String input) {
        return input.replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;");
    }

    private static String stripExtension(String name) {
        if (name == null || name.isBlank()) {
            return "未命名电子书";
        }
        return name.replaceFirst("(?i)\\.(mobi|azw3)$", "").trim();
    }

    private static String firstNonBlank(String a, String b, String c) {
        if (a != null && !a.isBlank()) {
            return a.trim();
        }
        if (b != null && !b.isBlank()) {
            return b.trim();
        }
        return c == null ? null : c.trim();
    }

    private static String clampTitle(String title) {
        if (title == null || title.isBlank()) {
            return "正文";
        }
        return title.length() <= 200 ? title : title.substring(0, 200);
    }

    private record ExthData(
            String title,
            String author,
            String publisher,
            String description,
            String isbn,
            String language,
            String publishDate,
            Integer coverOffset,
            List<String> subjects
    ) {
        private static final ExthData EMPTY = new ExthData(null, null, null, null, null, null, null, null, List.of());
    }
}
