package com.omninest.worker.support;

import static org.assertj.core.api.Assertions.assertThatCode;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;

import com.rabbitmq.client.Channel;
import java.io.IOException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * 已提交任务消息 ACK 容错辅助类测试。
 *
 * @author OmniNest
 */
class ConsumerAckSupportTest {

    @Test
    @DisplayName("正常通道确认时发送单条 basicAck")
    void acksSingleDeliveryTag() throws Exception {
        Channel channel = mock(Channel.class);

        ConsumerAckSupport.ackAfterCommit(channel, 42L, "测试任务");

        verify(channel).basicAck(42L, false);
    }

    @Test
    @DisplayName("业务已提交但通道 ACK 发生 IOException 时仅记告警不再上抛")
    void suppressesIoExceptionAfterCommitToPreventInPlaceRetry() throws Exception {
        Channel channel = mock(Channel.class);
        doThrow(new IOException("channel closed")).when(channel).basicAck(99L, false);

        assertThatCode(() -> ConsumerAckSupport.ackAfterCommit(channel, 99L, "测试任务"))
                .doesNotThrowAnyException();

        verify(channel).basicAck(99L, false);
    }
}
