package com.omninest.modules.reader.service;

import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.service.ComicEpubParser.EpubManifestItem;
import com.omninest.modules.reader.service.ComicEpubParser.EpubParseResult;
import com.omninest.modules.reader.service.ComicEpubParser.EpubSpineItem;
import com.omninest.modules.reader.service.ComicEpubParser.EpubTocEntry;
import com.omninest.modules.reader.service.ReaderEpubArchiveStager.StagedArchive;
import com.omninest.modules.reader.service.model.ReaderCoverDraft;
import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.Charset;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.Enumeration;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.zip.ZipEntry;
import java.util.zip.ZipException;
import java.util.zip.ZipFile;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.w3c.dom.Document;

/**
 * 存量条目本地内嵌与同目录旁挂元数据提取服务（EPUB / CBZ / CB7 / ZIP / PDF / TXT / MD / MOBI / AZW3）。
 *
 * <p>严格在事务外执行所有文件读取与解包，仅通过 {@link FileMetadataQueryService} 与
 * {@link FileQueryService} 访问已授权文件节点，严禁直接拼接宿主机路径。</p>
 */
@Slf4j
@Service
public class ReaderLocalMetadataExtractorService {

    private static final Charset GB18030 = Charset.forName("GB18030");
    private static final int MAX_SIDECAR_BYTES = 256 * 1024;
    private static final int MAX_SIDECAR_COVER_BYTES = 10 * 1024 * 1024;
    private static final int MAX_TXT_PREAMBLE_CHARS = 4096;

    private final FileMetadataQueryService fileMetadataQueryService;
    private final FileQueryService fileQueryService;
    private final ReaderEpubArchiveStager archiveStager;
    private final ReaderArchiveSafetyPolicy archiveSafetyPolicy;
    private final ReaderPdfMetadataService pdfMetadataService;
    private final TxtContentDecoder txtContentDecoder;
    private final ReaderRuntimeConfigService runtimeConfigService;
    private final ReaderCoverExtractionService coverExtractionService;

    @Autowired
    public ReaderLocalMetadataExtractorService(
            FileMetadataQueryService fileMetadataQueryService,
            FileQueryService fileQueryService,
            ReaderEpubArchiveStager archiveStager,
            ReaderArchiveSafetyPolicy archiveSafetyPolicy,
            ReaderPdfMetadataService pdfMetadataService,
            TxtContentDecoder txtContentDecoder,
            ReaderRuntimeConfigService runtimeConfigService,
            ReaderCoverExtractionService coverExtractionService
    ) {
        this.fileMetadataQueryService = fileMetadataQueryService;
        this.fileQueryService = fileQueryService;
        this.archiveStager = archiveStager;
        this.archiveSafetyPolicy = archiveSafetyPolicy;
        this.pdfMetadataService = pdfMetadataService;
        this.txtContentDecoder = txtContentDecoder;
        this.runtimeConfigService = runtimeConfigService;
        this.coverExtractionService = coverExtractionService;
    }

    /** 兼容既有单测的七参构造。 */
    public ReaderLocalMetadataExtractorService(
            FileMetadataQueryService fileMetadataQueryService,
            FileQueryService fileQueryService,
            ReaderEpubArchiveStager archiveStager,
            ReaderArchiveSafetyPolicy archiveSafetyPolicy,
            ReaderPdfMetadataService pdfMetadataService,
            TxtContentDecoder txtContentDecoder,
            ReaderRuntimeConfigService runtimeConfigService
    ) {
        this(fileMetadataQueryService, fileQueryService, archiveStager, archiveSafetyPolicy,
                pdfMetadataService, txtContentDecoder, runtimeConfigService, null);
    }

