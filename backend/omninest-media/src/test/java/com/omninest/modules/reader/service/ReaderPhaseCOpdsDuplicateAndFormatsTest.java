package com.omninest.modules.reader.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.error.BusinessException;
import com.omninest.common.security.OpdsTokenAuthenticator.OpdsPrincipal;
import com.omninest.common.security.Permissions;
import com.omninest.common.user.UserAccountDetails;
import com.omninest.common.user.UserAccountQuery;
import com.omninest.modules.reader.repository.ReaderItemQueryRepository;
import com.omninest.modules.user.service.WebShareBaseUrlService;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileDeletionService;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.reader.config.ReaderArchiveLimitsProperties;
import com.omninest.modules.reader.domain.ReaderCollectionItem;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.domain.ReaderItemSource;
import com.omninest.modules.reader.domain.ReaderOpdsToken;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemDto;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.CreateOpdsTokenRequest;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.CreateOpdsTokenResponse;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderDuplicateGroupDto;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderDuplicateMergeRequest;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderDuplicateMergeResultDto;
import com.omninest.modules.reader.repository.ReaderAnnotationRepository;
import com.omninest.modules.reader.repository.ReaderBookmarkRepository;
import com.omninest.modules.reader.repository.ReaderCollectionItemRepository;
import com.omninest.modules.reader.repository.ReaderItemRepository;
import com.omninest.modules.reader.repository.ReaderItemSourceRepository;
import com.omninest.modules.reader.repository.ReaderOpdsTokenRepository;
import com.omninest.modules.reader.repository.ReaderProgressRepository;
import com.omninest.modules.reader.service.ReaderComicArchiveParser.ImageEntry;
import com.omninest.modules.reader.service.model.ReaderCoverDraft;
import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.apache.commons.compress.archivers.sevenz.SevenZArchiveEntry;
import org.apache.commons.compress.archivers.sevenz.SevenZOutputFile;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;

/**
 * Phase C 综合单元测试：OPDS 令牌认证与目录渲染、语义重复治理、Calibre 共享侧车与 MD/CB7/MOBI 解析。
 */
class ReaderPhaseCOpdsDuplicateAndFormatsTest {

