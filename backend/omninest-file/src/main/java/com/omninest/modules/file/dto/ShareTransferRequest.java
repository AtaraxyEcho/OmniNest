package com.omninest.modules.file.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import java.util.UUID;

/**
 * 定向分享转存请求。
 *
 * @param targetParentId 接收者个人空间目标目录，null 表示根目录
 */
@Schema(description = "定向分享转存请求")
public record ShareTransferRequest(
        @Schema(description = "接收者个人空间目标文件夹 ID，null 表示根目录") UUID targetParentId
) {
}
