package com.omninest.modules.reader.scheduler;

import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.modules.reader.service.ReaderComicSourceReconciliationService;
import com.omninest.modules.reader.service.ReaderComicSourceReconciliationService.ReconcileOutcome;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

/**
 * 漫画来源对账调度器测试，验证尾页完成后重置游标，避免次日跳过整轮对账。
 *
 * @author OmniNest
 */
@ExtendWith(MockitoExtension.class)
class ReaderComicSourceReconciliationSchedulerTest {

    private static final UUID ITEM_ID = UUID.fromString("20000000-0000-0000-0000-000000000001");

    @Mock
    private ReaderComicSourceReconciliationService reconciliationService;

    @InjectMocks
    private ReaderComicSourceReconciliationScheduler scheduler;

    @Test
    void resetsCursorToFirstCursorOnFinalPartialPageSoNextDayStartsFromBeginning() {
        when(reconciliationService.findReconcileCandidateIds(
                ReaderComicSourceReconciliationService.FIRST_CURSOR, 100))
                .thenReturn(List.of(ITEM_ID));
        when(reconciliationService.reconcileItem(ITEM_ID))
                .thenReturn(ReconcileOutcome.UNCHANGED);

        scheduler.reconcile();
        scheduler.reconcile();

        verify(reconciliationService, times(2))
                .findReconcileCandidateIds(ReaderComicSourceReconciliationService.FIRST_CURSOR, 100);
        verify(reconciliationService, times(2)).reconcileItem(ITEM_ID);
    }
}