    @Test
    void opdsTokenCreateAuthenticateAndRevokeFlow() {
        ReaderOpdsTokenRepository repo = mock(ReaderOpdsTokenRepository.class);
        ReaderRuntimeConfigService config = mock(ReaderRuntimeConfigService.class);
        UserAccountQuery userQuery = mock(UserAccountQuery.class);
        ReaderOpdsTokenService service = new ReaderOpdsTokenService(repo, config, userQuery);

        UUID userId = UUID.randomUUID();
        when(config.opdsEnabled()).thenReturn(true);
        when(repo.findByOwnerUserIdAndRevokedAtIsNullOrderByCreatedAtDesc(userId)).thenReturn(List.of());
        when(repo.save(any(ReaderOpdsToken.class))).thenAnswer(inv -> {
            ReaderOpdsToken t = inv.getArgument(0);
            if (t.getId() == null) {
                t.setId(UUID.randomUUID());
            }
            return t;
        });

        CreateOpdsTokenResponse created = service.createToken(userId, new CreateOpdsTokenRequest("KOReader", 30));
        assertThat(created.rawToken()).startsWith(ReaderOpdsTokenService.TOKEN_SCHEME_PREFIX);
        assertThat(created.token().label()).isEqualTo("KOReader");

        ReaderOpdsToken stored = new ReaderOpdsToken();
        stored.setId(created.token().id());
        stored.setOwnerUserId(userId);
        stored.setLabel("KOReader");
        stored.setTokenPrefix(created.token().tokenPrefix());
        stored.setTokenHash(ReaderOpdsTokenService.sha256Hex(created.rawToken()));
        stored.setExpiresAt(Instant.now().plusSeconds(3600));

        when(userQuery.findActiveUserIdByUsername("alice")).thenReturn(Optional.of(userId));
        when(userQuery.findDetailsById(userId)).thenReturn(Optional.of(new UserAccountDetails(
                userId, "alice", "Alice", null, null, "ACTIVE", "USER",
                Set.of("USER"), Set.of(Permissions.MEDIA_READ), 0L, 0L)));
        when(repo.findByOwnerUserIdAndTokenPrefixAndRevokedAtIsNull(userId, created.token().tokenPrefix()))
                .thenReturn(List.of(stored));

        Optional<OpdsPrincipal> ok = service.authenticate("alice", created.rawToken());
        assertThat(ok).isPresent();
        assertThat(ok.get().userId()).isEqualTo(userId);

        // 撤销 media:read 权限后旧令牌立即失效。
        when(userQuery.findDetailsById(userId)).thenReturn(Optional.of(new UserAccountDetails(
                userId, "alice", "Alice", null, null, "ACTIVE", "USER",
                Set.of("USER"), Set.of(), 0L, 0L)));
        assertThat(service.authenticate("alice", created.rawToken())).isEmpty();

        when(userQuery.findDetailsById(userId)).thenReturn(Optional.of(new UserAccountDetails(
                userId, "alice", "Alice", null, null, "ACTIVE", "USER",
                Set.of("USER"), Set.of(Permissions.MEDIA_READ), 0L, 0L)));

        assertThat(service.authenticate("alice", created.rawToken() + "x")).isEmpty();
        assertThat(service.authenticate("alice", "primary-password-123456")).isEmpty();

        when(config.opdsEnabled()).thenReturn(false);
        assertThat(service.authenticate("alice", created.rawToken())).isEmpty();
    }

    @Test
    void opdsCatalogGeneratesValidV12XmlAndV2Json() {
        ReaderItemService itemService = mock(ReaderItemService.class);
        ReaderSeriesService seriesService = mock(ReaderSeriesService.class);
        ReaderCollectionService collectionService = mock(ReaderCollectionService.class);
        ReaderRuntimeConfigService config = mock(ReaderRuntimeConfigService.class);
        FileLifecycleGuard guard = mock(FileLifecycleGuard.class);
        FileMetadataQueryService metadataQuery = mock(FileMetadataQueryService.class);
        FileQueryService fileQuery = mock(FileQueryService.class);

        WebShareBaseUrlService webShare = mock(WebShareBaseUrlService.class);
        when(webShare.resolveShareBaseUrl()).thenReturn("https://nest.example.com/omninest");
        ReaderOpdsCatalogService catalog = new ReaderOpdsCatalogService(
                itemService, seriesService, collectionService, config, guard, metadataQuery, fileQuery, webShare);
        assertThat(catalog.resolvePublicBasePath("")).isEqualTo("/omninest");
        assertThat(ReaderItemQueryRepository.ALLOWED_SORT_BY)
                .contains("created_at", "recent_read", "updated_at", "collection_order");
        assertThatThrownBy(() -> ReaderCb7ArchiveSupport.normalizeSafeEntryName("../evil.jpg"))
                .isInstanceOf(BusinessException.class);
        assertThatThrownBy(() -> ReaderCb7ArchiveSupport.normalizeSafeEntryName("/etc/passwd"))
                .isInstanceOf(BusinessException.class);
        when(config.opdsPageSize()).thenReturn(50);

        UUID userId = UUID.randomUUID();
        UUID bookId = UUID.randomUUID();
        ReaderItemDto dto = new ReaderItemDto(
                bookId, UUID.randomUUID(), "EPUB", "TEXT", "三体 & 黑暗森林", "刘慈欣",
                "/api/v1/reader/items/" + bookId + "/cover", "科幻经典", "重庆出版社", "zh-CN",
                null, null, List.of("科幻"), null, null, Instant.now(), Instant.now(),
                false, 0.35, "PERSONAL", 1, "READY", null, null,
                "BOOK", "三体", 1, null, false, "MATCHED", "LOCAL_EPUB",
                "READING", false, null, Instant.now(), List.of()
        );
        when(itemService.listItemsPage(
                eq(userId), any(), any(), any(), any(), eq(false), any(), any(), any(), any(), any(),
                any(), any(), eq(0), eq(50)
        )).thenReturn(new PageImpl<>(List.of(dto)));

        String rootXml = catalog.buildV12RootFeed("");
        assertThat(rootXml).contains("xmlns=\"http://www.w3.org/2005/Atom\"");
        assertThat(rootXml).contains("/api/v1/reader/opds/v1.2/recent");

        String acqXml = catalog.buildV12AcquisitionFeed(
                userId, "/omninest", "urn:omninest:opds:all", "All Books", "/api/v1/reader/opds/v1.2/all",
                null, null, null, "updated_at", 0);
        assertThat(acqXml).contains("三体 &amp; 黑暗森林");
        assertThat(acqXml).contains("application/epub+zip");
        assertThat(acqXml).contains("/omninest/api/v1/reader/opds/items/" + bookId + "/download");

        Map<String, Object> v2 = catalog.buildV2AcquisitionFeed(
                userId, "/omninest", "All Books", "/api/v1/reader/opds/v2/all",
                null, null, null, "updated_at", 0);
        assertThat(v2).containsKeys("metadata", "links", "publications");
    }

