package com.omninest.modules.weather.dto;

import io.swagger.v3.oas.annotations.media.Schema;

/**
 * 天气城市搜索候选项。
 *
 * @param id 和风天气城市位置 ID
 * @param name 城市或地区名称
 * @param adm2 上级行政区划（地级市）
 * @param adm1 一级行政区划（省/直辖市/州）
 * @param country 国家名称
 * @param lat 纬度
 * @param lon 经度
 * @author OmniNest
 */
@Schema(description = "天气城市搜索候选项")
public record WeatherCityDto(
        @Schema(description = "位置 ID") String id,
        @Schema(description = "城市名称") String name,
        @Schema(description = "上级行政区划（市）") String adm2,
        @Schema(description = "一级行政区划（省/州）") String adm1,
        @Schema(description = "国家") String country,
        @Schema(description = "纬度") String lat,
        @Schema(description = "经度") String lon
) {
}