    /**
     * 在事务外提取指定阅读条目的本地内嵌元数据（含可选同目录旁挂 metadata.opf / ComicInfo.xml）。
     */
    public ReaderExtractedMetadata extractForItem(ReaderItem item) {
        if (item == null || item.getFileNodeId() == null) {
            return null;
        }
        FileDescriptor fileNode = fileMetadataQueryService.findActiveById(item.getFileNodeId()).orElse(null);
        if (fileNode == null) {
            return null;
        }
        String type = item.getItemType() == null ? "" : item.getItemType().toUpperCase(Locale.ROOT);
        ReaderExtractedMetadata embedded = switch (type) {
            case "EPUB" -> extractEpub(fileNode);
            case "CBZ", "ZIP" -> extractZipComicInfo(fileNode);
            case "CB7" -> extractCb7ComicInfo(fileNode);
            case "PDF" -> extractPdf(fileNode);
            case "TXT" -> extractTxt(fileNode);
            case "MD" -> extractMarkdown(fileNode);
            case "MOBI", "AZW3" -> extractMobi(fileNode);
            default -> null;
        };
        ReaderExtractedMetadata sidecar = extractSiblingSidecar(fileNode);
        if (item.getCoverFileId() == null && coverExtractionService != null) {
            ReaderCoverDraft siblingCover = extractSiblingCover(fileNode);
            if (siblingCover != null) {
                try {
                    coverExtractionService.storeIfAbsent(item.getId(), siblingCover);
                } catch (RuntimeException exception) {
                    log.debug("旁挂封面自动保存失败: itemId={}, err={}", item.getId(), exception.getMessage());
                }
            }
        }
        return combineEmbeddedAndSidecar(embedded, sidecar);
    }

    private ReaderExtractedMetadata extractEpub(FileDescriptor fileNode) {
        try (StagedArchive staged = archiveStager.stage(fileNode);
             EpubArchive archive = new EpubArchive(staged.path(), archiveSafetyPolicy)) {
            ComicEpubParser parser = new ComicEpubParser();
            EpubParseResult result = parser.parseMetadata(archive);
            if (result == null) {
                return null;
            }
            ReaderExtractedMetadata metadata = result.metadata();
            if ((metadata.description() == null || metadata.description().isBlank())
                    && runtimeConfigService.extractIntroChapterEnabled()) {
                String intro = extractIntroFromEpub(archive, result);
                if (intro != null) {
                    metadata = metadata.withDescription(intro);
                }
            }
            return metadata;
        } catch (IOException | RuntimeException exception) {
            log.debug("本地 EPUB 元数据提取失败: fileId={}, err={}", fileNode.id(), exception.getMessage());
            return null;
        }
    }

    private String extractIntroFromEpub(EpubArchive archive, EpubParseResult result) {
        Map<String, String> tocTitleByPath = new HashMap<>();
        collectTocTitles(result.toc(), tocTitleByPath);
        int inspected = 0;
        for (EpubSpineItem spineItem : result.spine()) {
            if (!spineItem.linear()) {
                continue;
            }
            EpubManifestItem manifestItem = result.manifest().get(spineItem.idref());
            if (manifestItem == null) {
                continue;
            }
            String href = stripFragment(manifestItem.href());
            String title = tocTitleByPath.get(href);
            inspected++;
            if (ReaderMetadataSanitizer.isIntroChapterTitle(title)) {
                String xhtml = archive.readSmallText(href);
                if (xhtml != null && !xhtml.isBlank()) {
                    String body = extractBodyFragment(xhtml);
                    String cleaned = ReaderMetadataSanitizer.sanitizeDescription(body);
                    if (cleaned != null && cleaned.length() >= 30 && cleaned.length() <= 1800) {
                        return cleaned;
                    }
                }
            }
            if (inspected >= 3) {
                break;
            }
        }
        return null;
    }

    private void collectTocTitles(List<EpubTocEntry> entries, Map<String, String> out) {
        if (entries == null) {
            return;
        }
        for (EpubTocEntry entry : entries) {
            if (entry.href() != null && entry.title() != null && !entry.title().isBlank()) {
                out.putIfAbsent(stripFragment(entry.href()), entry.title().trim());
            }
            collectTocTitles(entry.children(), out);
        }
    }

    private ReaderExtractedMetadata extractZipComicInfo(FileDescriptor fileNode) {
        try (StagedArchive staged = archiveStager.stage(fileNode)) {
            try {
                return readComicInfo(staged, StandardCharsets.UTF_8);
            } catch (IllegalArgumentException | ZipException ignored) {
                return readComicInfo(staged, GB18030);
            }
        } catch (IOException | RuntimeException exception) {
            log.debug("本地 CBZ ComicInfo 提取失败: fileId={}, err={}", fileNode.id(), exception.getMessage());
            return null;
        }
    }

