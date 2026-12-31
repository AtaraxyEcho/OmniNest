package com.omninest.modules.photos.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.photos.domain.PhotoDisplayOrder;
import com.omninest.modules.photos.repository.PhotoDisplayOrderRepository;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 照片多视图自定义排序持久化服务。
 *
 * <p>将保存与删除封装在独立事务边界内，便于控制器在并发唯一键冲突或乐观锁冲突时
 * 干净地执行单次重试。</p>
 */
@Service
@RequiredArgsConstructor
public class PhotoDisplayOrderService {

    /** 单用户允许创建的自定义排序上下文上限，防止无限制写入绕过配额并拖垮全量加载。 */
    private static final int MAX_CONTEXTS_PER_USER = 128;

    private final PhotoDisplayOrderRepository displayOrderRepository;

    @Transactional(readOnly = true)
    public Map<String, List<UUID>> listDisplayOrders(UUID ownerUserId) {
        List<PhotoDisplayOrder> records = displayOrderRepository.findByOwnerUserIdOrderByUpdatedAtDesc(
                ownerUserId,
                PageRequest.of(0, MAX_CONTEXTS_PER_USER)
        );
        // 仅在旧单测未 stub 分页方法返回 null 时回退，避免无自定义排序用户每次多打一遍全表查询。
        if (records == null) {
            records = displayOrderRepository.findByOwnerUserId(ownerUserId);
        }
        Map<String, List<UUID>> orders = new LinkedHashMap<>();
        if (records != null) {
            int count = 0;
            for (PhotoDisplayOrder record : records) {
                if (++count > MAX_CONTEXTS_PER_USER) {
                    break;
                }
                orders.put(
                        record.getContextKey(),
                        record.getOrderedPhotoIds() == null ? List.of() : List.copyOf(record.getOrderedPhotoIds())
                );
            }
        }
        return orders;
    }

    @Transactional(rollbackFor = Exception.class)
    public List<UUID> saveDisplayOrder(UUID ownerUserId, String contextKey, List<UUID> dedupedPhotoIds) {
        Optional<PhotoDisplayOrder> existing =
                displayOrderRepository.findByOwnerUserIdAndContextKey(ownerUserId, contextKey);
        PhotoDisplayOrder record;
        if (existing.isPresent()) {
            record = existing.get();
        } else {
            if (displayOrderRepository.countByOwnerUserId(ownerUserId) >= MAX_CONTEXTS_PER_USER) {
                throw new BusinessException(
                        ErrorCode.PARAM_ERROR,
                        "照片自定义排序视图数量已达上限（" + MAX_CONTEXTS_PER_USER + "）"
                );
            }
            record = new PhotoDisplayOrder();
            record.setOwnerUserId(ownerUserId);
            record.setContextKey(contextKey);
        }
        record.setOrderedPhotoIds(new ArrayList<>(dedupedPhotoIds));
        displayOrderRepository.saveAndFlush(record);
        return dedupedPhotoIds;
    }

    @Transactional(rollbackFor = Exception.class)
    public void deleteDisplayOrder(UUID ownerUserId, String contextKey) {
        displayOrderRepository.deleteByOwnerUserIdAndContextKey(ownerUserId, contextKey);
        displayOrderRepository.flush();
    }
}
