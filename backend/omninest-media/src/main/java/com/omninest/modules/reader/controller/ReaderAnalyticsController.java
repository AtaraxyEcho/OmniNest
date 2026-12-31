package com.omninest.modules.reader.controller;

import com.omninest.common.api.ApiResponse;
import com.omninest.common.api.PageResponse;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.Permissions;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderHeatmapDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemActivityDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderReadingGoalDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderSeriesDetailDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderSeriesSummaryDto;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateReadingGoalRequest;
import com.omninest.modules.reader.service.ReaderAnalyticsService;
import com.omninest.modules.reader.service.ReaderSeriesService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 阅读进阶分析与系列聚合控制器：单书活动明细、阅读目标、年度热力图与统一系列视图。
 */
@Tag(name = "阅读分析与系列", description = "单书阅读活动、阅读目标达成、年度热力图与书漫系列详情")
@RestController
@RequiredArgsConstructor
public class ReaderAnalyticsController {

    private final CurrentUserContext currentUserContext;
    private final ReaderAnalyticsService analyticsService;
    private final ReaderSeriesService seriesService;

    // ==================== 单书活动明细 ====================

    @Operation(summary = "获取单书阅读活动报告", description = "返回本作累计阅读时长、会话数、日分布与最近 20 条阅读会话")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/items/{itemId}/activity")
    ApiResponse<ReaderItemActivityDto> getItemActivity(
            @PathVariable UUID itemId,
            @RequestParam(defaultValue = "30") int days
    ) {
        return ApiResponse.success(analyticsService.getItemActivity(
                currentUserContext.requireCurrentUserId(), itemId, days));
    }

    // ==================== 阅读目标与热力图 ====================

    @Operation(summary = "获取个人阅读目标与达成进度")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/stats/goals")
    ApiResponse<ReaderReadingGoalDto> getGoals() {
        return ApiResponse.success(analyticsService.getGoalProgress(currentUserContext.requireCurrentUserId()));
    }

    @Operation(summary = "更新个人阅读目标")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PutMapping("/api/v1/reader/stats/goals")
    ApiResponse<ReaderReadingGoalDto> updateGoals(@Valid @RequestBody UpdateReadingGoalRequest request) {
        return ApiResponse.success(analyticsService.updateGoal(currentUserContext.requireCurrentUserId(), request));
    }

    @Operation(summary = "获取年度 365 天阅读热力图")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/stats/heatmap")
    ApiResponse<ReaderHeatmapDto> getHeatmap(@RequestParam(required = false) Integer year) {
        return ApiResponse.success(analyticsService.getYearlyHeatmap(currentUserContext.requireCurrentUserId(), year));
    }

    // ==================== 统一系列视图 ====================

    @Operation(summary = "分页获取书库系列列表")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/series")
    ApiResponse<PageResponse<ReaderSeriesSummaryDto>> listSeries(
            @RequestParam(required = false) String query,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size
    ) {
        var result = seriesService.listSeries(currentUserContext.requireCurrentUserId(), query, page, size);
        return ApiResponse.success(PageResponse.of(
                result.getContent(), result.getNumber(), result.getSize(), result.getTotalElements()));
    }

    @Operation(summary = "获取系列详情与有序分卷")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/series/detail")
    ApiResponse<ReaderSeriesDetailDto> getSeriesDetailByQuery(
            @RequestParam(required = false) String seriesKey,
            @RequestParam(required = false) String name
    ) {
        return ApiResponse.success(seriesService.getSeriesDetail(
                currentUserContext.requireCurrentUserId(), seriesKey, name));
    }

    @Operation(summary = "按系列键获取系列详情与有序分卷")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/series/{seriesKey}")
    ApiResponse<ReaderSeriesDetailDto> getSeriesDetailByPath(@PathVariable String seriesKey) {
        return ApiResponse.success(seriesService.getSeriesDetail(
                currentUserContext.requireCurrentUserId(), seriesKey, null));
    }
}