    @Test
    void duplicateServiceDetectsIsbnAndTitleAuthorAndMigratesRecordsOnMerge() {
        ReaderItemRepository itemRepo = mock(ReaderItemRepository.class);
        ReaderProgressRepository progressRepo = mock(ReaderProgressRepository.class);
        ReaderAnnotationRepository annotationRepo = mock(ReaderAnnotationRepository.class);
        ReaderBookmarkRepository bookmarkRepo = mock(ReaderBookmarkRepository.class);
        ReaderCollectionItemRepository collectionItemRepo = mock(ReaderCollectionItemRepository.class);
        FileMetadataQueryService fileMeta = mock(FileMetadataQueryService.class);
        ReaderItemService itemService = mock(ReaderItemService.class);

        ReaderDuplicateService service = new ReaderDuplicateService(
                itemRepo, progressRepo, annotationRepo, bookmarkRepo, collectionItemRepo, fileMeta, itemService);

        UUID userId = UUID.randomUUID();
        ReaderItem epub = new ReaderItem();
        epub.setId(UUID.randomUUID());
        epub.setOwnerUserId(userId);
        epub.setTitle("三体");
        epub.setAuthorName("刘慈欣");
        epub.setItemType("EPUB");
        epub.setContentKind("TEXT");
        epub.setExternalIds(Map.of("isbn", "978-7-5366-9293-0"));

        ReaderItem pdf = new ReaderItem();
        pdf.setId(UUID.randomUUID());
        pdf.setOwnerUserId(userId);
        pdf.setTitle("三体 (典藏版)");
        pdf.setAuthorName("刘慈欣");
        pdf.setItemType("PDF");
        pdf.setContentKind("TEXT");
        pdf.setExternalIds(Map.of("isbn", "9787536692930"));

        when(itemRepo.findVisibleItemsPage(eq(userId), eq(null), eq(""), eq(""), eq(""), eq(false), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(epub, pdf)));
        when(progressRepo.findByOwnerUserIdAndReaderItemIdIn(eq(userId), anyList())).thenReturn(List.of());
        when(annotationRepo.countByOwnerAndItemIds(eq(userId), anyList())).thenReturn(List.of());
        when(bookmarkRepo.countByOwnerAndItemIds(eq(userId), anyList())).thenReturn(List.of());

        List<ReaderDuplicateGroupDto> groups = service.scanDuplicates(userId);
        assertThat(groups).hasSize(1);
        assertThat(groups.getFirst().matchReason()).isEqualTo("ISBN");
        assertThat(groups.getFirst().items()).hasSize(2);

        UUID colId = UUID.randomUUID();
        ReaderCollectionItem oldCol = new ReaderCollectionItem();
        oldCol.setCollectionId(colId);
        oldCol.setOwnerUserId(userId);
        oldCol.setReaderItemId(pdf.getId());

        when(annotationRepo.reassignItemForOwner(userId, epub.getId(), List.of(pdf.getId()))).thenReturn(3);
        when(bookmarkRepo.reassignItemForOwner(userId, epub.getId(), List.of(pdf.getId()))).thenReturn(2);
        when(collectionItemRepo.findByOwnerUserIdAndReaderItemIdIn(userId, List.of(pdf.getId())))
                .thenReturn(List.of(oldCol));
        when(collectionItemRepo.findByOwnerUserIdAndReaderItemIdIn(userId, List.of(epub.getId())))
                .thenReturn(List.of());

        ReaderDuplicateMergeResultDto merged = service.mergeDuplicates(
                userId,
                new ReaderDuplicateMergeRequest(epub.getId(), List.of(pdf.getId()), true, false));
        assertThat(merged.migratedAnnotations()).isEqualTo(3);
        assertThat(merged.migratedBookmarks()).isEqualTo(2);
        assertThat(merged.migratedCollections()).isEqualTo(1);
        verify(itemService).deleteItem(userId, pdf.getId(), false);
    }

