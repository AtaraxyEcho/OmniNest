package com.omninest.worker.index;

import com.omninest.worker.runtime.ConditionalOnWorkerRuntime;
import com.omninest.worker.support.ConsumerAckSupport;
import com.omninest.worker.support.TransientRetry;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.file.event.FileRestoredEvent;
import com.rabbitmq.client.Channel;
import java.io.IOException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

/**
 * 文件恢复后的派生资产消费者：校验源对象是否仍在，并补齐缺失的图片缩略图。
 *
 * <p>文件正文索引已下线，本消费者只处理派生资产。文件名检索以数据库为实时真值，
 * 恢复后不需要任何索引重建。</p>
 *
 * <p>队列与路由键沿用 {@code omni.task.file-restore-index}：改名会在已部署的 broker 上留下
 * 需要手工清理的旧队列，而这条链路的职责已由类名与 Javadoc 说明，不值得换来运维残留。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnWorkerRuntime
public class FileRestoreDerivedAssetConsumer {
    private final FileRestoreDerivedAssetService derivedAssetService;

    /**
     * 处理文件恢复索引消息中的派生资产修复部分。
     *
     * @param event 文件恢复事件
     * @param message AMQP 消息
     * @param channel RabbitMQ 通道
     * @throws IOException ACK 或 NACK 失败时抛出
     */
    @RabbitListener(queues = QueueNames.FILE_RESTORE_INDEX_QUEUE)
    public void handle(FileRestoredEvent event, Message message, Channel channel) throws IOException {
        long deliveryTag = message.getMessageProperties().getDeliveryTag();
        if (event == null || event.fileNodeId() == null) {
            log.error("收到空或缺少 fileNodeId 的文件恢复派生资产消息，转入死信队列");
            channel.basicNack(deliveryTag, false, false);
            return;
        }
        try {
            // 恢复索引队列没有任务行可补跑：仅对瞬时故障做短退避重试，确定性缺失或生命周期冲突立即结束。
            TransientRetry.call("恢复文件派生资产修复", FileRestoreDerivedAssetConsumer::isRetryable, () -> {
                derivedAssetService.validateAndRepair(event);
                return null;
            });
            ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "FileRestoreDerivedAssetConsumer");
        } catch (BusinessException exception) {
            if (ErrorCode.FILE_NOT_FOUND.equals(exception.errorCode())
                    || ErrorCode.FILE_LIFECYCLE_CONFLICT.equals(exception.errorCode())) {
                log.info("恢复文件已再次删除或正在永久删除，跳过派生资产修复: fileNodeId={}", event.fileNodeId());
                ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "FileRestoreDerivedAssetConsumer");
                return;
            }
            log.error("恢复文件派生资产修复业务处理失败: fileNodeId={}", event.fileNodeId(), exception);
            channel.basicNack(deliveryTag, false, false);
        } catch (IOException ackException) {
            throw ackException;
        } catch (Throwable exception) {
            log.error("恢复文件派生资产修复失败: fileNodeId={}", event.fileNodeId(), exception);
            channel.basicNack(deliveryTag, false, false);
        }
    }

    private static boolean isRetryable(Exception exception) {
        if (exception instanceof BusinessException business) {
            ErrorCode code = business.errorCode();
            return !ErrorCode.FILE_NOT_FOUND.equals(code)
                    && !ErrorCode.FILE_LIFECYCLE_CONFLICT.equals(code)
                    && !ErrorCode.FILE_OBJECT_MISSING.equals(code);
        }
        return true;
    }
}
