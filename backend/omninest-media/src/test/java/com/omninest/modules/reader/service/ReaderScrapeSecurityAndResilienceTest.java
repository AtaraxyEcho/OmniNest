package com.omninest.modules.reader.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyMap;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.atLeastOnce;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.access.SharedSpaceAccessQuery;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemDetailDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemDto;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateItemMetadataRequest;
import com.omninest.modules.reader.repository.ReaderItemRepository;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import com.omninest.modules.task.service.TaskRecordService;
import java.net.URI;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Consumer;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.transaction.TransactionStatus;
import org.springframework.transaction.support.TransactionCallback;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.ObjectMapper;

/**
 * 阶段一安全与刮削完整性回归测试：覆盖管理员跨私有空间隔离、瞬时上游失败不写 UNMATCHED、
 * 快照恢复悬空封面校验及提供方查询参数规范化。
 *
 * @author OmniNest
 */
class ReaderScrapeSecurityAndResilienceTest {

    private static final UUID OWNER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID ADMIN_ID = UUID.fromString("10000000-0000-0000-0000-000000000099");
    private static final UUID ITEM_ID = UUID.fromString("20000000-0000-0000-0000-000000000001");
    private static final UUID FILE_NODE_ID = UUID.fromString("30000000-0000-0000-0000-000000000001");
    private static final UUID DELETED_COVER_ID = UUID.fromString("40000000-0000-0000-0000-000000000001");

    @Test
    void adminCannotMutateAnotherUsersPersonalItemViaScrapeEndpoints() {
        ReaderItemRepository itemRepository = mock(ReaderItemRepository.class);
        FileMetadataQueryService fileMetadataQueryService = mock(FileMetadataQueryService.class);
        ReaderItem personalItem = item(OWNER_ID);
        when(itemRepository.findById(ITEM_ID)).thenReturn(Optional.of(personalItem));
        when(itemRepository.existsActiveInSpace(ITEM_ID, SpaceType.SHARED)).thenReturn(false);

        ReaderScrapeService service = createScrapeService(
                itemRepository,
                mock(ReaderItemService.class),
                mock(ReaderLocalMetadataExtractorService.class),
                mock(ReaderRuntimeConfigService.class),
                List.of(),
                fileMetadataQueryService
        );

        assertThatThrownBy(() -> service.extractLocalForItem(ADMIN_ID, ITEM_ID, true))
                .isInstanceOfSatisfying(BusinessException.class, exception ->
                        assertThat(exception.errorCode()).isEqualTo(ErrorCode.BOOK_NOT_FOUND));
        assertThatThrownBy(() -> service.restoreOriginalMetadata(ADMIN_ID, ITEM_ID, true))
                .isInstanceOfSatisfying(BusinessException.class, exception ->
                        assertThat(exception.errorCode()).isEqualTo(ErrorCode.BOOK_NOT_FOUND));
    }

    @Test
    void adminCanRestoreAnotherUsersSharedItemAndClearsDeletedSnapshottedCover() {
        ReaderItemRepository itemRepository = mock(ReaderItemRepository.class);
        ReaderItemService readerItemService = mock(ReaderItemService.class);
        FileMetadataQueryService fileMetadataQueryService = mock(FileMetadataQueryService.class);
        ReaderItem sharedItem = item(OWNER_ID);
        sharedItem.setCoverFileId(DELETED_COVER_ID);
        ReaderMetadataService.apply(
                sharedItem,
                new UpdateItemMetadataRequest(
                        "手动标题", null, null, null, null, null, null, null,
                        null, null, null, null, null, null, null, null, null, null, null
                )
        );
        sharedItem.setCoverFileId(null);

        when(itemRepository.findById(ITEM_ID)).thenReturn(Optional.of(sharedItem));
        when(itemRepository.findByIdForUpdate(ITEM_ID)).thenReturn(Optional.of(sharedItem));
        when(itemRepository.existsActiveInSpace(ITEM_ID, SpaceType.SHARED)).thenReturn(true);
        when(fileMetadataQueryService.findActiveById(DELETED_COVER_ID)).thenReturn(Optional.empty());
        ReaderItemDto expectedDto = mock(ReaderItemDto.class);
        when(readerItemService.getItemDetail(ADMIN_ID, ITEM_ID))
                .thenReturn(new ReaderItemDetailDto(expectedDto, null));

        ReaderScrapeService service = createScrapeService(
                itemRepository,
                readerItemService,
                mock(ReaderLocalMetadataExtractorService.class),
                mock(ReaderRuntimeConfigService.class),
                List.of(),
                fileMetadataQueryService
        );

        ReaderItemDto restored = service.restoreOriginalMetadata(ADMIN_ID, ITEM_ID, true);

        assertThat(restored).isSameAs(expectedDto);
        assertThat(sharedItem.getTitle()).isEqualTo("三体");
        assertThat(sharedItem.getCoverFileId()).isNull();
        verify(itemRepository).save(sharedItem);
    }

