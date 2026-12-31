package com.omninest.worker.photos;

import com.omninest.worker.support.ConsumerAckSupport;
import com.omninest.worker.runtime.ConditionalOnWorkerRuntime;

import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.photos.event.PhotoScanEvent;
import com.omninest.modules.photos.service.PhotoAdminService;
import com.omninest.modules.task.service.TaskFailureRetryService;
import com.rabbitmq.client.Channel;
import java.io.IOException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

/**
 * 照片扫描异步消费者，从队列接收扫描任务并执行导入。
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnWorkerRuntime
public class PhotoScanConsumer {

    private final PhotoAdminService photoAdminService;
    private final TaskFailureRetryService taskFailureRetryService;

    @RabbitListener(queues = QueueNames.PHOTO_SCAN_QUEUE)
    public void handle(PhotoScanEvent event, Message message, Channel channel) throws IOException {
        long deliveryTag = message.getMessageProperties().getDeliveryTag();
        if (event == null || event.jobId() == null) {
            log.error("收到空或缺少 jobId 的照片扫描消息，转入死信队列");
            channel.basicNack(deliveryTag, false, false);
            return;
        }
        try {
            log.info("收到照片扫描任务: jobId={}, ownerUserId={}", event.jobId(), event.ownerUserId());
            photoAdminService.executeScanJob(event.jobId(), event.ownerUserId());
            ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "PhotoScanConsumer");
        } catch (IOException ackException) {
            throw ackException;
        } catch (Throwable e) {
            log.error("照片扫描处理失败: jobId={}", event.jobId(), e);
            handleFailure(event, deliveryTag, channel, e);
        }
    }

    private void handleFailure(
            PhotoScanEvent event,
            long deliveryTag,
            Channel channel,
            Throwable exception
    ) throws IOException {
        try {
            taskFailureRetryService.handleFailure(
                    event.jobId(), QueueNames.PHOTO_SCAN_ROUTING_KEY, event, exception);
            ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "PhotoScanConsumer");
        } catch (RuntimeException stateException) {
            log.error("照片扫描失败状态写入失败，转入死信队列: jobId={}, errorType={}",
                    event.jobId(), stateException.getClass().getSimpleName(), stateException);
            channel.basicNack(deliveryTag, false, false);
        }
    }
}
