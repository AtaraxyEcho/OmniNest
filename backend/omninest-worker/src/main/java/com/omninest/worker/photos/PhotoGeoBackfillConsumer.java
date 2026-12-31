package com.omninest.worker.photos;

import com.omninest.worker.support.ConsumerAckSupport;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.photos.event.PhotoGeoBackfillEvent;
import com.omninest.modules.photos.service.PhotoGeoBackfillService;
import com.omninest.worker.runtime.ConditionalOnWorkerRuntime;
import com.rabbitmq.client.Channel;
import java.io.IOException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

/**
 * 照片位置回填任务消费者。
 * 执行成功或失败裁决完成后确认消息；延迟重投由任务 Outbox 负责。
 *
 * @author OmniNest
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnWorkerRuntime
public class PhotoGeoBackfillConsumer {

    private final PhotoGeoBackfillService backfillService;
    private final PhotoGeoBackfillRetryService retryService;

    /**
     * 执行照片位置回填任务并确认消息结果。
     *
     * @param event 回填任务事件
     * @param message AMQP 消息
     * @param channel RabbitMQ 通道
     * @throws IOException ACK 或 NACK 失败时抛出
     */
    @RabbitListener(queues = QueueNames.PHOTO_GEO_BACKFILL_QUEUE)
    public void handle(PhotoGeoBackfillEvent event, Message message, Channel channel) throws IOException {
        long deliveryTag = message.getMessageProperties().getDeliveryTag();
        if (event == null || event.taskId() == null) {
            log.error("收到空或缺少 taskId 的照片位置回填消息，转入死信队列");
            channel.basicNack(deliveryTag, false, false);
            return;
        }
        try {
            log.info("收到照片位置回填任务: taskId={}, batchSize={}, datasetVersion={}",
                    event.taskId(), event.batchSize(), event.datasetVersion());
            backfillService.executeBackfillTask(event.taskId());
            ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "PhotoGeoBackfillConsumer");
        } catch (IOException ackException) {
            throw ackException;
        } catch (Throwable e) {
            log.error("照片位置回填任务失败: taskId={}", event.taskId(), e);
            try {
                retryService.handleBackfillFailure(event, e);
                ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "PhotoGeoBackfillConsumer");
            } catch (RuntimeException retryException) {
                log.error("照片位置回填任务失败状态写入失败，转入死信队列: taskId={}",
                        event.taskId(), retryException);
                channel.basicNack(deliveryTag, false, false);
            }
        }
    }
}
