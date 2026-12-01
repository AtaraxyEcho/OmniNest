package com.omninest.modules.file.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import java.time.Instant;
import java.util.UUID;

/**
 * 重复文件分组中的单个文件明细。
 *
 * @param id 文件节点 ID
 * @param parentId 所在父目录 ID，根目录为 null
 * @param name 文件名称
 * @param path 文件规范化路径
 * @param mimeType MIME 类型
 * @param sizeBytes 文件大小（字节）
 * @param createdAt 创建时间
 * @param updatedAt 更新时间
 * @param recommendedKeep 是否建议保留（每组最早创建的一份为 true）
 * @author OmniNest
 */
@Schema(description = "重复文件分组中的单个文件明细")
public record DuplicateFileItemDto(
        UUID id,
        UUID parentId,
        String name,
        String path,
        String mimeType,
        long sizeBytes,
        Instant createdAt,
        Instant updatedAt,
        boolean recommendedKeep
) {
}
