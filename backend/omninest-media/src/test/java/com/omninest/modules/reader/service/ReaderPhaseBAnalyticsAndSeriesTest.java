package com.omninest.modules.reader.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.access.SharedSpaceAccessQuery;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.domain.ReaderProgress;
import com.omninest.modules.reader.domain.ReaderReadingGoal;
import com.omninest.modules.reader.domain.ReaderReadingSession;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemDto;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateReadingGoalRequest;
import com.omninest.modules.reader.repository.ReaderProgressRepository;
import com.omninest.modules.reader.repository.ReaderReadingGoalRepository;
import com.omninest.modules.reader.repository.ReaderReadingSessionRepository;
import com.omninest.modules.reader.repository.ReaderSeriesQueryRepository;
import com.omninest.modules.user.service.SystemInstanceConfigService;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

/**
 * Reader Phase B 单元测试：单书活动报告、个人阅读目标、365 天热力图分级与系列分卷续读定位。
 */
@ExtendWith(MockitoExtension.class)
class ReaderPhaseBAnalyticsAndSeriesTest {

    private static final UUID USER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID VOL1_ID = UUID.fromString("20000000-0000-0000-0000-000000000001");
    private static final UUID VOL2_ID = UUID.fromString("20000000-0000-0000-0000-000000000002");
    private static final UUID VOL3_ID = UUID.fromString("20000000-0000-0000-0000-000000000003");

    @Mock
    private ReaderItemService itemService;
    @Mock
    private ReaderReadingSessionRepository sessionRepository;
    @Mock
    private ReaderReadingGoalRepository goalRepository;
    @Mock
    private ReaderProgressRepository progressRepository;
    @Mock
    private SystemInstanceConfigService systemInstanceConfigService;
    @Mock
    private SharedSpaceAccessQuery sharedSpaceAccessQuery;
    @Mock
    private ReaderSeriesQueryRepository seriesQueryRepository;
    @Mock
    private FileMetadataQueryService fileMetadataQueryService;

    @Test
    @DisplayName("单书阅读活动报告正确汇总累计时长、均时、日期轴与最近会话")
    void itemActivityAggregatesSummaryAndDailySeries() {
        ReaderAnalyticsService service = new ReaderAnalyticsService(
                itemService, sessionRepository, goalRepository, progressRepository,
                systemInstanceConfigService, sharedSpaceAccessQuery);
        when(systemInstanceConfigService.timeZone()).thenReturn(ZoneId.of("Asia/Shanghai"));

        var summary = mock(ReaderReadingSessionRepository.ItemSessionSummaryView.class);
        when(summary.getSessionCount()).thenReturn(3L);
        when(summary.getTotalSeconds()).thenReturn(2700L);
        Instant firstAt = Instant.parse("2026-12-20T08:00:00Z");
        Instant lastAt = Instant.parse("2026-12-30T08:00:00Z");
        when(summary.getFirstReadAt()).thenReturn(firstAt);
        when(summary.getLastReadAt()).thenReturn(lastAt);
        when(sessionRepository.summarizeByItem(USER_ID, VOL1_ID)).thenReturn(summary);
        when(sessionRepository.sumDailyMinutesByItemSince(eq(USER_ID), eq(VOL1_ID), any(), eq("Asia/Shanghai")))
                .thenReturn(List.of());

        ReaderReadingSession session = new ReaderReadingSession();
        session.setId(UUID.randomUUID());
        session.setOwnerUserId(USER_ID);
        session.setReaderItemId(VOL1_ID);
        session.setStartedAt(lastAt);
        session.setEndedAt(lastAt.plusSeconds(900));
        session.setDurationSeconds(900);
        when(sessionRepository.findByOwnerUserIdAndReaderItemIdOrderByStartedAtDesc(eq(USER_ID), eq(VOL1_ID), any()))
                .thenReturn(List.of(session));

        var dto = service.getItemActivity(USER_ID, VOL1_ID, 14);
        verify(itemService).requireItem(USER_ID, VOL1_ID);
        assertThat(dto.totalDurationSeconds()).isEqualTo(2700L);
        assertThat(dto.sessionCount()).isEqualTo(3L);
        assertThat(dto.avgSessionSeconds()).isEqualTo(900L);
        assertThat(dto.dailyMinutes()).hasSize(14);
        assertThat(dto.recentSessions()).hasSize(1);
    }