    private ReaderExtractedMetadata readComicInfo(StagedArchive staged, Charset charset) throws IOException {
        // 使用 ZipFile 走中央目录索引定位 ComicInfo.xml 并接入压缩包安全策略，
        // 避免 ZipInputStream 跳过前序巨型条目时在 API/Worker 线程触发无界解压 CPU DoS。
        try (ZipFile zipFile = new ZipFile(staged.path().toFile(), charset)) {
            archiveSafetyPolicy.validateZipFile(zipFile);
            ReaderArchiveSafetyPolicy.ArchiveReadSession session = archiveSafetyPolicy.newReadSession();
            Enumeration<? extends ZipEntry> entries = zipFile.entries();
            while (entries.hasMoreElements()) {
                ZipEntry entry = entries.nextElement();
                if (entry.isDirectory()) {
                    continue;
                }
                String name = entry.getName().replace('\\', '/');
                int slash = name.lastIndexOf('/');
                String base = slash < 0 ? name : name.substring(slash + 1);
                if (!"comicinfo.xml".equalsIgnoreCase(base)) {
                    continue;
                }
                int maxBytes = 128 * 1024;
                ReaderArchiveSafetyPolicy.EntryReadGuard guard = session.beginEntry(entry, maxBytes);
                try (InputStream raw = zipFile.getInputStream(entry);
                     InputStream guarded = archiveSafetyPolicy.wrapEntryStream(raw, entry, guard)) {
                    byte[] bytes = guarded.readNBytes(maxBytes);
                    return ReaderMetadataSanitizer.parseComicInfoXml(decodeText(bytes));
                }
            }
        }
        return null;
    }

    private ReaderExtractedMetadata extractCb7ComicInfo(FileDescriptor fileNode) {
        try (StagedArchive staged = archiveStager.stage(fileNode)) {
            return new ReaderCb7ArchiveSupport(archiveSafetyPolicy).extractComicInfo(staged.path());
        } catch (RuntimeException exception) {
            log.debug("本地 CB7 ComicInfo 提取失败: fileId={}, err={}", fileNode.id(), exception.getMessage());
            return null;
        }
    }

    private ReaderExtractedMetadata extractMarkdown(FileDescriptor fileNode) {
        try (FileContentStream stream = fileQueryService.openOwnedFileContent(
                fileNode.ownerUserId(), fileNode.id());
             InputStream in = stream.inputStream()) {
            byte[] bytes = in.readNBytes(2 * 1024 * 1024);
            return ReaderMarkdownParser.parse(decodeText(bytes), fileNode.name()).metadata();
        } catch (IOException | RuntimeException exception) {
            log.debug("本地 Markdown 元数据提取失败: fileId={}, err={}", fileNode.id(), exception.getMessage());
            return null;
        }
    }

    private ReaderExtractedMetadata extractMobi(FileDescriptor fileNode) {
        try (FileContentStream stream = fileQueryService.openOwnedFileContent(
                fileNode.ownerUserId(), fileNode.id());
             InputStream in = stream.inputStream()) {
            byte[] bytes = in.readNBytes(32 * 1024 * 1024);
            return ReaderMobiParser.extractMetadataOnly(bytes, fileNode.name());
        } catch (IOException | RuntimeException exception) {
            log.debug("本地 MOBI/AZW3 元数据提取失败: fileId={}, err={}", fileNode.id(), exception.getMessage());
            return null;
        }
    }

    private ReaderExtractedMetadata extractPdf(FileDescriptor fileNode) {
        ReaderPdfMetadataService.PdfMetadata extracted = pdfMetadataService.extract(fileNode, false);
        return extracted == null ? null : extracted.metadata();
    }

    private ReaderExtractedMetadata extractTxt(FileDescriptor fileNode) {
        try {
            Charset charset = txtContentDecoder.detectCharset(fileNode);
            StringBuilder preamble = new StringBuilder();
            try (TxtContentDecoder.TxtLineCursor cursor = txtContentDecoder.openCursor(fileNode, charset)) {
                TxtContentDecoder.TxtLine line;
                while ((line = cursor.next()) != null && preamble.length() < MAX_TXT_PREAMBLE_CHARS) {
                    String normalized = line.text().strip();
                    if (normalized.matches("^(第.{1,24}[章回节卷篇]|(?i:chapter)\\s+[0-9ivxlcdm]+).*$")) {
                        break;
                    }
                    preamble.append(line.text()).append('\n');
                }
            }
            return ReaderMetadataSanitizer.extractTxtPreambleMetadata(preamble.toString());
        } catch (RuntimeException exception) {
            log.debug("本地 TXT 前言提取失败: fileId={}, err={}", fileNode.id(), exception.getMessage());
            return null;
        }
    }

