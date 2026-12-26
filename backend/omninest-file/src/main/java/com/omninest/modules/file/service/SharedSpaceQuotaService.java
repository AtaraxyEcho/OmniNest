package com.omninest.modules.file.service;

import com.omninest.common.config.ConfigValueProvider;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.domain.SharedSpaceUsage;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.domain.UploadStatus;
import com.omninest.modules.file.dto.FileTypeStatsDto;
import com.omninest.modules.file.dto.SharedSpaceUsageDto;
import com.omninest.modules.file.repository.FileMetricsRepository;
import com.omninest.modules.file.repository.FileUploadSessionRepository;
import com.omninest.modules.file.repository.SharedSpaceUsageProjection;
import com.omninest.modules.file.repository.SharedSpaceUsageRepository;
import com.omninest.modules.quota.port.SharedSpaceUsageReconcile;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 共享空间配额服务，管理共享空间的容量限制、用量统计和账本对账。
 *
 * @author OmniNest
 */
@Service
@Slf4j
public class SharedSpaceQuotaService implements SharedSpaceUsageReconcile {

    private static final List<String> ACTIVE_RESERVATION_STATUSES = List.of(
            UploadStatus.CREATED.getValue(),
            UploadStatus.UPLOADING.getValue(),
            UploadStatus.FINALIZING.getValue(),
            UploadStatus.SCANNING.getValue()
    );

    private final SharedSpaceUsageRepository usageRepository;
    private final FileMetricsRepository fileMetricsRepository;
    private final ConfigValueProvider configValueProvider;
    private final FileUploadSessionRepository uploadSessionRepository;

    @Autowired
    public SharedSpaceQuotaService(
            SharedSpaceUsageRepository usageRepository,
            FileMetricsRepository fileMetricsRepository,
            ConfigValueProvider configValueProvider,
            FileUploadSessionRepository uploadSessionRepository
    ) {
        this.usageRepository = usageRepository;
        this.fileMetricsRepository = fileMetricsRepository;
        this.configValueProvider = configValueProvider;
        this.uploadSessionRepository = uploadSessionRepository;
    }

    SharedSpaceQuotaService(
            SharedSpaceUsageRepository usageRepository,
            FileMetricsRepository fileMetricsRepository,
            ConfigValueProvider configValueProvider
    ) {
        this(usageRepository, fileMetricsRepository, configValueProvider, null);
    }

    private static final String CONFIG_MAX_BYTES = "share.max-bytes";
    private static final String LEGACY_CONFIG_MAX_BYTES = "shared_space.max_bytes";
    // 数据库配置缺失时使用保守的 100GB 部署回退值；正常安装由 share.max-bytes 提供 300GB 默认值。
    private static final long DEFAULT_MAX_BYTES = 100L * 1024 * 1024 * 1024;

    /**
     * 检查共享空间是否有足够容量。
     */
    @Transactional(readOnly = true)
    public void checkQuota(long additionalBytes) {
        long maxBytes = configuredMaxBytes();
        if (maxBytes <= 0) {
            return;
        }
        SharedSpaceUsage usage = getUsage();
        long projected = usage.getUsedBytes() + usage.getReservedBytes() + Math.max(additionalBytes, 0L);
        if (projected > maxBytes) {
            throw new BusinessException(ErrorCode.FILE_QUOTA_EXCEEDED, "共享空间容量不足");
        }
    }

    /**
     * 为共享空间上传会话原子预留容量。
     *
     * <p>共享空间没有个人配额预留表可复用：这里在单行账本上同时守卫已用与已预留字节，
     * 多个成员并发创建上传会话时只有一个条件更新能成功，避免“并发会话都通过只读预检、
     * 超额数据全部写进隔离桶后才在晋升阶段一起失败”。</p>
     *
     * @param bytes 预留字节数
     */
    @Transactional(rollbackFor = Exception.class)
    public void reserve(long bytes) {
        if (bytes <= 0) {
            return;
        }
        SharedSpaceUsage usage = getUsage();
        int updated = usageRepository.tryReserve(
                usage.getId(), bytes, capacityCeiling(), Instant.now());
        if (updated == 0) {
            throw new BusinessException(ErrorCode.FILE_QUOTA_EXCEEDED, "共享空间容量不足");
        }
    }

