package com.omninest.modules.reader.service;

import com.omninest.common.access.SharedSpaceAccessQuery;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.reader.domain.ReaderReadingGoal;
import com.omninest.modules.reader.domain.ReaderReadingSession;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderDailyMinutesDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderHeatmapDayDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderHeatmapDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemActivityDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderReadingGoalDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderSessionRecordDto;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateReadingGoalRequest;
import com.omninest.modules.reader.repository.ReaderProgressRepository;
import com.omninest.modules.reader.repository.ReaderReadingGoalRepository;
import com.omninest.modules.reader.repository.ReaderReadingSessionRepository;
import com.omninest.modules.user.service.SystemInstanceConfigService;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.Year;
import java.time.ZoneId;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 阅读进阶分析服务：单书阅读活动报告、个人阅读目标达成与年度 365 天阅读热力图。
 */
@Service
@RequiredArgsConstructor
public class ReaderAnalyticsService {

    private static final int RECENT_SESSIONS_LIMIT = 20;

    private final ReaderItemService itemService;
    private final ReaderReadingSessionRepository sessionRepository;
    private final ReaderReadingGoalRepository goalRepository;
    private final ReaderProgressRepository progressRepository;
    private final SystemInstanceConfigService systemInstanceConfigService;
    private final SharedSpaceAccessQuery sharedSpaceAccessQuery;

    /**
     * 获取单本书籍的专属阅读活动报告（累计时长、会话数、日分布与最近会话记录）。
     */
    @Transactional(readOnly = true)
    public ReaderItemActivityDto getItemActivity(UUID ownerUserId, UUID itemId, int days) {
        itemService.requireItem(ownerUserId, itemId);
        int safeDays = Math.max(7, Math.min(days, 90));
        ZoneId zone = systemInstanceConfigService.timeZone();
        LocalDate today = LocalDate.now(zone);
        Instant since = today.minusDays(safeDays - 1L).atStartOfDay(zone).toInstant();

        ReaderReadingSessionRepository.ItemSessionSummaryView summary =
                sessionRepository.summarizeByItem(ownerUserId, itemId);
        long sessionCount = summary != null && summary.getSessionCount() != null ? summary.getSessionCount() : 0L;
        long totalSeconds = summary != null && summary.getTotalSeconds() != null ? summary.getTotalSeconds() : 0L;
        long avgSeconds = sessionCount > 0 ? totalSeconds / sessionCount : 0L;
        Instant firstReadAt = summary != null ? summary.getFirstReadAt() : null;
        Instant lastReadAt = summary != null ? summary.getLastReadAt() : null;

        Map<LocalDate, Long> minutesByDay = new LinkedHashMap<>();
        for (int i = safeDays - 1; i >= 0; i--) {
            minutesByDay.put(today.minusDays(i), 0L);
        }
        for (ReaderReadingSessionRepository.DailyMinutesView row
                : sessionRepository.sumDailyMinutesByItemSince(ownerUserId, itemId, since, zoneDatabaseId(zone))) {
            if (row.getDay() != null) {
                minutesByDay.computeIfPresent(row.getDay(), (k, v) -> v + row.getMinutes());
            }
        }
        List<ReaderDailyMinutesDto> dailyMinutes = minutesByDay.entrySet().stream()
                .map(entry -> new ReaderDailyMinutesDto(entry.getKey(), entry.getValue().intValue()))
                .toList();

        List<ReaderSessionRecordDto> recentSessions = sessionRepository
                .findByOwnerUserIdAndReaderItemIdOrderByStartedAtDesc(
                        ownerUserId, itemId, PageRequest.of(0, RECENT_SESSIONS_LIMIT))
                .stream()
                .map(this::toSessionDto)
                .toList();

        return new ReaderItemActivityDto(
                itemId,
                totalSeconds,
                sessionCount,
                avgSeconds,
                firstReadAt,
                lastReadAt,
                dailyMinutes,
                recentSessions
        );
    }

