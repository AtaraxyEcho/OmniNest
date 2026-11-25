package com.omninest.modules.user.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** 管理员重置用户密码请求。 */
@Schema(description = "管理员重置用户密码请求")
public record AdminResetPasswordRequest(
        @Schema(description = "新密码", example = "NewSecret123")
        @NotBlank(message = "新密码不能为空")
        @Size(min = 8, max = 64, message = "密码长度必须在 8 到 64 个字符之间")
        String newPassword,
        @Schema(description = "是否要求用户下次登录修改密码", example = "true")
        boolean requirePasswordChange
) {
}
