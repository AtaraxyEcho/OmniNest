package com.omninest.modules.file.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import java.util.UUID;

/**
 * 定向分享转存结果，只返回接收者新副本的信息。
 *
 * @param targetNodeId 新副本节点 ID
 * @param name 新副本名称
 * @param nodeType 新副本类型
 * @param sizeBytes 根节点字节数，文件夹为 0
 */
@Schema(description = "定向分享转存结果")
public record ShareTransferResult(
        @Schema(description = "新副本节点 ID") UUID targetNodeId,
        @Schema(description = "新副本名称") String name,
        @Schema(description = "新副本类型") String nodeType,
        @Schema(description = "根节点字节数") long sizeBytes
) {
}