    /**
     * 释放未结算的共享空间预留。
     *
     * @param bytes 释放字节数
     */
    @Transactional(rollbackFor = Exception.class)
    public void releaseReservation(long bytes) {
        if (bytes <= 0) {
            return;
        }
        SharedSpaceUsage usage = getUsage();
        usageRepository.releaseReservation(usage.getId(), bytes, Instant.now());
    }

    /**
     * 将共享空间上传预留结算为实际用量。
     *
     * @param reservedBytes 原预留字节数
     * @param committedBytes 实际写入字节数
     * @param files 新增文件数
     */
    @Transactional(rollbackFor = Exception.class)
    public void settleReservation(long reservedBytes, long committedBytes, long files) {
        SharedSpaceUsage usage = getUsage();
        usageRepository.settleReservation(
                usage.getId(),
                Math.max(reservedBytes, 0L),
                Math.max(committedBytes, 0L),
                Math.max(files, 0L),
                Instant.now()
        );
    }

    /**
     * 增加共享空间用量。
     *
     * <p>容量上限在同一条条件更新里判定，因此并发上传不会双双通过预检后把空间写超；
     * 更新 0 行即表示本次增量放不下。</p>
     *
     * @param bytes 新增字节数
     * @param files 新增文件数
     */
    @Transactional(rollbackFor = Exception.class)
    public void increaseUsage(long bytes, long files) {
        if (bytes <= 0 && files <= 0) {
            return;
        }
        SharedSpaceUsage usage = getUsage();
        int updated = usageRepository.tryIncreaseUsage(
                usage.getId(),
                Math.max(bytes, 0),
                Math.max(files, 0),
                capacityCeiling(),
                Instant.now()
        );
        if (updated == 0) {
            throw new BusinessException(ErrorCode.FILE_QUOTA_EXCEEDED, "共享空间容量不足");
        }
    }

    /**
     * 减少共享空间用量。
     *
     * @param bytes 释放字节数
     * @param files 释放文件数，删除整个文件夹时必须传子树内的真实文件数
     */
    @Transactional(rollbackFor = Exception.class)
    public void decreaseUsage(long bytes, long files) {
        if (bytes <= 0 && files <= 0) {
            return;
        }
        SharedSpaceUsage usage = getUsage();
        usageRepository.decreaseUsage(
                usage.getId(),
                Math.max(bytes, 0),
                Math.max(files, 0),
                Instant.now()
        );
    }

    /**
     * 获取共享空间用量 DTO。
     */
    @Transactional(readOnly = true)
    public SharedSpaceUsageDto getUsageDto() {
        SharedSpaceUsage usage = getUsage();
        long maxBytes = configuredMaxBytes();
        List<Object[]> rows = fileMetricsRepository.aggregateFileStatsByMimeTypeInSpace(SpaceType.SHARED);
        Map<String, long[]> typeStats = new LinkedHashMap<>();
        if (rows != null) {
            for (Object[] row : rows) {
                String mimeType = row[0] != null ? row[0].toString() : null;
                long count = ((Number) row[1]).longValue();
                long size = ((Number) row[2]).longValue();
                String category = resolveCategory(mimeType);
                long[] totals = typeStats.computeIfAbsent(category, key -> new long[2]);
                totals[0] += count;
                totals[1] += size;
            }
        }
        List<FileTypeStatsDto> distribution = typeStats.entrySet().stream()
                .map(entry -> new FileTypeStatsDto(
                        entry.getKey(),
                        entry.getValue()[0],
                        entry.getValue()[1]
                ))
                .toList();
        long activeBytes = typeStats.values().stream().mapToLong(value -> value[1]).sum();
        if (usage.getUsedBytes() > activeBytes && !distribution.isEmpty()) {
            List<FileTypeStatsDto> withRecycle = new ArrayList<>(distribution);
            withRecycle.add(new FileTypeStatsDto("历史版本与回收站", 0L, usage.getUsedBytes() - activeBytes));
            distribution = List.copyOf(withRecycle);
        }
        return new SharedSpaceUsageDto(usage.getUsedBytes(), maxBytes, usage.getFileCount(), distribution);
    }

