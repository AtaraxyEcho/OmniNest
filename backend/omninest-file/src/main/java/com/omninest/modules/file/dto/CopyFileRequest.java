package com.omninest.modules.file.dto;

import com.omninest.modules.file.domain.SpaceType;
import io.swagger.v3.oas.annotations.media.Schema;
import java.util.UUID;

/**
 * 文件复制请求体。
 *
 * @param targetParentId 目标父文件夹 ID，null 表示复制到根目录
 * @param spaceType 目标空间；null 时沿用源空间，以兼容既有调用
 */
@Schema(description = "文件复制请求")
public record CopyFileRequest(
        @Schema(description = "目标父文件夹 ID，null 表示复制到根目录") UUID targetParentId,
        @Schema(description = "目标空间，PERSONAL 或 SHARED") SpaceType spaceType
) {
}
