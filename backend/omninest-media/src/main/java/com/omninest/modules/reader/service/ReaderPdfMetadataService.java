package com.omninest.modules.reader.service;

import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.reader.service.model.ReaderCoverDraft;
import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;
import javax.imageio.ImageIO;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDDocumentInformation;
import org.apache.pdfbox.pdmodel.common.PDMetadata;
import org.apache.pdfbox.pdmodel.common.PDRectangle;
import org.apache.pdfbox.rendering.ImageType;
import org.apache.pdfbox.rendering.PDFRenderer;
import org.springframework.stereotype.Service;
import org.w3c.dom.Document;
import org.w3c.dom.NodeList;

/**
 * PDF 元数据提取：页数、首页封面图与文档内嵌属性（PDDocumentInformation + XMP）。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ReaderPdfMetadataService {

    /**
     * 首页封面的像素预算：PDF 的 MediaBox 由文档自报，恶意超大页面按 72dpi
     * 会渲出数百 MB 位图，而 {@link OutOfMemoryError} 不是 Exception，
     * 下面的 catch 拦不住，进程按 {@code -XX:+ExitOnOutOfMemoryError} 直接退出。
     */
    private static final long MAX_COVER_PIXELS = 4_000_000L;

    /** 72dpi 下 1pt 恰好等于 1px，基准分辨率即 PDF 自报的页框尺寸。 */
    private static final float BASE_DPI = 72f;

    private static final float MIN_DPI = 4f;

    private final ReaderEpubArchiveStager archiveStager;

    /**
     * 解析 PDF 页数、文档元数据并渲染首页为 PNG 封面。
     *
     * @param fileNode 文件描述符
     * @return 元数据；失败时返回 null，不阻断导入
     */
    public PdfMetadata extract(FileDescriptor fileNode) {
        return extract(fileNode, true);
    }

    /**
     * 解析 PDF 文档元数据；[renderCover] 为 false 时跳过首页光栅渲染，供存量元数据批量回填使用。
     */
    public PdfMetadata extract(FileDescriptor fileNode, boolean renderCover) {
        try (ReaderEpubArchiveStager.StagedArchive staged = archiveStager.stage(fileNode);
                PDDocument document = Loader.loadPDF(staged.path().toFile())) {
            int pageCount = document.getNumberOfPages();
            byte[] cover = null;
            if (renderCover) {
                float coverDpi = pageCount > 0 ? coverDpi(document) : 0f;
                if (coverDpi > 0f) {
                    PDFRenderer renderer = new PDFRenderer(document);
                    BufferedImage image = renderer.renderImageWithDPI(0, coverDpi, ImageType.RGB);
                    ByteArrayOutputStream output = new ByteArrayOutputStream();
                    ImageIO.write(image, "png", output);
                    cover = output.toByteArray();
                }
            }
            ReaderExtractedMetadata metadata = extractDocumentMetadata(document);
            return new PdfMetadata(pageCount, cover, metadata);
        } catch (IOException | RuntimeException exception) {
            log.warn("PDF 元数据提取失败: fileId={}", fileNode.id(), exception);
            return null;
        }
    }

    static ReaderExtractedMetadata extractDocumentMetadata(PDDocument document) {
        PDDocumentInformation info = document.getDocumentInformation();
        String title = info == null ? null : trimToNull(info.getTitle());
        String author = info == null ? null : trimToNull(info.getAuthor());
        String subject = info == null ? null : ReaderMetadataSanitizer.sanitizeDescription(info.getSubject());
        List<String> rawKeywords = new ArrayList<>();
        if (info != null && info.getKeywords() != null && !info.getKeywords().isBlank()) {
            rawKeywords.add(info.getKeywords());
        }
        LocalDate releaseDate = null;
        if (info != null) {
            Calendar creationDate = info.getCreationDate();
            if (creationDate != null) {
                releaseDate = creationDate.toInstant().atZone(ZoneOffset.UTC).toLocalDate();
            }
        }
        String publisher = null;
        String xmpDescription = null;
        PDMetadata xmp = document.getDocumentCatalog() == null ? null : document.getDocumentCatalog().getMetadata();
        if (xmp != null) {
            try (InputStream xmpStream = xmp.exportXMPMetadata()) {
                // 先按有界字节读取再判断是否超限，避免畸形 PDF 携带超大 XMP 流先全量撑爆堆内存。
                byte[] xmpBytes = xmpStream.readNBytes(512 * 1024 + 1);
                if (xmpBytes.length > 0 && xmpBytes.length <= 512 * 1024) {
                    Document xmpDoc = ReaderXmlSafety.parse(new String(xmpBytes, StandardCharsets.UTF_8));
                    xmpDescription = ReaderMetadataSanitizer.sanitizeDescription(
                            firstText(xmpDoc, "description"));
                    publisher = ReaderMetadataSanitizer.sanitizePublisher(firstText(xmpDoc, "publisher"));
                    String xmpSubject = firstText(xmpDoc, "subject");
                    if (xmpSubject != null) {
                        rawKeywords.add(xmpSubject);
                    }
                    if (title == null) {
                        title = trimToNull(firstText(xmpDoc, "title"));
                    }
                }
            } catch (IOException | RuntimeException ignored) {
                // XMP 缺失或畸形不影响主解析
            }
        }

        String description = (xmpDescription != null && (subject == null || xmpDescription.length() > subject.length()))
                ? xmpDescription
                : subject;
        String language = ReaderMetadataSanitizer.detectScriptLanguage(
                (title == null ? "" : title) + " " + (description == null ? "" : description));

        return new ReaderExtractedMetadata(
                title,
                author,
                description,
                publisher,
                language,
                releaseDate,
                null,
                ReaderMetadataSanitizer.sanitizeGenres(rawKeywords),
                null,
                null,
                null,
                null,
                "LOCAL_PDF"
        );
    }

    private static String firstText(Document doc, String localName) {
        NodeList nodes = doc.getElementsByTagNameNS("*", localName);
        for (int i = 0; i < nodes.getLength(); i++) {
            String text = nodes.item(i).getTextContent();
            if (text != null && !text.isBlank()) {
                return text.strip();
            }
        }
        return null;
    }

    private static String trimToNull(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return value.strip();
    }

    /**
     * 按页框尺寸换算可用的封面渲染 DPI；返回 0 表示跳过封面而不猜一个超限的位图。
     *
     * <p>缩放而不是拒绝：普通大页（如工程图 PDF）仍能拿到预算内的封面。</p>
     */
    private static float coverDpi(PDDocument document) {
        PDRectangle box = document.getPage(0).getMediaBox();
        if (box == null) {
            return 0f;
        }
        double pixels = (double) box.getWidth() * box.getHeight();
        if (!Double.isFinite(pixels) || pixels <= 0d) {
            return 0f;
        }
        if (pixels <= (double) MAX_COVER_PIXELS) {
            return BASE_DPI;
        }
        float scaled = (float) (BASE_DPI * Math.sqrt((double) MAX_COVER_PIXELS / pixels));
        if (scaled < MIN_DPI) {
            return 0f;
        }
        return scaled;
    }

    /**
     * PDF 解析结果。
     *
     * @param pageCount 总页数
     * @param coverPng 首页 PNG 封面，可能为 null
     * @param metadata 提取到的文档元数据
     */
    public record PdfMetadata(int pageCount, byte[] coverPng, ReaderExtractedMetadata metadata) {

        public PdfMetadata(int pageCount, byte[] coverPng) {
            this(pageCount, coverPng, ReaderExtractedMetadata.empty("LOCAL_PDF"));
        }

        public ReaderCoverDraft toCoverDraft() {
            if (coverPng == null || coverPng.length == 0) {
                return null;
            }
            return new ReaderCoverDraft(coverPng, "image/png", "page-1.png");
        }
    }
}