    @Test
    void transientProviderFailureDoesNotMarkItemUnmatched() {
        ReaderItemRepository itemRepository = mock(ReaderItemRepository.class);
        ReaderLocalMetadataExtractorService localExtractor = mock(ReaderLocalMetadataExtractorService.class);
        ReaderRuntimeConfigService configService = mock(ReaderRuntimeConfigService.class);
        ReaderMetadataProvider transientProvider = mock(ReaderMetadataProvider.class);

        ReaderItem target = item(OWNER_ID);
        target.setMetadataStatus("PENDING");
        when(configService.scrapeEnabled()).thenReturn(true);
        when(itemRepository.findById(ITEM_ID)).thenReturn(Optional.of(target));
        when(localExtractor.extractForItem(target)).thenReturn(null);
        when(transientProvider.isEnabled()).thenReturn(true);
        when(transientProvider.priorityFor("TEXT")).thenReturn(1);
        when(transientProvider.searchWithStatus(any()))
                .thenReturn(new ReaderMetadataProvider.ProviderSearchResult(List.of(), true));

        ReaderScrapeService service = createScrapeService(
                itemRepository,
                mock(ReaderItemService.class),
                localExtractor,
                configService,
                List.of(transientProvider),
                mock(FileMetadataQueryService.class)
        );

        boolean updated = service.processOnlineOne(target, false);

        assertThat(updated).isFalse();
        assertThat(target.getMetadataStatus()).isEqualTo("PENDING");
        verify(itemRepository, never()).save(any());
    }

    @Test
    void googleBooksProviderDoesNotDoubleEncodeInAuthorQuery() throws Exception {
        ReaderRuntimeConfigService configService = mock(ReaderRuntimeConfigService.class);
        ReaderOutboundHttpClient httpClient = mock(ReaderOutboundHttpClient.class);
        when(configService.googleBooksEnabled()).thenReturn(true);
        when(configService.googleBooksUrl()).thenReturn("https://www.googleapis.com/books/v1");
        when(httpClient.getJson(anyString(), any(URI.class), anyMap(), anyBoolean()))
                .thenReturn(new ObjectMapper().readTree("{\"items\":[]}"));

        GoogleBooksMetadataProvider provider = new GoogleBooksMetadataProvider(configService, httpClient);
        ReaderQueryNormalizer.NormalizedBookQuery query = new ReaderQueryNormalizer.NormalizedBookQuery(
                null, "Three Body", "Three Body", "Cixin Liu", null, "TEXT", null
        );

        ReaderMetadataProvider.ProviderSearchResult result = provider.searchWithStatus(query);

        assertThat(result.transientError()).isFalse();
        ArgumentCaptor<URI> uriCaptor = ArgumentCaptor.forClass(URI.class);
        verify(httpClient, atLeastOnce())
                .getJson(anyString(), uriCaptor.capture(), anyMap(), anyBoolean());
        URI firstUri = uriCaptor.getAllValues().getFirst();
        assertThat(firstUri.toString()).doesNotContain("%2520");
        assertThat(firstUri.toString()).contains("inauthor%3A");
    }

