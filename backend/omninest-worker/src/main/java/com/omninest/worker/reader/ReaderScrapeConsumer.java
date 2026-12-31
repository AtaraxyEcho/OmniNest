package com.omninest.worker.reader;

import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.reader.event.ReaderScrapeEvent;
import com.omninest.modules.reader.service.ReaderScrapeService;
import com.omninest.worker.runtime.ConditionalOnWorkerRuntime;
import com.omninest.worker.support.ConsumerAckSupport;
import com.rabbitmq.client.Channel;
import java.io.IOException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

/**
 * 阅读元数据本地回填与在线刮削异步消费者。
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnWorkerRuntime
public class ReaderScrapeConsumer {

    private final ReaderScrapeService scrapeService;
    private final ReaderScrapeRetryService retryService;

    @RabbitListener(queues = QueueNames.READER_SCRAPE_QUEUE)
    public void handle(ReaderScrapeEvent event, Message message, Channel channel) throws IOException {
        long deliveryTag = message.getMessageProperties().getDeliveryTag();
        if (event == null || event.taskId() == null) {
            log.error("收到空或缺少 taskId 的阅读元数据任务消息，转入死信队列");
            channel.basicNack(deliveryTag, false, false);
            return;
        }
        try {
            log.info("收到阅读元数据任务: taskId={}, ownerUserId={}, mode={}",
                    event.taskId(), event.ownerUserId(), event.mode());
            scrapeService.executeTask(event);
            ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "ReaderScrapeConsumer");
        } catch (IOException ackException) {
            throw ackException;
        } catch (Throwable exception) {
            log.error("阅读元数据任务处理失败: taskId={}", event.taskId(), exception);
            try {
                retryService.handleFailure(event, exception);
                ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "ReaderScrapeConsumer");
            } catch (RuntimeException retryException) {
                log.error("阅读元数据任务失败回写异常，转入死信队列: taskId={}", event.taskId(), retryException);
                channel.basicNack(deliveryTag, false, false);
            }
        }
    }
}
