package com.omninest.modules.file.domain;

import lombok.AllArgsConstructor;
import lombok.Getter;

/**
 * 文件来源类型。
 *
 * @author OmniNest
 */
@Getter
@AllArgsConstructor
public enum SourceType {
    LOCAL("LOCAL"),
    LOCAL_FILESYSTEM("LOCAL_FILESYSTEM"),
    EXTERNAL("EXTERNAL"),
    RCLONE("RCLONE"),
    SHARE("SHARE");

    public static final String DERIVED_VALUE = "DERIVED";

    private final String value;

    /**
     * 判断来源类型是否为不落主对象存储的只读引用节点（本地挂载或外部云端引用）。
     *
     * @param sourceType 来源类型字符串
     * @return 只读引用节点返回 {@code true}
     */
    public static boolean isNonManagedReference(String sourceType) {
        return LOCAL_FILESYSTEM.value.equals(sourceType)
                || EXTERNAL.value.equals(sourceType);
    }

    /**
     * 判断来源类型是否应从通用网盘目录树、搜索、收藏与配额视图中隐藏。
     *
     * @param sourceType 来源类型字符串
     * @return 需隐藏返回 {@code true}
     */
    public static boolean isHiddenFromFileManager(String sourceType) {
        return DERIVED_VALUE.equals(sourceType) || isNonManagedReference(sourceType);
    }

    public static SourceType fromValue(String value) {
        for (SourceType type : values()) {
            if (type.value.equalsIgnoreCase(value)) {
                return type;
            }
        }
        throw new IllegalArgumentException("未知的来源类型: " + value);
    }
}
