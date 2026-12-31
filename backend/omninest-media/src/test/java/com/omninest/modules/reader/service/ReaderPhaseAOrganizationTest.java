package com.omninest.modules.reader.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.CurrentUser;
import com.omninest.common.security.Permissions;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.reader.domain.ReaderCollection;
import com.omninest.modules.reader.domain.ReaderCollectionItem;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.domain.ReaderProgress;
import com.omninest.modules.reader.domain.ReaderReadingStatus;
import com.omninest.modules.reader.dto.ReaderDtos.CreateCollectionRequest;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderBatchRequest;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderBatchResponse;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderCollectionDto;
import com.omninest.modules.reader.repository.ReaderCollectionItemRepository;
import com.omninest.modules.reader.repository.ReaderCollectionRepository;
import com.omninest.modules.reader.repository.ReaderItemRepository;
import com.omninest.modules.reader.repository.ReaderItemSourceRepository;
import com.omninest.modules.reader.repository.ReaderPageRepository;
import com.omninest.modules.reader.repository.ReaderProgressRepository;
import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

/**
 * Reader Phase A 单元测试：纯 3 态显式状态、自定义书单与批量管理权限/容错边界。
 */
@ExtendWith(MockitoExtension.class)
class ReaderPhaseAOrganizationTest {

    private static final UUID USER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID ITEM_1 = UUID.fromString("20000000-0000-0000-0000-000000000001");
    private static final UUID ITEM_2 = UUID.fromString("20000000-0000-0000-0000-000000000002");
    private static final UUID COLLECTION_ID = UUID.fromString("30000000-0000-0000-0000-000000000001");

    @Mock
    private ReaderCollectionRepository collectionRepository;
    @Mock
    private ReaderCollectionItemRepository collectionItemRepository;
    @Mock
    private ReaderItemRepository itemRepository;
    @Mock
    private ReaderItemService itemService;
    @Mock
    private MediaSyncEventService syncEventService;
    @Mock
    private ReaderBookshelfService bookshelfService;
    @Mock
    private ReaderProgressService progressService;
    @Mock
    private ReaderCollectionService collectionServiceMock;
    @Mock
    private ReaderScrapeService scrapeService;
    @Mock
    private ReaderItemSourceRepository sourceRepository;
    @Mock
    private ReaderPageRepository pageRepository;
    @Mock
    private ReaderProgressRepository progressRepository;

    @Test
    @DisplayName("阅读状态严格限定纯 3 态并统一按 90% 阈值自动推导")
    void readingStatusStrictThreeStatesAndThreshold() {
        assertThat(ReaderReadingStatus.requireValid(" completed ")).isEqualTo("COMPLETED");
        assertThat(ReaderReadingStatus.requireValid("reading")).isEqualTo("READING");
        assertThat(ReaderReadingStatus.requireValid("unread")).isEqualTo("UNREAD");
        assertThatThrownBy(() -> ReaderReadingStatus.requireValid("ON_HOLD"))
                .isInstanceOf(BusinessException.class);
        assertThatThrownBy(() -> ReaderReadingStatus.requireValid("WANT_TO_READ"))
                .isInstanceOf(BusinessException.class);

        assertThat(ReaderReadingStatus.fromProgressPercent(null)).isEqualTo("UNREAD");
        assertThat(ReaderReadingStatus.fromProgressPercent(BigDecimal.ZERO)).isEqualTo("UNREAD");
        assertThat(ReaderReadingStatus.fromProgressPercent(new BigDecimal("0.45"))).isEqualTo("READING");
        assertThat(ReaderReadingStatus.fromProgressPercent(new BigDecimal("0.90"))).isEqualTo("COMPLETED");
    }

    @Test
    @DisplayName("显式设置状态校验可见性并落库用户级进度表")
    void setReadingStatusUpsertsManualStatusAndEmitsSync() {
        ReaderProgressService svc = new ReaderProgressService(
                itemRepository, sourceRepository, pageRepository, progressRepository, syncEventService, itemService);
        ReaderProgress saved = new ReaderProgress();
        saved.setOwnerUserId(USER_ID);
        saved.setReaderItemId(ITEM_1);
        saved.setReadingStatus("COMPLETED");
        saved.setStatusManual(true);
        saved.setProgressPercent(BigDecimal.ONE);
        when(progressRepository.findByOwnerUserIdAndReaderItemId(USER_ID, ITEM_1))
                .thenReturn(Optional.of(saved));

        var dto = svc.setReadingStatus(USER_ID, ITEM_1, "COMPLETED", false);

        verify(itemService).requireItem(USER_ID, ITEM_1);
        verify(progressRepository).upsertManualStatus(USER_ID, ITEM_1, "COMPLETED", false);
        assertThat(dto).isNotNull();
        assertThat(dto.readingStatus()).isEqualTo("COMPLETED");
        assertThat(dto.statusManual()).isTrue();
    }

