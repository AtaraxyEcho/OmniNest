package com.omninest.worker.photos;

import com.omninest.worker.support.ConsumerAckSupport;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.photos.event.PhotoMotionRescanEvent;
import com.omninest.modules.photos.service.PhotoMotionRescanService;
import com.omninest.worker.runtime.ConditionalOnWorkerRuntime;
import com.rabbitmq.client.Channel;
import java.io.IOException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

/**
 * 动态照片存量回扫任务消费者。
 * 执行成功或失败裁决完成后确认消息；延迟重投由任务 Outbox 负责。
 *
 * @author OmniNest
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnWorkerRuntime
public class PhotoMotionRescanConsumer {

    private final PhotoMotionRescanService photoMotionRescanService;

    /**
     * 执行动态照片回扫任务并确认消息结果。
     *
     * @param event 回扫任务事件
     * @param message AMQP 消息
     * @param channel RabbitMQ 通道
     * @throws IOException ACK 失败时抛出
     */
    @RabbitListener(queues = QueueNames.PHOTO_MOTION_RESCAN_QUEUE)
    public void handle(PhotoMotionRescanEvent event, Message message, Channel channel) throws IOException {
        long deliveryTag = message.getMessageProperties().getDeliveryTag();
        if (event == null || event.taskId() == null) {
            log.error("收到空或缺少 taskId 的动态照片回扫消息，转入死信队列");
            channel.basicNack(deliveryTag, false, false);
            return;
        }
        try {
            log.info("收到动态照片回扫任务: taskId={}, ownerUserId={}", event.taskId(), event.ownerUserId());
            photoMotionRescanService.executeRescanTask(event.taskId());
            ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "PhotoMotionRescanConsumer");
        } catch (IOException ackException) {
            throw ackException;
        } catch (Throwable e) {
            log.error("动态照片回扫任务执行异常: taskId={}", event.taskId(), e);
            try {
                // 服务内的 RuntimeException 已走重试/死信分支；这里兜住 Error 等未被捕获的情况，
                // 避免把消息 ACK 掉却让任务永远停在 RUNNING。
                photoMotionRescanService.failFromConsumer(event.taskId(), e);
                ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "PhotoMotionRescanConsumer");
            } catch (RuntimeException markFailure) {
                // 死信状态本身写不进去时不能再确认消息：转入死信队列等待心跳超时恢复兜底。
                log.error("动态照片回扫任务失败状态回写失败，转入死信队列: taskId={}", event.taskId(), markFailure);
                channel.basicNack(deliveryTag, false, false);
            }
        }
    }
}
