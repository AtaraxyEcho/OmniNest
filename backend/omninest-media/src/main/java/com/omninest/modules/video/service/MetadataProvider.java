package com.omninest.modules.video.service;

import com.omninest.modules.video.dto.MovieDtos.ScrapeCandidateDto;
import java.util.List;
import java.util.Optional;

public interface MetadataProvider {
    String providerName();

    /** 该提供器在配置中心是否已开启。 */
    default boolean isEnabled() {
        return true;
    }

    /** 该提供器所需的鉴权凭据（如 API Key / Token）是否已就绪。 */
    default boolean isConfigured() {
        return true;
    }

    List<ScrapeCandidateDto> search(FileNameGuess guess);

    /**
     * 按提供器外部 ID 直拉完整详情（用于手动匹配选定候选，避免用原文件名重搜漏掉或丢失详情字段）。
     */
    default Optional<ScrapeCandidateDto> fetchByExternalId(String externalId, boolean tv) {
        return Optional.empty();
    }

    /**
     * 代理下载本提供器候选条目的远程预览图（海报/背景图），默认不支持。
     */
    default Optional<ImagePreview> downloadImagePreview(String imageUrl) {
        return Optional.empty();
    }

    /**
     * 刮削候选远程预览图字节与 MIME 类型。
     */
    record ImagePreview(byte[] content, String mimeType) {
    }
}
