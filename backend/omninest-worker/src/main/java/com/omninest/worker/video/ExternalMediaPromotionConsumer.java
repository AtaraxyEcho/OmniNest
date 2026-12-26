package com.omninest.worker.video;

import com.omninest.worker.support.ConsumerAckSupport;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.task.service.TaskFailureRetryService;
import com.omninest.modules.video.event.ExternalMediaPromotionRequestedEvent;
import com.omninest.modules.video.service.ExternalMediaPromotionService;
import com.omninest.worker.runtime.ConditionalOnWorkerRuntime;
import com.rabbitmq.client.Channel;
import java.io.IOException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

/**
 * 外部引用影视条目复制到 OmniNest 受管存储的 Worker 消费者。
 *
 * @author OmniNest
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnWorkerRuntime
public class ExternalMediaPromotionConsumer {

    private final ExternalMediaPromotionService promotionService;
    private final TaskFailureRetryService taskFailureRetryService;

    @RabbitListener(
            queues = QueueNames.EXTERNAL_MEDIA_PROMOTE_QUEUE,
            containerFactory = "localMediaTaskListenerContainerFactory"
    )
    public void handle(
            ExternalMediaPromotionRequestedEvent event,
            Message message,
            Channel channel
    ) throws IOException {
        long deliveryTag = message.getMessageProperties().getDeliveryTag();
        if (event == null || event.taskId() == null) {
            log.warn("收到空或缺少 taskId 的外部影视复制消息，直接拒绝进入死信");
            channel.basicNack(deliveryTag, false, false);
            return;
        }
        try {
            log.info("收到外部影视复制任务: taskId={}, videoItemId={}, mode={}",
                    event.taskId(), event.videoItemId(), event.mode());
            promotionService.executePromotion(event);
        } catch (Throwable exception) {
            try {
                taskFailureRetryService.handleFailure(
                        event.taskId(),
                        QueueNames.EXTERNAL_MEDIA_PROMOTE_ROUTING_KEY,
                        event,
                        exception
                );
                ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "ExternalMediaPromotionConsumer");
            } catch (RuntimeException retryException) {
                log.error("外部影视复制任务失败裁决持久化异常: taskId={}", event.taskId(), retryException);
                channel.basicNack(deliveryTag, false, false);
            }
            return;
        }
        ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "ExternalMediaPromotionConsumer");
    }
}