    @Test
    @DisplayName("阅读目标更新后落库并返回实时今日/本周/年度达成度")
    void goalUpdateAndHeatmapLevelScale() {
        ReaderAnalyticsService service = new ReaderAnalyticsService(
                itemService, sessionRepository, goalRepository, progressRepository,
                systemInstanceConfigService, sharedSpaceAccessQuery);
        when(systemInstanceConfigService.timeZone()).thenReturn(ZoneId.of("UTC"));
        when(sharedSpaceAccessQuery.canBrowse(USER_ID)).thenReturn(false);

        ReaderReadingGoal stored = new ReaderReadingGoal();
        stored.setOwnerUserId(USER_ID);
        when(goalRepository.findByOwnerUserId(USER_ID)).thenReturn(Optional.of(stored));
        when(sessionRepository.sumDurationSecondsSince(eq(USER_ID), any())).thenReturn(3600L);
        when(progressRepository.countVisibleCompletedBetween(eq(USER_ID), eq(null), any(), any()))
                .thenReturn(5L);

        var updated = service.updateGoal(USER_ID, new UpdateReadingGoalRequest(45, 300, 24));
        verify(goalRepository).saveAndFlush(stored);
        assertThat(updated.dailyMinutesTarget()).isEqualTo(45);
        assertThat(updated.weeklyMinutesTarget()).isEqualTo(300);
        assertThat(updated.yearlyBooksTarget()).isEqualTo(24);
        assertThat(updated.todayMinutes()).isEqualTo(60);
        assertThat(updated.yearCompletedBooks()).isEqualTo(5);

        assertThat(ReaderAnalyticsService.heatmapLevel(0)).isEqualTo(0);
        assertThat(ReaderAnalyticsService.heatmapLevel(10)).isEqualTo(1);
        assertThat(ReaderAnalyticsService.heatmapLevel(20)).isEqualTo(2);
        assertThat(ReaderAnalyticsService.heatmapLevel(45)).isEqualTo(3);
        assertThat(ReaderAnalyticsService.heatmapLevel(90)).isEqualTo(4);

        var dayView = mock(ReaderReadingSessionRepository.DailyMinutesView.class);
        when(dayView.getDay()).thenReturn(LocalDate.of(2026, 6, 1));
        when(dayView.getMinutes()).thenReturn(45L);
        when(sessionRepository.sumDailyMinutesBetween(eq(USER_ID), any(), any(), eq("UTC")))
                .thenReturn(List.of(dayView));
        var heatmap = service.getYearlyHeatmap(USER_ID, 2026);
        assertThat(heatmap.year()).isEqualTo(2026);
        assertThat(heatmap.days()).hasSize(365);
        assertThat(heatmap.activeDays()).isEqualTo(1);
        assertThat(heatmap.totalMinutes()).isEqualTo(45L);
    }

    @Test
    @DisplayName("系列详情按卷聚合进度，并优先推荐第一本未读卷作为续读目标")
    void seriesDetailAggregatesProgressAndNextVolume() {
        ReaderSeriesService service = new ReaderSeriesService(
                seriesQueryRepository, progressRepository, itemService, fileMetadataQueryService, sharedSpaceAccessQuery);
        when(sharedSpaceAccessQuery.canBrowse(USER_ID)).thenReturn(true);

        ReaderItem v1 = volume(VOL1_ID, "三体", "三体 I", 1);
        ReaderItem v2 = volume(VOL2_ID, "三体", "三体 II 黑暗森林", 2);
        ReaderItem v3 = volume(VOL3_ID, "三体", "三体 III 死神永生", 3);
        String seriesKey = ReaderSeriesService.encodeSeriesKey("三体");
        assertThat(ReaderSeriesService.tryDecodeSeriesKey(seriesKey)).isEqualTo("三体");

        when(seriesQueryRepository.findVisibleVolumesBySeriesName(USER_ID, true, "三体"))
                .thenReturn(List.of(v1, v2, v3));
        ReaderProgress p1 = new ReaderProgress();
        p1.setReaderItemId(VOL1_ID);
        p1.setReadingStatus("COMPLETED");
        p1.setProgressPercent(BigDecimal.ONE);
        when(progressRepository.findByOwnerUserIdAndReaderItemIdIn(eq(USER_ID), any()))
                .thenReturn(List.of(p1));
        when(itemService.bookshelfItemIds(eq(USER_ID), any())).thenReturn(Set.of(VOL1_ID));
        when(itemService.collectionIdsByItem(eq(USER_ID), any())).thenReturn(Map.of());
        when(itemService.toDto(any(), any(Boolean.class), any(), any(), any())).thenAnswer(inv -> {
            ReaderItem it = inv.getArgument(0);
            return new ReaderItemDto(
                    it.getId(), null, it.getItemType(), it.getContentKind(), it.getTitle(),
                    it.getAuthorName(), null, null, null, null, null, null, List.of(), null, null,
                    null, null, false, null, "PERSONAL", 0, "READY", null, null);
        });

        var detail = service.getSeriesDetail(USER_ID, seriesKey, null);
        assertThat(detail.seriesName()).isEqualTo("三体");
        assertThat(detail.volumeCount()).isEqualTo(3);
        assertThat(detail.completedVolumeCount()).isEqualTo(1);
        assertThat(detail.aggregateProgress()).isBetween(0.33, 0.34);
        assertThat(detail.nextVolumeItemId()).isEqualTo(VOL2_ID);
        assertThat(detail.volumes()).hasSize(3);
    }

    private ReaderItem volume(UUID id, String seriesName, String title, int volumeNo) {
        ReaderItem item = new ReaderItem();
        item.setId(id);
        item.setOwnerUserId(USER_ID);
        item.setItemType("EPUB");
        item.setContentKind("TEXT");
        item.setTitle(title);
        item.setAuthorName("刘慈欣");
        item.setExternalIds(Map.of("seriesName", seriesName, "volumeNumber", volumeNo));
        return item;
    }
}
