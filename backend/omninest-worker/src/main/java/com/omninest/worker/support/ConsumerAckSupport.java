package com.omninest.worker.support;

import com.rabbitmq.client.Channel;
import java.io.IOException;
import lombok.extern.slf4j.Slf4j;

/**
 * 手动 ACK 安全确认工具，将通道确认异常与业务执行失败彻底隔离。
 *
 * <p>业务状态或失败裁决已经落盘后，若 {@code channel.basicAck} 因网络抖动抛出
 * {@link IOException}，绝不能回落到业务 {@code catch} 块触发 {@code handleFailure}，
 * 否则会对已经成功的任务制造幽灵重试或误入死信。</p>
 *
 * @author OmniNest
 */
@Slf4j
public final class ConsumerAckSupport {

    private ConsumerAckSupport() {
    }

    /**
     * 在业务或失败裁决完成后确认消息；业务状态已提交，通道 ACK 抖动仅记告警不再上抛，
     * 避免触发 Spring AMQP 自动重试导致已提交的消费者重复执行，未确认消息在通道重连时由 Broker 幂等重投。
     *
     * @param channel RabbitMQ 通道
     * @param deliveryTag 投递标签
     * @param context 日志上下文
     */
    public static void ackAfterCommit(Channel channel, long deliveryTag, String context) throws IOException {
        try {
            channel.basicAck(deliveryTag, false);
        } catch (IOException exception) {
            log.warn("消息确认失败（业务状态已落盘，忽略以防 Spring AMQP 原地重试已提交任务）: context={}, deliveryTag={}, errorType={}",
                    context, deliveryTag, exception.getClass().getSimpleName());
        }
    }
}
