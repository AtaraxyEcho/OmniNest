package com.omninest.modules.music.service;

import com.omninest.modules.music.domain.MusicTrack;
import com.omninest.modules.music.dto.MusicDtos.MusicScrapeCandidateDto;
import java.util.List;
import java.util.Locale;

/**
 * 音乐元数据刮削提供方抽象。
 *
 * @author OmniNest
 */
public interface MusicMetadataProvider {

    /** 面向展示的提供方名称，如 {@code iTunes}、{@code MusicBrainz}。 */
    String providerName();

    /** 供查询筛选与外部标识使用的稳定小写标识。 */
    default String providerId() {
        return providerName() == null ? "" : providerName().trim().toLowerCase(Locale.ROOT);
    }

    /** 瀑布流与聚合排序优先级，数值越小越先执行。 */
    default int priority() {
        return 100;
    }

    /** 该提供方在配置中心是否已开启。 */
    default boolean isEnabled() {
        return true;
    }

    List<MusicScrapeCandidateDto> search(MusicTrack track);

    /**
     * 支持手动自定义关键词、艺人过滤以及批量限流模式的候选查询。
     *
     * @param track 目标本地曲目
     * @param customQuery 用户手动输入的搜索词（可为空，回退到曲目标签）
     * @param customArtist 用户手动输入的艺人过滤词（可为空）
     * @param batchMode 是否处于整库批量刮削任务（启用更保守的公网节流）
     * @return 排序后的候选列表
     */
    default List<MusicScrapeCandidateDto> search(
            MusicTrack track,
            String customQuery,
            String customArtist,
            boolean batchMode
    ) {
        return search(track);
    }
}
