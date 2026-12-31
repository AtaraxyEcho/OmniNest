package com.omninest.modules.reader.domain;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import java.math.BigDecimal;
import java.util.Locale;
import java.util.Set;

/**
 * 用户级阅读状态枚举常量与归一规则（纯 3 态：UNREAD / READING / COMPLETED）。
 */
public final class ReaderReadingStatus {

    public static final String UNREAD = "UNREAD";
    public static final String READING = "READING";
    public static final String COMPLETED = "COMPLETED";

    /** 统一自动完读判定阈值（progress_percent 存储为 0~1 比例，0.90 即 90%）。 */
    public static final BigDecimal AUTO_COMPLETE_THRESHOLD = new BigDecimal("0.90");

    private static final Set<String> VALID_VALUES = Set.of(UNREAD, READING, COMPLETED);

    private ReaderReadingStatus() {
    }

    /**
     * 校验并规范化外部传入的阅读状态参数。
     */
    public static String requireValid(String raw) {
        if (raw == null || raw.isBlank()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "阅读状态不能为空");
        }
        String normalized = raw.trim().toUpperCase(Locale.ROOT);
        if (!VALID_VALUES.contains(normalized)) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的阅读状态: " + raw);
        }
        return normalized;
    }

    /**
     * 校验可选筛选条件中的阅读状态，空串返回空。
     */
    public static String normalizeFilterOrNull(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        return requireValid(raw);
    }

    /**
     * 根据当前进度实体推导对外展示的有效阅读状态。
     */
    public static String effectiveStatus(ReaderProgress progress) {
        if (progress == null) {
            return UNREAD;
        }
        String persisted = progress.getReadingStatus();
        if (persisted != null && VALID_VALUES.contains(persisted)) {
            return persisted;
        }
        return fromProgressPercent(progress.getProgressPercent());
    }

    /**
     * 仅依据进度比例推导默认状态。
     */
    public static String fromProgressPercent(BigDecimal progressPercent) {
        if (progressPercent == null || progressPercent.compareTo(BigDecimal.ZERO) <= 0) {
            return UNREAD;
        }
        if (progressPercent.compareTo(AUTO_COMPLETE_THRESHOLD) >= 0) {
            return COMPLETED;
        }
        return READING;
    }
}