    @Test
    @DisplayName("自定义书单支持创建、防重名校验与安全删除（仅删映射不删原书）")
    void collectionCreateDuplicateGuardAndSafeDelete() {
        ReaderCollectionService svc = new ReaderCollectionService(
                collectionRepository, collectionItemRepository, itemRepository, itemService, syncEventService);
        when(collectionRepository.countByOwnerUserId(USER_ID)).thenReturn(2L);
        when(collectionRepository.existsByOwnerUserIdAndNameIgnoreCase(USER_ID, "2026书单")).thenReturn(false);
        when(collectionRepository.saveAndFlush(any(ReaderCollection.class))).thenAnswer(inv -> {
            ReaderCollection c = inv.getArgument(0);
            c.setId(COLLECTION_ID);
            return c;
        });

        ReaderCollectionDto created = svc.createCollection(
                USER_ID, new CreateCollectionRequest(" 2026书单 ", "年度精读", "bookmark", "#d5f17d", true));
        assertThat(created.id()).isEqualTo(COLLECTION_ID);
        assertThat(created.name()).isEqualTo("2026书单");
        assertThat(created.pinned()).isTrue();

        when(collectionRepository.existsByOwnerUserIdAndNameIgnoreCase(USER_ID, "2026书单")).thenReturn(true);
        assertThatThrownBy(() -> svc.createCollection(
                USER_ID, new CreateCollectionRequest("2026书单", null, null, null, false)))
                .isInstanceOf(BusinessException.class)
                .extracting("errorCode")
                .isEqualTo(ErrorCode.CONFLICT);

        ReaderCollection existing = new ReaderCollection();
        existing.setId(COLLECTION_ID);
        existing.setOwnerUserId(USER_ID);
        existing.setName("2026书单");
        when(collectionRepository.findByIdAndOwnerUserId(COLLECTION_ID, USER_ID))
                .thenReturn(Optional.of(existing));

        svc.deleteCollection(USER_ID, COLLECTION_ID);
        verify(collectionItemRepository).deleteByCollectionId(COLLECTION_ID);
        verify(collectionRepository).delete(existing);
        verify(itemRepository, never()).delete(any(ReaderItem.class));
    }

    @Test
    @DisplayName("书单加书幂等跳过重复项并自动追加排序序号")
    void collectionAddItemsIsIdempotent() {
        ReaderCollectionService svc = new ReaderCollectionService(
                collectionRepository, collectionItemRepository, itemRepository, itemService, syncEventService);
        ReaderCollection existing = new ReaderCollection();
        existing.setId(COLLECTION_ID);
        existing.setOwnerUserId(USER_ID);
        when(collectionRepository.findByIdAndOwnerUserId(COLLECTION_ID, USER_ID))
                .thenReturn(Optional.of(existing));
        when(collectionItemRepository.findMaxSortOrderByCollectionId(COLLECTION_ID)).thenReturn(3);
        when(collectionItemRepository.existsByCollectionIdAndReaderItemId(COLLECTION_ID, ITEM_1)).thenReturn(true);
        when(collectionItemRepository.existsByCollectionIdAndReaderItemId(COLLECTION_ID, ITEM_2)).thenReturn(false);

        int added = svc.addItems(USER_ID, COLLECTION_ID, List.of(ITEM_1, ITEM_2, ITEM_2));

        assertThat(added).isEqualTo(1);
        verify(collectionItemRepository).save(any(ReaderCollectionItem.class));
    }

    @Test
    @DisplayName("批量操作严格拦截缺少 media:write 的删除请求，并对单项失败做容错隔离")
    void batchServiceEnforcesWritePermissionAndPartialFailureIsolation() {
        ReaderBatchService batchService = new ReaderBatchService(
                bookshelfService, progressService, collectionServiceMock, itemService, scrapeService);

        CurrentUser readOnlyUser = new CurrentUser(
                USER_ID, USER_ID.toString(), "reader", Set.of(Permissions.ACTIVITY_WRITE), Set.of("USER"));
        assertThatThrownBy(() -> batchService.execute(
                readOnlyUser,
                new ReaderBatchRequest("DELETE", List.of(ITEM_1), null, null, null, false)))
                .isInstanceOf(BusinessException.class)
                .extracting("errorCode")
                .isEqualTo(ErrorCode.FORBIDDEN);

        CurrentUser writerUser = new CurrentUser(
                USER_ID, USER_ID.toString(), "admin",
                Set.of(Permissions.ACTIVITY_WRITE, Permissions.MEDIA_WRITE),
                Set.of("ADMIN"));
        lenient().when(itemService.deleteItem(USER_ID, ITEM_1, false)).thenReturn(UUID.randomUUID());
        doThrow(new BusinessException(ErrorCode.BOOK_NOT_FOUND, "无权删除"))
                .when(itemService).deleteItem(USER_ID, ITEM_2, false);

        ReaderBatchResponse response = batchService.execute(
                writerUser,
                new ReaderBatchRequest("DELETE", List.of(ITEM_1, ITEM_2), null, null, null, false));
        assertThat(response.succeededIds()).containsExactly(ITEM_1);
        assertThat(response.failedItems()).hasSize(1);
        assertThat(response.failedItems().getFirst().itemId()).isEqualTo(ITEM_2);
        assertThat(response.failedItems().getFirst().reason()).contains("无权删除");
    }

    @Test
    @DisplayName("批量加入书单会先校验书单归属并逐项追加")
    void batchAddToCollectionValidatesOwnership() {
        ReaderBatchService batchService = new ReaderBatchService(
                bookshelfService, progressService, collectionServiceMock, itemService, scrapeService);
        CurrentUser user = new CurrentUser(
                USER_ID, USER_ID.toString(), "reader", Set.of(Permissions.ACTIVITY_WRITE), Set.of("USER"));

        ReaderBatchResponse response = batchService.execute(
                user,
                new ReaderBatchRequest("ADD_TO_COLLECTION", List.of(ITEM_1, ITEM_2), null, null, COLLECTION_ID, null));

        verify(collectionServiceMock).requireOwnedCollection(USER_ID, COLLECTION_ID);
        verify(collectionServiceMock, times(2)).addItems(eq(USER_ID), eq(COLLECTION_ID), anyCollection());
        assertThat(response.succeededIds()).containsExactly(ITEM_1, ITEM_2);
        assertThat(response.failedItems()).isEmpty();
        verify(progressService, never()).setReadingStatus(any(), any(), any(), anyBoolean());
    }
}