    @Test
    void duplicateServicePurgesMultiVolumeComicSourcesAndProtectsKeepFiles() {
        ReaderItemRepository itemRepo = mock(ReaderItemRepository.class);
        ReaderItemSourceRepository sourceRepo = mock(ReaderItemSourceRepository.class);
        ReaderProgressRepository progressRepo = mock(ReaderProgressRepository.class);
        ReaderAnnotationRepository annotationRepo = mock(ReaderAnnotationRepository.class);
        ReaderBookmarkRepository bookmarkRepo = mock(ReaderBookmarkRepository.class);
        ReaderCollectionItemRepository collectionItemRepo = mock(ReaderCollectionItemRepository.class);
        FileMetadataQueryService fileMeta = mock(FileMetadataQueryService.class);
        ReaderItemService itemService = mock(ReaderItemService.class);
        FileDeletionService fileDeletionService = mock(FileDeletionService.class);

        ReaderDuplicateService service = new ReaderDuplicateService(
                itemRepo, sourceRepo, progressRepo, annotationRepo, bookmarkRepo, null,
                collectionItemRepo, fileMeta, itemService, fileDeletionService, null);

        UUID userId = UUID.randomUUID();
        UUID keepItemId = UUID.randomUUID();
        UUID removeItemId = UUID.randomUUID();
        UUID sharedFileId = UUID.randomUUID();
        UUID removeMainFileId = UUID.randomUUID();
        UUID removeVol2FileId = UUID.randomUUID();

        ReaderItem keepItem = new ReaderItem();
        keepItem.setId(keepItemId);
        keepItem.setOwnerUserId(userId);
        keepItem.setFileNodeId(sharedFileId);

        ReaderItem removeItem = new ReaderItem();
        removeItem.setId(removeItemId);
        removeItem.setOwnerUserId(userId);
        removeItem.setFileNodeId(removeMainFileId);

        ReaderItemSource keepSource = new ReaderItemSource();
        keepSource.setReaderItemId(keepItemId);
        keepSource.setFileNodeId(sharedFileId);

        ReaderItemSource removeVol1 = new ReaderItemSource();
        removeVol1.setReaderItemId(removeItemId);
        removeVol1.setFileNodeId(sharedFileId);

        ReaderItemSource removeVol2 = new ReaderItemSource();
        removeVol2.setReaderItemId(removeItemId);
        removeVol2.setFileNodeId(removeVol2FileId);

        when(itemService.requireItem(userId, keepItemId)).thenReturn(keepItem);
        when(itemService.requireOwnedItem(userId, removeItemId)).thenReturn(removeItem);
        when(sourceRepo.findByReaderItemId(keepItemId)).thenReturn(List.of(keepSource));
        when(sourceRepo.findByReaderItemIdIn(List.of(removeItemId))).thenReturn(List.of(removeVol1, removeVol2));

        service.mergeDuplicates(
                userId,
                new ReaderDuplicateMergeRequest(keepItemId, List.of(removeItemId), false, true));

        verify(itemService).deleteItem(userId, removeItemId, false);
        verify(fileDeletionService).deletePermanentlyBatch(
                eq(userId),
                eq(List.of(removeMainFileId, removeVol2FileId)),
                eq(true),
                eq(List.of())
        );
    }