    /**
     * 通过 File 模块查询同一父目录下已授权的旁挂元数据文件（同名 *.opf / metadata.opf / ComicInfo.xml），
     * 同时兼容个人空间与共享空间（SHARED）Calibre 目录；多书混放目录优先匹配同名 stem 避免串书。
     */
    private ReaderExtractedMetadata extractSiblingSidecar(FileDescriptor fileNode) {
        List<FileDescriptor> siblings = listAccessibleSiblings(fileNode);
        if (siblings.isEmpty()) {
            return null;
        }
        String targetStem = stripExtension(fileNode.name()).toLowerCase(Locale.ROOT);
        int distinctBooksInFolder = 0;
        FileDescriptor exactStemOpf = null;
        FileDescriptor metadataOpf = null;
        FileDescriptor comicInfoXml = null;
        FileDescriptor fallbackOpf = null;

        for (FileDescriptor sibling : siblings) {
            if (sibling.deleted() || !"FILE".equals(sibling.nodeType())) {
                continue;
            }
            String lowerName = sibling.name() == null ? "" : sibling.name().toLowerCase(Locale.ROOT);
            if (isBookOrComicFileName(lowerName)) {
                distinctBooksInFolder++;
            }
            if (sibling.sizeBytes() > MAX_SIDECAR_BYTES) {
                continue;
            }
            if (!targetStem.isEmpty() && lowerName.equals(targetStem + ".opf")) {
                exactStemOpf = sibling;
            } else if ("metadata.opf".equals(lowerName)) {
                metadataOpf = sibling;
            } else if ("comicinfo.xml".equals(lowerName)) {
                comicInfoXml = sibling;
            } else if (lowerName.endsWith(".opf") && fallbackOpf == null) {
                fallbackOpf = sibling;
            }
        }
        if (exactStemOpf != null) {
            ReaderExtractedMetadata parsed = parseSiblingOpf(exactStemOpf);
            if (parsed != null) {
                return parsed;
            }
        }
        // 多本不同书籍混放在同一平面目录时，不再回退目录级 metadata.opf 或任意 *.opf，避免把 A 书的 ISBN 错配给 B 书。
        if (distinctBooksInFolder > 1) {
            return null;
        }
        if (metadataOpf != null) {
            ReaderExtractedMetadata parsed = parseSiblingOpf(metadataOpf);
            if (parsed != null) {
                return parsed;
            }
        }
        if (comicInfoXml != null) {
            String xml = readSmallOwnedText(comicInfoXml.ownerUserId(), comicInfoXml.id());
            if (xml != null) {
                return ReaderMetadataSanitizer.parseComicInfoXml(xml)
                        .withSourceTag("LOCAL_SIDECAR_COMICINFO");
            }
        }
        return fallbackOpf != null ? parseSiblingOpf(fallbackOpf) : null;
    }

    private static boolean isBookOrComicFileName(String lowerName) {
        return lowerName.endsWith(".epub")
                || lowerName.endsWith(".pdf")
                || lowerName.endsWith(".txt")
                || lowerName.endsWith(".md")
                || lowerName.endsWith(".markdown")
                || lowerName.endsWith(".mobi")
                || lowerName.endsWith(".azw3")
                || lowerName.endsWith(".cbz")
                || lowerName.endsWith(".cb7");
    }

    private static String stripExtension(String fileName) {
        if (fileName == null || fileName.isBlank()) {
            return "";
        }
        int dot = fileName.lastIndexOf('.');
        return dot > 0 ? fileName.substring(0, dot).trim() : fileName.trim();
    }

    /**
     * 当书内无内嵌封面时，查找同目录 Calibre 旁挂封面（cover.jpg / cover.jpeg / cover.png / cover.webp）。
     */
    public ReaderCoverDraft extractSiblingCover(FileDescriptor fileNode) {
        List<FileDescriptor> siblings = listAccessibleSiblings(fileNode);
        for (FileDescriptor sibling : siblings) {
            if (sibling.deleted()
                    || !"FILE".equals(sibling.nodeType())
                    || sibling.sizeBytes() <= 0
                    || sibling.sizeBytes() > MAX_SIDECAR_COVER_BYTES) {
                continue;
            }
            String lowerName = sibling.name() == null ? "" : sibling.name().toLowerCase(Locale.ROOT);
            String mimeType = switch (lowerName) {
                case "cover.jpg", "cover.jpeg" -> "image/jpeg";
                case "cover.png" -> "image/png";
                case "cover.webp" -> "image/webp";
                default -> null;
            };
            if (mimeType == null) {
                continue;
            }
            try (FileContentStream stream = fileQueryService.openOwnedFileContent(
                    sibling.ownerUserId(), sibling.id());
                 InputStream in = stream.inputStream()) {
                byte[] bytes = in.readNBytes(MAX_SIDECAR_COVER_BYTES);
                if (bytes.length > 0) {
                    return new ReaderCoverDraft(bytes, mimeType, sibling.name());
                }
            } catch (IOException | RuntimeException ignored) {
                // 忽略单张损坏旁挂封面
            }
        }
        return null;
    }

