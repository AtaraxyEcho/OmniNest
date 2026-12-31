package com.omninest.modules.video.service;

import com.omninest.modules.video.dto.MovieDtos.ScrapeCandidateDto;
import java.util.List;
import java.util.Optional;

public interface MetadataProvider {
    String providerName();

    List<ScrapeCandidateDto> search(FileNameGuess guess);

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
