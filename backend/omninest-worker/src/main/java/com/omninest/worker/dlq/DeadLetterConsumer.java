package com.omninest.worker.dlq;

import com.omninest.worker.support.ConsumerAckSupport;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.worker.runtime.ConditionalOnWorkerRuntime;
import com.omninest.worker.support.DomainTaskFailureConverger;
import com.rabbitmq.client.Channel;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.TransientDataAccessException;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;

/**
 * 死信队列消费者，解析消息中的任务标识并委托任务服务更新状态。
 *
 * @author OmniNest
 */
@Slf4j
@Component
@ConditionalOnWorkerRuntime
public class DeadLetterConsumer {

    /** 无任务记录、进入死信后没有补跑入口的索引同步队列。 */
    private static final Set<String> UNTRACKED_INDEX_ROUTING_KEYS = Set.of(
            "file.index.sync", "photo.index", "file.index.user-purge",
            "photo.index.user-purge", QueueNames.FILE_RESTORE_INDEX_ROUTING_KEY
    );

    private final TaskRecordService taskRecordService;
    private final DomainTaskFailureConverger domainFailureConverger;

    DeadLetterConsumer(TaskRecordService taskRecordService) {
        this(taskRecordService, null);
    }

    @Autowired
    public DeadLetterConsumer(TaskRecordService taskRecordService, DomainTaskFailureConverger domainFailureConverger) {
        this.taskRecordService = taskRecordService;
        this.domainFailureConverger = domainFailureConverger;
    }

    @RabbitListener(queues = QueueNames.DEAD_LETTER_QUEUE)
    public void handle(Message message, Channel channel) throws IOException {
        long deliveryTag = message.getMessageProperties().getDeliveryTag();
        try {
            String body = new String(message.getBody(), StandardCharsets.UTF_8);
            String exchange = message.getMessageProperties().getReceivedExchange();
            String routingKey = message.getMessageProperties().getReceivedRoutingKey();
            log.error("收到死信消息: exchange={}, routingKey={}, bodyLength={}", exchange, routingKey, body.length());
            Optional<UUID> taskId = extractTaskId(message, body);
            if (taskId.isPresent()) {
                String description = DeadLetterDescriptions.describe(message, body, routingKey);
                boolean updated = taskRecordService.markDeadLetter(
                        taskId.get(), description, DeadLetterDescriptions.stackSummary(body));
                if (updated) {
                    if (domainFailureConverger != null) {
                        taskRecordService.findTaskRecord(taskId.get()).ifPresent(record ->
                                domainFailureConverger.converge(record.getTaskType(), taskId.get(), description));
                    }
                    log.info("任务状态已更新为 DLQ: taskId={}", taskId.get());
                } else {
                    log.warn("死信消息关联的任务不存在或已处于终态: taskId={}", taskId.get());
                }
            } else {
                flagUntrackedIndexDeadLetter(message, routingKey);
            }
            ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "DeadLetterConsumer");
        } catch (IOException ackException) {
            throw ackException;
        } catch (TransientDataAccessException transientError) {
            boolean requeue = !Boolean.TRUE.equals(message.getMessageProperties().isRedelivered());
            log.warn("死信处理遇数据库瞬态异常: requeue={}, errorType={}",
                    requeue, transientError.getClass().getSimpleName(), transientError);
            channel.basicNack(deliveryTag, false, requeue);
        } catch (Throwable e) {
            log.error("死信处理失败", e);
            channel.basicNack(deliveryTag, false, false);
        }
    }

    private void flagUntrackedIndexDeadLetter(Message message, String receivedRoutingKey) {
        String originalRoutingKey = extractOriginalRoutingKey(message);
        if (originalRoutingKey == null || !UNTRACKED_INDEX_ROUTING_KEYS.contains(originalRoutingKey)) {
            log.debug("死信消息无任务标识且不属于索引同步队列: routingKey={}", receivedRoutingKey);
            return;
        }
        log.error("索引同步消息进入死信，需人工重建索引: originalRoutingKey={}, receivedRoutingKey={}",
                originalRoutingKey, receivedRoutingKey);
    }

    @SuppressWarnings("unchecked")
    private String extractOriginalRoutingKey(Message message) {
        Object header = message.getMessageProperties().getXDeathHeader();
        if (!(header instanceof List<?> deaths) || deaths.isEmpty() || !(deaths.get(0) instanceof Map<?, ?> death)) {
            return null;
        }
        Object routingKeys = death.get("routing-keys");
        if (routingKeys instanceof List<?> keys && !keys.isEmpty()) {
            return keys.get(0) == null ? null : keys.get(0).toString();
        }
        return null;
    }

    private Optional<UUID> extractTaskId(Message message, String body) {
        Object taskIdHeader = message.getMessageProperties().getHeaders().get("taskId");
        if (taskIdHeader != null) {
            try {
                return Optional.of(UUID.fromString(taskIdHeader.toString()));
            } catch (IllegalArgumentException exception) {
                log.debug("死信消息头 taskId 无效，继续解析消息体");
            }
        }
        try {
            JsonNode json = JsonSupport.readTree(body);
            if (json != null && json.has("taskId")) {
                return Optional.of(UUID.fromString(json.path("taskId").asString()));
            }
            if (json != null && json.has("jobId")) {
                return Optional.of(UUID.fromString(json.path("jobId").asString()));
            }
        } catch (RuntimeException exception) {
            log.debug("死信消息体不包含有效任务标识");
        }
        return Optional.empty();
    }
}
