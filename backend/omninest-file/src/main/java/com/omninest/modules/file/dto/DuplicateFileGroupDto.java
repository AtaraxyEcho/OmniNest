package com.omninest.modules.file.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import java.util.List;

/**
 * 按服务端 SHA-256 聚合的重复文件分组明细。
 *
 * @param sha256 文件内容 SHA-256 摘要
 * @param fileCount 组内活跃文件总数
 * @param singleFileBytes 单份文件大小（字节）
 * @param reclaimableBytes 保留 1 份后可释放的字节数
 * @param items 组内文件列表（按创建时间升序，首项建议保留）
 * @author OmniNest
 */
@Schema(description = "重复文件分组明细")
public record DuplicateFileGroupDto(
        String sha256,
        long fileCount,
        long singleFileBytes,
        long reclaimableBytes,
        List<DuplicateFileItemDto> items
) {
}
