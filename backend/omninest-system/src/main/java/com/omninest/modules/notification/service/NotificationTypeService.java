package com.omninest.modules.notification.service;

import com.omninest.common.audit.AdminAuditRecorder;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.notification.domain.NotificationType;
import com.omninest.modules.notification.dto.NotificationTypeDto;
import com.omninest.modules.notification.repository.NotificationTypeRepository;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 通知类型查询与配置服务。
 *
 * @author OmniNest
 */
@Service
public class NotificationTypeService {

    private final NotificationTypeRepository notificationTypeRepository;
    private final AdminAuditRecorder adminAuditRecorder;

    public NotificationTypeService(NotificationTypeRepository notificationTypeRepository) {
        this(notificationTypeRepository, null);
    }

    @Autowired
    public NotificationTypeService(
            NotificationTypeRepository notificationTypeRepository,
            AdminAuditRecorder adminAuditRecorder
    ) {
        this.notificationTypeRepository = notificationTypeRepository;
        this.adminAuditRecorder = adminAuditRecorder;
    }

    /**
     * 查询启用的通知类型。
     *
     * @return 已启用类型列表
     */
    @Transactional(readOnly = true)
    public List<NotificationTypeDto> listEnabled() {
        return notificationTypeRepository.findByEnabledTrueOrderBySortOrderAsc()
                .stream()
                .map(NotificationTypeDto::from)
                .toList();
    }

    /**
     * 查询全部通知类型。
     *
     * @return 全部类型列表
     */
    @Transactional(readOnly = true)
    public List<NotificationTypeDto> listAll() {
        return notificationTypeRepository.findAll()
                .stream()
                .map(NotificationTypeDto::from)
                .toList();
    }

    /**
     * 更新通知类型配置。
     *
     * @param id 类型标识
     * @param label 显示标签
     * @param description 类型描述
     * @param icon 图标名称
     * @param color 颜色值
     * @param sortOrder 排序序号
     * @param enabled 启用状态
     * @return 更新后的类型
     */
    @Transactional(rollbackFor = Exception.class)
    public NotificationTypeDto update(
            UUID id,
            String label,
            String description,
            String icon,
            String color,
            Integer sortOrder,
            Boolean enabled
    ) {
        NotificationType entity = notificationTypeRepository.findById(id)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "通知类型不存在: " + id));
        if (label != null) {
            entity.setLabel(label);
        }
        if (description != null) {
            entity.setDescription(description);
        }
        if (icon != null) {
            entity.setIcon(icon);
        }
        if (color != null) {
            entity.setColor(color);
        }
        if (sortOrder != null) {
            entity.setSortOrder(sortOrder);
        }
        if (enabled != null) {
            entity.setEnabled(enabled);
        }
        return NotificationTypeDto.from(notificationTypeRepository.save(entity));
    }

    /**
     * 在同一数据库事务内更新通知类型并记录管理员审计，保证变更与审计原子提交。
     */
    @Transactional(rollbackFor = Exception.class)
    public NotificationTypeDto updateWithAudit(
            UUID actorUserId,
            UUID id,
            String label,
            String description,
            String icon,
            String color,
            Integer sortOrder,
            Boolean enabled
    ) {
        NotificationTypeDto updated = update(id, label, description, icon, color, sortOrder, enabled);
        if (adminAuditRecorder != null && actorUserId != null) {
            Map<String, Object> changed = new LinkedHashMap<>();
            if (label != null) {
                changed.put("label", label);
            }
            if (description != null) {
                changed.put("description", description);
            }
            if (icon != null) {
                changed.put("icon", icon);
            }
            if (color != null) {
                changed.put("color", color);
            }
            if (sortOrder != null) {
                changed.put("sortOrder", sortOrder);
            }
            if (enabled != null) {
                changed.put("enabled", enabled);
            }
            adminAuditRecorder.recordWithMetadata(
                    actorUserId,
                    "ADMIN_NOTIFICATION_TYPE_UPDATE",
                    "notification_types",
                    id,
                    changed
            );
        }
        return updated;
    }
}