    /**
     * 获取当前用户的阅读目标与今日/本周/今年实时达成数据。
     */
    @Transactional(readOnly = true)
    public ReaderReadingGoalDto getGoalProgress(UUID ownerUserId) {
        ReaderReadingGoal goal = goalRepository.findByOwnerUserId(ownerUserId).orElse(null);
        int dailyTarget = goal != null ? goal.getDailyMinutesTarget() : ReaderReadingGoal.DEFAULT_DAILY_MINUTES;
        int weeklyTarget = goal != null ? goal.getWeeklyMinutesTarget() : ReaderReadingGoal.DEFAULT_WEEKLY_MINUTES;
        int yearlyTarget = goal != null ? goal.getYearlyBooksTarget() : ReaderReadingGoal.DEFAULT_YEARLY_BOOKS;

        ZoneId zone = systemInstanceConfigService.timeZone();
        LocalDate today = LocalDate.now(zone);
        Instant todayStart = today.atStartOfDay(zone).toInstant();
        Instant weekStart = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
                .atStartOfDay(zone).toInstant();
        Instant yearStart = LocalDate.of(today.getYear(), 1, 1).atStartOfDay(zone).toInstant();
        Instant nextYearStart = LocalDate.of(today.getYear() + 1, 1, 1).atStartOfDay(zone).toInstant();

        int todayMinutes = (int) (sessionRepository.sumDurationSecondsSince(ownerUserId, todayStart) / 60L);
        int weekMinutes = (int) (sessionRepository.sumDurationSecondsSince(ownerUserId, weekStart) / 60L);
        SpaceType shared = sharedSpaceAccessQuery.canBrowse(ownerUserId) ? SpaceType.SHARED : null;
        int yearCompleted = (int) progressRepository.countVisibleCompletedBetween(
                ownerUserId, shared, yearStart, nextYearStart);

        return new ReaderReadingGoalDto(
                dailyTarget,
                weeklyTarget,
                yearlyTarget,
                todayMinutes,
                weekMinutes,
                yearCompleted,
                goal != null ? goal.getUpdatedAt() : null
        );
    }

    /**
     * 更新当前用户的每日/每周/年度阅读目标。
     */
    @Transactional(rollbackFor = Exception.class)
    public ReaderReadingGoalDto updateGoal(UUID ownerUserId, UpdateReadingGoalRequest request) {
        if (request == null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "阅读目标参数不能为空");
        }
        ReaderReadingGoal goal = goalRepository.findByOwnerUserId(ownerUserId).orElseGet(() -> {
            ReaderReadingGoal created = new ReaderReadingGoal();
            created.setOwnerUserId(ownerUserId);
            return created;
        });
        goal.setDailyMinutesTarget(request.dailyMinutesTarget());
        goal.setWeeklyMinutesTarget(request.weeklyMinutesTarget());
        goal.setYearlyBooksTarget(request.yearlyBooksTarget());
        goalRepository.saveAndFlush(goal);
        return getGoalProgress(ownerUserId);
    }

    /**
     * 获取指定自然年的 365/366 天阅读热力图。
     */
    @Transactional(readOnly = true)
    public ReaderHeatmapDto getYearlyHeatmap(UUID ownerUserId, Integer requestedYear) {
        ZoneId zone = systemInstanceConfigService.timeZone();
        int currentYear = LocalDate.now(zone).getYear();
        int year = requestedYear == null ? currentYear : Math.max(2000, Math.min(requestedYear, currentYear + 1));

        LocalDate firstDay = LocalDate.of(year, 1, 1);
        LocalDate nextYearFirstDay = LocalDate.of(year + 1, 1, 1);
        Instant start = firstDay.atStartOfDay(zone).toInstant();
        Instant end = nextYearFirstDay.atStartOfDay(zone).toInstant();

        Map<LocalDate, Integer> minutesByDay = new LinkedHashMap<>();
        int totalDays = Year.isLeap(year) ? 366 : 365;
        for (int i = 0; i < totalDays; i++) {
            minutesByDay.put(firstDay.plusDays(i), 0);
        }
        for (ReaderReadingSessionRepository.DailyMinutesView row
                : sessionRepository.sumDailyMinutesBetween(ownerUserId, start, end, zoneDatabaseId(zone))) {
            if (row.getDay() != null) {
                minutesByDay.computeIfPresent(row.getDay(), (k, v) -> v + (int) row.getMinutes());
            }
        }

        long totalMinutes = 0L;
        int activeDays = 0;
        List<ReaderHeatmapDayDto> days = new ArrayList<>(totalDays);
        for (Map.Entry<LocalDate, Integer> entry : minutesByDay.entrySet()) {
            int mins = entry.getValue();
            totalMinutes += mins;
            if (mins > 0) {
                activeDays++;
            }
            days.add(new ReaderHeatmapDayDto(entry.getKey(), mins, heatmapLevel(mins)));
        }

        SpaceType shared = sharedSpaceAccessQuery.canBrowse(ownerUserId) ? SpaceType.SHARED : null;
        int completedInYear = (int) progressRepository.countVisibleCompletedBetween(
                ownerUserId, shared, start, end);

        return new ReaderHeatmapDto(year, totalMinutes, activeDays, completedInYear, days);
    }

    /**
     * 按阅读时长映射到 0~4 五档热力色阶。
     */
    static int heatmapLevel(int minutes) {
        if (minutes <= 0) {
            return 0;
        }
        if (minutes < 15) {
            return 1;
        }
        if (minutes < 30) {
            return 2;
        }
        if (minutes < 60) {
            return 3;
        }
        return 4;
    }

    private ReaderSessionRecordDto toSessionDto(ReaderReadingSession session) {
        return new ReaderSessionRecordDto(
                session.getId(),
                session.getStartedAt(),
                session.getEndedAt(),
                session.getDurationSeconds()
        );
    }

    private String zoneDatabaseId(ZoneId zone) {
        String id = zone.getId();
        return "Z".equals(id) ? "UTC" : id;
    }
}