    @Test
    void markdownParserExtractsFrontmatterTablesAndIgnoresFencedHeadings() {
        String md = """
                ---
                title: "系统架构手册"
                author: "OmniNest"
                tags: [架构, Java, Flutter]
                ---

                # 第一章 概览

                正文包含 **加粗** 与安全转义 <script>alert(1)</script>

                ```bash
                # 这不是章节标题
                echo ok
                ```

                ## 1.1 指标对比

                | 项目 | 状态 |
                | --- | --- |
                | OPDS | Ready |
                """;
        ReaderMarkdownParser.MarkdownParseResult result = ReaderMarkdownParser.parse(md, "arch.md");
        assertThat(result.title()).isEqualTo("系统架构手册");
        assertThat(result.author()).isEqualTo("OmniNest");
        assertThat(result.metadata().genres()).contains("架构", "Java", "Flutter");
        assertThat(result.chapters()).hasSize(2);
        assertThat(result.chapters().get(0).title()).isEqualTo("第一章 概览");
        assertThat(result.chapters().get(0).htmlContent()).doesNotContain("<script>");
        assertThat(result.chapters().get(0).htmlContent()).contains("&lt;script&gt;");
        assertThat(result.chapters().get(1).htmlContent()).contains("<table>");
    }

    @Test
    void cb7ArchiveSupportParsesStreamsAndExtractsComicInfo(@TempDir Path tempDir) throws Exception {
        Path cb7 = tempDir.resolve("vol1.cb7");
        byte[] pngHeader = new byte[]{
                (byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
                0, 0, 0, 13, 'I', 'H', 'D', 'R',
                0, 0, 0x03, 0x20, // width = 800
                0, 0, 0x04, (byte) 0xB0, // height = 1200
                8, 2, 0, 0, 0
        };
        byte[] comicInfoXml = """
                <?xml version="1.0" encoding="utf-8"?>
                <ComicInfo>
                  <Series>电锯人</Series>
                  <Number>1</Number>
                  <Writer>藤本树</Writer>
                  <Manga>YesAndRightToLeft</Manga>
                </ComicInfo>
                """.getBytes(StandardCharsets.UTF_8);

        try (SevenZOutputFile out = new SevenZOutputFile(cb7.toFile())) {
            SevenZArchiveEntry e2 = new SevenZArchiveEntry();
            e2.setName("002.png");
            out.putArchiveEntry(e2);
            out.write(pngHeader);
            out.closeArchiveEntry();

            SevenZArchiveEntry e1 = new SevenZArchiveEntry();
            e1.setName("001.png");
            out.putArchiveEntry(e1);
            out.write(pngHeader);
            out.closeArchiveEntry();

            SevenZArchiveEntry info = new SevenZArchiveEntry();
            info.setName("ComicInfo.xml");
            out.putArchiveEntry(info);
            out.write(comicInfoXml);
            out.closeArchiveEntry();
        }

        assertThat(ReaderCb7ArchiveSupport.isSevenZipFile(cb7)).isTrue();
        ReaderCb7ArchiveSupport support = new ReaderCb7ArchiveSupport(
                new ReaderArchiveSafetyPolicy(new ReaderArchiveLimitsProperties()));
        List<ImageEntry> entries = support.parseEntries(cb7, Files.size(cb7));
        assertThat(entries).extracting(ImageEntry::name).containsExactly("001.png", "002.png");
        assertThat(entries.getFirst().width()).isEqualTo(800);
        assertThat(entries.getFirst().height()).isEqualTo(1200);

        ReaderExtractedMetadata meta = support.extractComicInfo(cb7);
        assertThat(meta).isNotNull();
        assertThat(meta.seriesName()).isEqualTo("电锯人");
        assertThat(meta.readingDirection()).isEqualToIgnoringCase("RTL");

        ReaderCoverDraft cover = support.extractCover(cb7, entries.getFirst());
        assertThat(cover).isNotNull();
        assertThat(cover.content()).isEqualTo(pngHeader);

        ByteArrayOutputStream streamed = new ByteArrayOutputStream();
        support.streamEntry(cb7, "002.png", streamed, 1024 * 1024);
        assertThat(streamed.toByteArray()).isEqualTo(pngHeader);
    }

    @Test
    void mobiParserExtractsExthMetadataAndRejectsDrm() {
        byte[] validMobi = buildSyntheticMobi(false, "<h1>第一章 启程</h1><p>星辰大海的起点。</p><mbp:pagebreak/><h2>第二章 远航</h2><p>跃迁开始。</p>");
        ReaderMobiParser.MobiParseResult parsed = ReaderMobiParser.parse(validMobi, "voyage.mobi");
        assertThat(parsed.title()).isEqualTo("星际远航");
        assertThat(parsed.author()).isEqualTo("林青");
        assertThat(parsed.metadata().isbn()).isEqualTo("9787536692930");
        assertThat(parsed.chapters()).hasSize(2);
        assertThat(parsed.chapters().get(0).title()).isEqualTo("第一章 启程");
        assertThat(parsed.chapters().get(1).title()).isEqualTo("第二章 远航");

        byte[] drmMobi = buildSyntheticMobi(true, "<p>secret</p>");
        assertThatThrownBy(() -> ReaderMobiParser.parse(drmMobi, "locked.azw3"))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining(ReaderMobiParser.DRM_ERROR_TAG);
    }

    @Test
    void calibreSharedSpaceSidecarCoverExtractedSuccessfully() {
        FileMetadataQueryService fileMeta = mock(FileMetadataQueryService.class);
        FileQueryService fileQuery = mock(FileQueryService.class);
        ReaderLocalMetadataExtractorService extractor = new ReaderLocalMetadataExtractorService(
                fileMeta, fileQuery, mock(ReaderEpubArchiveStager.class),
                new ReaderArchiveSafetyPolicy(new ReaderArchiveLimitsProperties()),
                mock(ReaderPdfMetadataService.class), mock(TxtContentDecoder.class),
                mock(ReaderRuntimeConfigService.class));

        UUID parentId = UUID.randomUUID();
        UUID ownerA = UUID.randomUUID();
        UUID ownerB = UUID.randomUUID();
        UUID coverId = UUID.randomUUID();
        FileDescriptor bookNode = new FileDescriptor(
                UUID.randomUUID(), ownerA, parentId, "FILE", "book.epub", "/book.epub",
                "application/epub+zip", 1024L, null, "LOCAL", false, true, SpaceType.SHARED,
                ownerA, Instant.now(), Instant.now());
        FileDescriptor coverNode = new FileDescriptor(
                coverId, ownerB, parentId, "FILE", "cover.jpg", "/cover.jpg",
                "image/jpeg", 16L, null, "LOCAL", false, true, SpaceType.SHARED,
                ownerB, Instant.now(), Instant.now());
        byte[] jpegBytes = new byte[]{(byte) 0xFF, (byte) 0xD8, (byte) 0xFF, (byte) 0xE0, 0, 16};

        when(fileMeta.listActiveChildrenInSpace(SpaceType.SHARED, parentId)).thenReturn(List.of(bookNode, coverNode));
        when(fileQuery.openOwnedFileContent(ownerB, coverId))
                .thenReturn(new FileContentStream(
                        new ByteArrayInputStream(jpegBytes), "cover.jpg", jpegBytes.length, "image/jpeg"));

        ReaderCoverDraft cover = extractor.extractSiblingCover(bookNode);
        assertThat(cover).isNotNull();
        assertThat(cover.mimeType()).isEqualTo("image/jpeg");
        assertThat(cover.content()).isEqualTo(jpegBytes);
    }

    private static byte[] buildSyntheticMobi(boolean drmEncrypted, String htmlBody) {
        byte[] textBytes = htmlBody.getBytes(StandardCharsets.UTF_8);
        byte[] authorBytes = "林青".getBytes(StandardCharsets.UTF_8);
        byte[] titleBytes = "星际远航".getBytes(StandardCharsets.UTF_8);
        byte[] isbnBytes = "9787536692930".getBytes(StandardCharsets.UTF_8);

        int exthLen = 12 + (8 + authorBytes.length) + (8 + titleBytes.length) + (8 + isbnBytes.length);
        int mobiHeaderLen = 232;
        byte[] rec0 = new byte[16 + mobiHeaderLen + exthLen];
        ByteBuffer r0 = ByteBuffer.wrap(rec0).order(ByteOrder.BIG_ENDIAN);
        r0.putShort(0, (short) 1); // no compression
        r0.putInt(4, textBytes.length);
        r0.putShort(8, (short) 1); // 1 text record
        r0.putShort(10, (short) 4096);
        r0.putShort(12, (short) (drmEncrypted ? 2 : 0)); // encryption type
        rec0[16] = 'M';
        rec0[17] = 'O';
        rec0[18] = 'B';
        rec0[19] = 'I';
        r0.putInt(20, mobiHeaderLen);
        r0.putInt(28, 65001); // UTF-8
        r0.putInt(128, 0x40); // EXTH present

        int exthPos = 16 + mobiHeaderLen;
        rec0[exthPos] = 'E';
        rec0[exthPos + 1] = 'X';
        rec0[exthPos + 2] = 'T';
        rec0[exthPos + 3] = 'H';
        r0.putInt(exthPos + 4, exthLen);
        r0.putInt(exthPos + 8, 3);
        int pos = exthPos + 12;
        pos = writeExthRecord(rec0, pos, 100, authorBytes);
        pos = writeExthRecord(rec0, pos, 503, titleBytes);
        writeExthRecord(rec0, pos, 104, isbnBytes);

        int headerSize = 78 + 2 * 8;
        int rec0Offset = headerSize;
        int rec1Offset = rec0Offset + rec0.length;
        byte[] file = new byte[rec1Offset + textBytes.length];
        ByteBuffer fb = ByteBuffer.wrap(file).order(ByteOrder.BIG_ENDIAN);
        fb.putShort(76, (short) 2);
        fb.putInt(78, rec0Offset);
        fb.putInt(86, rec1Offset);
        System.arraycopy(rec0, 0, file, rec0Offset, rec0.length);
        System.arraycopy(textBytes, 0, file, rec1Offset, textBytes.length);
        return file;
    }

    private static int writeExthRecord(byte[] target, int pos, int type, byte[] data) {
        ByteBuffer buf = ByteBuffer.wrap(target).order(ByteOrder.BIG_ENDIAN);
        buf.putInt(pos, type);
        buf.putInt(pos + 4, 8 + data.length);
        System.arraycopy(data, 0, target, pos + 8, data.length);
        return pos + 8 + data.length;
    }
}
