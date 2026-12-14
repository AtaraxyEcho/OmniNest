package com.omninest.worker.video;

import com.omninest.common.messaging.QueueNames;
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
        try {
            log.info("收到外部影视复制任务: taskId={}, videoItemId={}, mode={}",
                    event.taskId(), event.videoItemId(), event.mode());
            promotionService.executePromotion(event);
            channel.basicAck(deliveryTag, false);
        } catch (Throwable exception) {
            log.warn("外部影视复制任务执行失败: taskId={}, videoItemId={}, message={}",
                    event.taskId(), event.videoItemId(), exception.getMessage());
            channel.basicNack(deliveryTag, false, false);
        }
    }
}
