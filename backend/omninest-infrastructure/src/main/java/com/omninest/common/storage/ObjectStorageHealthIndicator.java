package com.omninest.common.storage;

import lombok.RequiredArgsConstructor;
import org.springframework.boot.health.contributor.Health;
import org.springframework.boot.health.contributor.HealthIndicator;
import org.springframework.stereotype.Component;

/**
 * 对象存储连通性探针。
 *
 * <p>管理台此前把「对象存储」固定写成 UP；存储故障时页面仍是绿灯。
 * 用一次对象头查询判断可达性：对象不存在返回 false 也说明服务与凭据可用，
 * 连接失败或桶缺失才判定为 DOWN。</p>
 *
 * @author OmniNest
 */
@Component
@RequiredArgsConstructor
public class ObjectStorageHealthIndicator implements HealthIndicator {

    private final ObjectStorageClient objectStorageClient;
    private final ObjectStorageBuckets objectStorageBuckets;

    @Override
    public Health health() {
        try {
            String bucket = objectStorageBuckets.userFiles();
            // HeadObject 对桶缺失和对象缺失都返回 404，必须先确认存储桶本身存在再探活。
            if (!objectStorageClient.bucketExists(bucket)) {
                return Health.down()
                        .withDetail("bucket", bucket)
                        .withDetail("reason", "bucket_missing")
                        .build();
            }
            ObjectStorageKey probe = new ObjectStorageKey(bucket, "_health/probe");
            objectStorageClient.objectExists(probe);
            return Health.up()
                    .withDetail("bucket", bucket)
                    .build();
        } catch (RuntimeException exception) {
            return Health.down(exception).build();
        }
    }
}