    private List<FileDescriptor> listAccessibleSiblings(FileDescriptor fileNode) {
        UUID parentId = fileNode.parentId();
        if (parentId == null) {
            return List.of();
        }
        if (fileNode.spaceType() == SpaceType.SHARED) {
            return fileMetadataQueryService.listActiveChildrenInSpace(SpaceType.SHARED, parentId);
        }
        UUID ownerId = fileNode.ownerUserId();
        if (ownerId == null) {
            return List.of();
        }
        return fileMetadataQueryService.listOwnedActiveChildren(ownerId, parentId);
    }

    private ReaderExtractedMetadata parseSiblingOpf(FileDescriptor sibling) {
        String xml = readSmallOwnedText(sibling.ownerUserId(), sibling.id());
        if (xml == null) {
            return null;
        }
        try {
            Document opfDoc = ReaderXmlSafety.parse(xml);
            return new ComicEpubParser().extractOpfMetadata(opfDoc, null)
                    .withSourceTag("LOCAL_SIDECAR_OPF");
        } catch (RuntimeException ignored) {
            return null;
        }
    }

    private String readSmallOwnedText(UUID ownerId, UUID fileNodeId) {
        try (FileContentStream stream = fileQueryService.openOwnedFileContent(ownerId, fileNodeId);
             InputStream in = stream.inputStream()) {
            byte[] bytes = in.readNBytes(MAX_SIDECAR_BYTES);
            return decodeText(bytes);
        } catch (IOException | RuntimeException ignored) {
            return null;
        }
    }

    private ReaderExtractedMetadata combineEmbeddedAndSidecar(
            ReaderExtractedMetadata embedded,
            ReaderExtractedMetadata sidecar
    ) {
        if (embedded == null || !embedded.hasUsefulFields()) {
            return sidecar;
        }
        if (sidecar == null || !sidecar.hasUsefulFields()) {
            return embedded;
        }
        return new ReaderExtractedMetadata(
                firstText(embedded.title(), sidecar.title()),
                firstText(embedded.authorName(), sidecar.authorName()),
                firstText(embedded.description(), sidecar.description()),
                firstText(embedded.publisher(), sidecar.publisher()),
                firstText(embedded.language(), sidecar.language()),
                embedded.releaseDate() != null ? embedded.releaseDate() : sidecar.releaseDate(),
                embedded.rating() != null ? embedded.rating() : sidecar.rating(),
                embedded.genres().isEmpty() ? sidecar.genres() : embedded.genres(),
                firstText(embedded.isbn(), sidecar.isbn()),
                firstText(embedded.seriesName(), sidecar.seriesName()),
                embedded.volumeNumber() != null ? embedded.volumeNumber() : sidecar.volumeNumber(),
                firstText(embedded.readingDirection(), sidecar.readingDirection()),
                embedded.sourceTag()
        );
    }

    private static String firstText(String primary, String fallback) {
        return primary != null && !primary.isBlank() ? primary : fallback;
    }

    private static String stripFragment(String href) {
        int hash = href.indexOf('#');
        return hash < 0 ? href : href.substring(0, hash);
    }

    private static String extractBodyFragment(String xhtml) {
        int start = xhtml.toLowerCase(Locale.ROOT).indexOf("<body");
        if (start >= 0) {
            int close = xhtml.indexOf('>', start);
            if (close > start) {
                int end = xhtml.toLowerCase(Locale.ROOT).lastIndexOf("</body>");
                return end > close ? xhtml.substring(close + 1, end) : xhtml.substring(close + 1);
            }
        }
        return xhtml;
    }

    private static String decodeText(byte[] bytes) {
        try {
            return StandardCharsets.UTF_8.newDecoder()
                    .onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT)
                    .decode(ByteBuffer.wrap(bytes))
                    .toString();
        } catch (CharacterCodingException exception) {
            return new String(bytes, GB18030);
        }
    }
}