    @Test
    void openLibraryIgnoresMalformedWorkKeyOutsideWorksPath() throws Exception {
        ReaderRuntimeConfigService configService = mock(ReaderRuntimeConfigService.class);
        ReaderOutboundHttpClient httpClient = mock(ReaderOutboundHttpClient.class);
        when(configService.openLibraryEnabled()).thenReturn(true);
        when(configService.openLibraryUrl()).thenReturn("https://openlibrary.org");
        when(httpClient.getJson(anyString(), any(URI.class), anyMap(), anyBoolean()))
                .thenReturn(new ObjectMapper().readTree("""
                        {
                          "docs": [
                            {
                              "key": "/works/../../admin",
                              "title": "Dune",
                              "author_name": ["Frank Herbert"]
                            }
                          ]
                        }
                        """));

        OpenLibraryMetadataProvider provider = new OpenLibraryMetadataProvider(configService, httpClient);
        ReaderQueryNormalizer.NormalizedBookQuery query = new ReaderQueryNormalizer.NormalizedBookQuery(
                null, "Dune", "Dune", "Frank Herbert", null, "TEXT", null
        );

        ReaderMetadataProvider.ProviderSearchResult result = provider.searchWithStatus(query);

        assertThat(result.candidates()).hasSize(1);
        // 仅发起 search.json 请求，绝不拼接非法 workKey 发起二次请求。
        verify(httpClient).getJson(anyString(), any(URI.class), anyMap(), anyBoolean());
    }

    @SuppressWarnings("unchecked")
    private ReaderScrapeService createScrapeService(
            ReaderItemRepository itemRepository,
            ReaderItemService readerItemService,
            ReaderLocalMetadataExtractorService localExtractor,
            ReaderRuntimeConfigService configService,
            List<ReaderMetadataProvider> providers,
            FileMetadataQueryService fileMetadataQueryService
    ) {
        TransactionTemplate transactionTemplate = mock(TransactionTemplate.class);
        when(transactionTemplate.execute(any())).thenAnswer(invocation -> {
            TransactionCallback<?> callback = invocation.getArgument(0);
            return callback.doInTransaction(null);
        });
        lenient().doAnswer(invocation -> {
            Consumer<TransactionStatus> action = invocation.getArgument(0);
            action.accept(null);
            return null;
        }).when(transactionTemplate).executeWithoutResult(any());
        return new ReaderScrapeService(
                itemRepository,
                readerItemService,
                localExtractor,
                configService,
                mock(ReaderOutboundHttpClient.class),
                mock(ReaderCoverExtractionService.class),
                providers,
                mock(TaskRecordService.class),
                mock(TaskDispatchService.class),
                mock(TaskHeartbeatRunner.class),
                mock(MediaSyncEventService.class),
                mock(SharedSpaceAccessQuery.class),
                transactionTemplate,
                fileMetadataQueryService
        );
    }

    private ReaderItem item(UUID ownerUserId) {
        ReaderItem item = new ReaderItem();
        item.setId(ITEM_ID);
        item.setOwnerUserId(ownerUserId);
        item.setFileNodeId(FILE_NODE_ID);
        item.setItemType("EPUB");
        item.setContentKind("TEXT");
        item.setTitle("三体");
        return item;
    }

    private FileDescriptor descriptor(UUID id, UUID ownerId, SpaceType spaceType) {
        return new FileDescriptor(
                id,
                ownerId,
                null,
                "FILE",
                "book.epub",
                "/book.epub",
                "application/epub+zip",
                1024L,
                UUID.randomUUID(),
                "UPLOAD",
                false,
                false,
                spaceType,
                ownerId,
                Instant.EPOCH,
                Instant.EPOCH
        );
    }
}
