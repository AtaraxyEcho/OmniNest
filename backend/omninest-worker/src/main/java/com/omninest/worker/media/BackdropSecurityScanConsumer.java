package com.omninest.worker.media;

import com.omninest.worker.support.ConsumerAckSupport;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.backdrop.event.BackdropSecurityScanRequestedEvent;
import com.omninest.modules.backdrop.service.BackdropScanExecutionService;
import com.omninest.modules.backdrop.service.BackdropScanRetryService;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.worker.runtime.ConditionalOnWorkerRuntime;
import com.rabbitmq.client.Channel;
import java.io.IOException;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

/**
 * 背景素材安全扫描队列消费者：认领任务后执行扫描发布，失败交由重试服务协调。
 *
 * @author OmniNest
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnWorkerRuntime
public class BackdropSecurityScanConsumer {
    private final TaskRecordService taskRecordService;
    private final BackdropScanExecutionService executionService;
    private final BackdropScanRetryService retryService;

    /**
     * 执行背景素材安全扫描与发布并在数据库状态落盘后确认消息。
     *
     * @param event 任务消息
     * @param message AMQP 消息
     * @param channel RabbitMQ 通道
     * @throws IOException ACK 或 NACK 失败时抛出
     */
    @RabbitListener(queues = QueueNames.BACKDROP_SECURITY_SCAN_QUEUE)
    public void handle(BackdropSecurityScanRequestedEvent event, Message message, Channel channel) throws IOException {
        long deliveryTag = message.getMessageProperties().getDeliveryTag();
        if (event == null || event.taskId() == null) {
            log.error("收到空或缺少 taskId 的背景素材安全扫描消息，转入死信队列");
            channel.basicNack(deliveryTag, false, false);
            return;
        }
        try {
            if (!taskRecordService.claimForExecution(event.taskId(), "SCANNING")) {
                log.info("背景素材安全扫描任务已被其他执行者领取或到达终态，跳过: taskId={}", event.taskId());
                ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "BackdropSecurityScanConsumer");
                return;
            }
            // claimForExecution 已置 RUNNING、写入阶段并补发过一次同步事件，
            // 再调 markRunning 只会产生第二条事务与重复事件。
            executionService.process(event);
            taskRecordService.markCompleted(
                    event.taskId(),
                    Map.of("assetId", event.assetId().toString())
            );
            ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "BackdropSecurityScanConsumer");
        } catch (IOException ackException) {
            throw ackException;
        } catch (Throwable executionException) {
            log.error("背景素材安全扫描执行失败: taskId={}, errorType={}",
                    event.taskId(), executionException.getClass().getSimpleName(), executionException);
            try {
                retryService.handleFailure(event, executionException);
                ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "BackdropSecurityScanConsumer");
            } catch (RuntimeException stateException) {
                log.error("背景素材安全扫描失败状态写入失败，转入死信队列: taskId={}, errorType={}",
                        event.taskId(), stateException.getClass().getSimpleName(), stateException);
                channel.basicNack(deliveryTag, false, false);
            }
        }
    }
}
