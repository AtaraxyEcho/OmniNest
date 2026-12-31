package com.omninest.modules.reader.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.reader.domain.ReaderAnnotation;
import com.omninest.modules.reader.dto.ReaderDtos.CreateAnnotationRequest;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderAnnotationDto;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateAnnotationRequest;
import com.omninest.modules.reader.repository.ReaderAnnotationRepository;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 阅读批注服务：管理高亮批注的创建、查询、更新与删除。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ReaderAnnotationService {

    private static final String DEFAULT_STYLE = "highlight";
    private static final Set<String> ALLOWED_STYLES = Set.of("highlight", "underline", "wavy");

    private final ReaderAnnotationRepository annotationRepository;
    private final MediaSyncEventService syncEventService;
    private final ReaderItemService readerItemService;
    private final TransactionTemplate transactionTemplate;

    /**
     * 列出指定条目的所有批注。
     *
     * @param ownerUserId  所有者用户 ID
     * @param readerItemId 阅读条目 ID
     * @return 批注列表
     */
    @Transactional(readOnly = true)
    public List<ReaderAnnotationDto> listAnnotations(UUID ownerUserId, UUID readerItemId) {
        readerItemService.requireItem(ownerUserId, readerItemId);
        return annotationRepository.findByOwnerUserIdAndReaderItemIdOrderByCreatedAtDesc(ownerUserId, readerItemId)
                .stream()
                .map(this::toDto)
                .toList();
    }

    /**
     * 创建批注。
     *
     * @param ownerUserId  所有者用户 ID
     * @param readerItemId 阅读条目 ID
     * @param request      创建请求
     * @return 创建的批注 DTO
     */
    // 不叠加外层事务：落库走 REQUIRES_NEW，外层持连接等待第二条连接会在
    // 虚拟线程并发下耗尽连接池。前置校验是只读调用，各自独立事务即可。
    public ReaderAnnotationDto createAnnotation(UUID ownerUserId, UUID readerItemId, CreateAnnotationRequest request) {
        if (request == null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "批注请求参数不能为空");
        }
        if (request.endOffset() < request.startOffset()) {
            // 倒挂的区间会被原样落库：高亮绘制与跳转都要按 start<=end 前提算长度与位置。
            throw new BusinessException(ErrorCode.PARAM_ERROR, "批注结束偏移不能小于起始偏移");
        }
        readerItemService.requireItem(ownerUserId, readerItemId);
        String clientOperationId = normalizeClientOperationId(request.clientOperationId());
        ReaderAnnotation existing = findExistingByClientOperationId(ownerUserId, readerItemId, clientOperationId);
        if (existing != null) {
            return toDto(existing);
        }

        ReaderAnnotation annotation = new ReaderAnnotation();
        annotation.setOwnerUserId(ownerUserId);
        annotation.setReaderItemId(readerItemId);
        annotation.setChapterId(normalizeChapterId(request.chapterId()));
        annotation.setClientOperationId(clientOperationId);
        annotation.setStartOffset(request.startOffset());
        annotation.setEndOffset(request.endOffset());
        annotation.setHighlightText(request.highlightText());
        annotation.setNote(request.note());
        if (request.color() != null && !request.color().isBlank()) {
            annotation.setColor(request.color());
        }
        String normalizedStyle = normalizeStyle(request.style());
        annotation.setStyle(normalizedStyle != null ? normalizedStyle : DEFAULT_STYLE);
        try {
            ReaderAnnotation saved = saveInNewTransaction(ownerUserId, annotation);
            log.info(
                    "创建批注: userId={}, itemId={}, startOffset={}, endOffset={}",
                    ownerUserId,
                    readerItemId,
                    request.startOffset(),
                    request.endOffset()
            );
            return toDto(saved);
        } catch (DataIntegrityViolationException exception) {
            return resolveCreateConflict(ownerUserId, readerItemId, clientOperationId, exception);
        }
    }

    /**
     * 在独立新事务里原子落库实体与同步事件。
     *
     * <p>PostgreSQL 命中唯一约束后会把当前事务置为 aborted 态，同一事务里的后续语句一律报
     * "current transaction is aborted"；冲突回查必须换一个事务，否则离线队列重放并发撞上同一
     * {@code clientOperationId} 时，本应幂等返回已有记录的分支会变成 500。同步事件与实体处于
     * 同一独立事务，防止外层回滚丢失多端同步记录。</p>
     */
    private ReaderAnnotation saveInNewTransaction(UUID ownerUserId, ReaderAnnotation annotation) {
        TransactionTemplate template = new TransactionTemplate(
                transactionTemplate.getTransactionManager());
        template.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        return template.execute(status -> {
            ReaderAnnotation saved = annotationRepository.saveAndFlush(annotation);
            recordAnnotationEvent(ownerUserId, saved, SyncAction.CREATED);
            return saved;
        });
    }

    /**
     * 更新批注（仅允许更新备注和颜色）。
     *
     * @param ownerUserId  所有者用户 ID
     * @param annotationId 批注 ID
     * @param request      更新请求
     * @return 更新后的批注 DTO
     */
    @Transactional(rollbackFor = Exception.class)
    public ReaderAnnotationDto updateAnnotation(UUID ownerUserId, UUID annotationId, UpdateAnnotationRequest request) {
        if (request == null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "批注更新请求参数不能为空");
        }
        ReaderAnnotation annotation = requireAnnotation(ownerUserId, annotationId);
        requireExpectedVersion(annotation.getVersion(), request.expectedVersion(), "批注");
        // null 表示本次不改备注；空串是用户把备注清空，保留高亮本体。
        if (request.note() != null) {
            annotation.setNote(request.note().isBlank() ? null : request.note());
        }
        if (request.color() != null && !request.color().isBlank()) {
            annotation.setColor(request.color());
        }
        String normalizedStyle = normalizeStyle(request.style());
        if (normalizedStyle != null) {
            annotation.setStyle(normalizedStyle);
        }
        ReaderAnnotation saved = annotationRepository.saveAndFlush(annotation);
        recordAnnotationEvent(ownerUserId, saved, SyncAction.UPDATED);
        log.info("更新批注: userId={}, annotationId={}", ownerUserId, annotationId);
        return toDto(saved);
    }

    /**
     * 删除批注。
     *
     * @param ownerUserId  所有者用户 ID
     * @param annotationId 批注 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void deleteAnnotation(UUID ownerUserId, UUID annotationId) {
        ReaderAnnotation annotation = requireAnnotation(ownerUserId, annotationId);
        annotationRepository.delete(annotation);
        recordAnnotationEvent(ownerUserId, annotation, SyncAction.DELETED);
        log.info("删除批注: userId={}, annotationId={}", ownerUserId, annotationId);
    }

    /**
     * 查找批注并校验所有权。
     */
    private ReaderAnnotation requireAnnotation(UUID ownerUserId, UUID annotationId) {
        return annotationRepository.findById(annotationId)
                .filter(a -> a.getOwnerUserId().equals(ownerUserId))
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "批注不存在"));
    }

    /**
     * 实体转 DTO。
     */
    private ReaderAnnotationDto toDto(ReaderAnnotation annotation) {
        String style = annotation.getStyle();
        return new ReaderAnnotationDto(
                annotation.getId(),
                annotation.getReaderItemId(),
                annotation.getChapterId(),
                annotation.getStartOffset(),
                annotation.getEndOffset(),
                annotation.getHighlightText(),
                annotation.getNote(),
                annotation.getColor(),
                (style == null || style.isBlank()) ? DEFAULT_STYLE : style,
                annotation.getCreatedAt(),
                annotation.getVersion()
        );
    }

    /**
     * 校验客户端最后看到的版本。
     *
     * <p>缺省时不校验（旧客户端与本地优先队列的离线重放没有版本可带）；一旦提供，
     * 与当前版本不一致说明另一端已改过，必须拒绝本次后写覆盖。</p>
     */
    private static void requireExpectedVersion(Long currentVersion, Long expectedVersion, String label) {
        if (expectedVersion == null) {
            return;
        }
        if (!expectedVersion.equals(currentVersion)) {
            throw new BusinessException(ErrorCode.CONFLICT, label + "已被其他设备修改，请刷新后重试");
        }
    }

    /**
     * 规范化客户端操作号。
     */
    private String normalizeClientOperationId(String clientOperationId) {
        if (clientOperationId == null || clientOperationId.isBlank()) {
            return null;
        }
        return clientOperationId.trim();
    }

    /**
     * 规范化批注样式：缺省返回 {@code null}，非白名单值显式拒绝。
     */
    private String normalizeStyle(String style) {
        if (style == null || style.isBlank()) {
            return null;
        }
        String normalized = style.trim().toLowerCase(Locale.ROOT);
        if (!ALLOWED_STYLES.contains(normalized)) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的批注样式");
        }
        return normalized;
    }

    /**
     * 规范化章节标识。
     *
     * @param chapterId 客户端章节标识
     * @return 去除首尾空白后的章节标识，空值返回 {@code null}
     */
    private String normalizeChapterId(String chapterId) {
        if (chapterId == null || chapterId.isBlank()) {
            return null;
        }
        return chapterId.trim();
    }

    /**
     * 按客户端操作号查找已创建批注。
     */
    private ReaderAnnotation findExistingByClientOperationId(
            UUID ownerUserId,
            UUID readerItemId,
            String clientOperationId
    ) {
        if (clientOperationId == null) {
            return null;
        }
        return annotationRepository
                .findByOwnerUserIdAndReaderItemIdAndClientOperationId(ownerUserId, readerItemId, clientOperationId)
                .orElse(null);
    }

    /**
     * 处理并发创建导致的唯一约束冲突。
     */
    private ReaderAnnotationDto resolveCreateConflict(
            UUID ownerUserId,
            UUID readerItemId,
            String clientOperationId,
            DataIntegrityViolationException exception
    ) {
        ReaderAnnotation existing = findExistingByClientOperationId(ownerUserId, readerItemId, clientOperationId);
        if (existing != null) {
            return toDto(existing);
        }
        throw exception;
    }

    private void recordAnnotationEvent(UUID ownerUserId, ReaderAnnotation annotation, SyncAction action) {
        syncEventService.record(
                ownerUserId,
                SyncScope.READER,
                "READER_ANNOTATION",
                annotation.getId() == null ? null : annotation.getId().toString(),
                action,
                annotation.getVersion(),
                Map.of("readerItemId", annotation.getReaderItemId().toString())
        );
    }
}
