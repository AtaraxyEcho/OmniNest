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
     * 在业务或失败裁决完成后确认消息；ACK 异常仅记录并向上抛出，不进入业务失败回调。
     *
     * @param channel RabbitMQ 通道
     * @param deliveryTag 投递标签
     * @param context 日志上下文
     * @throws IOException 通道确认失败时抛出
     */
    public static void ackAfterCommit(Channel channel, long deliveryTag, String context) throws IOException {
        try {
            channel.basicAck(deliveryTag, false);
        } catch (IOException exception) {
            log.warn("消息确认失败（业务状态已落盘，不触发失败重试）: context={}, deliveryTag={}, errorType={}",
                    context, deliveryTag, exception.getClass().getSimpleName());
            throw exception;
        }
    }
}