    private String resolveCategory(String mimeType) {
        String value = mimeType == null ? "" : mimeType.toLowerCase(Locale.ROOT);
        if (value.startsWith("image/")) {
            return "图片";
        }
        if (value.startsWith("video/")) {
            return "视频";
        }
        if (value.startsWith("audio/")) {
            return "音频";
        }
        if (value.contains("pdf") || value.contains("document") || value.contains("text")) {
            return "文档";
        }
        if (value.contains("zip") || value.contains("rar") || value.contains("7z")) {
            return "压缩包";
        }
        return "其他";
    }

    /**
     * 按共享空间节点、历史版本与活跃未释放上传会话的实际字节重算单行账本。
     *
     * <p>同时对账 reserved_bytes，防止取消或异常中断造成共享空间预留额永久泄漏；
     * 数值一致时条件更新不动版本行，避免无谓推高乐观锁版本。</p>
     */
    @Transactional(rollbackFor = Exception.class)
    @Override
    public void reconcileUsage() {
        SharedSpaceUsage usage = getUsage();
        SharedSpaceUsageProjection actual = fileMetricsRepository.aggregateSharedSpaceUsage();
        Instant now = Instant.now();
        if (uploadSessionRepository != null) {
            long activeReservedBytes = Math.max(0L, uploadSessionRepository.sumActiveReservedBytesBySpaceType(
                    SpaceType.SHARED, ACTIVE_RESERVATION_STATUSES, now));
            int updated = usageRepository.reconcileToWithReserved(
                    usage.getId(),
                    actual.getTotalBytes(),
                    actual.getTotalFiles(),
                    activeReservedBytes,
                    now
            );
            if (updated > 0) {
                log.info("共享空间用量对账完成: usedBytes={}, fileCount={}, reservedBytes={}",
                        actual.getTotalBytes(), actual.getTotalFiles(), activeReservedBytes);
            }
            return;
        }
        int updated = usageRepository.reconcileTo(
                usage.getId(),
                actual.getTotalBytes(),
                actual.getTotalFiles(),
                now
        );
        if (updated > 0) {
            log.info("共享空间用量对账完成: usedBytes={}, fileCount={}",
                    actual.getTotalBytes(), actual.getTotalFiles());
        }
    }

    /**
     * 从 config_entries 读取 long 配置值。
     */
    private long getConfigLong(String key, String legacyKey, long defaultValue) {
        return configValueProvider.findByKey(key)
                .or(() -> configValueProvider.findByKey(legacyKey))
                .map(value -> {
                    try {
                        return Long.parseLong(value);
                    } catch (NumberFormatException e) {
                        log.warn("配置项{}值格式错误，使用默认值: {}", key, defaultValue);
                        return defaultValue;
                    }
                })
                .orElse(defaultValue);
    }

    /**
     * 共享空间容量上限，配置为 0 或负值表示不限制。
     */
    private long configuredMaxBytes() {
        return getConfigLong(CONFIG_MAX_BYTES, LEGACY_CONFIG_MAX_BYTES, DEFAULT_MAX_BYTES);
    }

    /**
     * 条件更新用的容量天花板：不限时取足够大的值，避免 usedBytes + delta 溢出比较恒真。
     */
    private long capacityCeiling() {
        long maxBytes = configuredMaxBytes();
        return maxBytes <= 0 ? Long.MAX_VALUE / 4 : maxBytes;
    }

    private SharedSpaceUsage getUsage() {
        return usageRepository.findFirstBy()
                .orElseThrow(() -> new BusinessException(ErrorCode.INTERNAL_ERROR, "共享空间用量记录不存在"));
    }
}
