package com.omninest.worker.photos;

import com.omninest.worker.support.ConsumerAckSupport;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.file.event.FileUploadedEvent;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.photos.service.PhotoMotionVideoService;
import com.omninest.modules.photos.service.PhotoSourceFileService;
import com.omninest.worker.file.FilePostProcessingTaskTracker;
import com.omninest.worker.runtime.ConditionalOnWorkerRuntime;
import com.rabbitmq.client.Channel;
import java.io.IOException;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.Message;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

/**
 * 动态照片运动视频提取消费者：对导入时识别为动态照片的文件提取内嵌 MP4。
 * 同步维护 sys_tasks 生命周期：领取 → 执行 → 完成 / 失败重试。
 *
 * @author OmniNest
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnWorkerRuntime
public class PhotoMotionConsumer {

    private static final String TASK_TYPE = "PHOTO_MOTION";

    private final PhotoSourceFileService photoSourceFileService;
    private final PhotoMotionVideoService photoMotionVideoService;
    private final FileLifecycleGuard fileLifecycleGuard;
    private final FilePostProcessingTaskTracker taskTracker;

    /**
     * 执行动态视频提取任务并确认消息结果。
     *
     * @param event 照片源文件事件
     * @param message AMQP 消息
     * @param channel RabbitMQ 通道
     * @throws IOException ACK 失败时抛出
     */
    @RabbitListener(queues = QueueNames.PHOTO_MOTION_QUEUE)
    public void handle(FileUploadedEvent event, Message message, Channel channel) throws IOException {
        long deliveryTag = message.getMessageProperties().getDeliveryTag();
        if (event == null || event.fileNodeId() == null) {
            log.error("收到空或缺少 fileNodeId 的动态视频提取消息，转入死信队列");
            channel.basicNack(deliveryTag, false, false);
            return;
        }
        FilePostProcessingTaskTracker.TrackedTask tracked = null;
        try {
            // 领取也在 try 内：手动 ACK 模式没有容器兜底，领取异常逃逸会让消息永久 Unacked。
            tracked = taskTracker.begin(event.ownerUserId(), TASK_TYPE, event.fileNodeId(), "PROCESSING");
            if (tracked.shouldSkip()) {
                log.info("动态视频提取任务已被其他消费者领取，跳过重复处理: fileNodeId={}", event.fileNodeId());
                ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "PhotoMotionConsumer");
                return;
            }
            if (!fileLifecycleGuard.isOwnedProcessable(event.ownerUserId(), event.fileNodeId())) {
                log.info("源文件已删除或正在永久删除，跳过动态视频提取任务: fileNodeId={}", event.fileNodeId());
                taskTracker.complete(tracked.taskId(), Map.of("skipped", true, "reason", "SOURCE_DELETED"));
                ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "PhotoMotionConsumer");
                return;
            }
            // provider 无关取源：MinIO 托管与本地媒体挂载的照片统一走受控暂存。
            try (PhotoSourceFileService.StagedPhotoFile source =
                         photoSourceFileService.stageReadable(event.ownerUserId(), event.fileNodeId())) {
                UUID videoFileNodeId = photoMotionVideoService.extractAndStore(
                        event.ownerUserId(),
                        event.fileNodeId(),
                        source.path()
                );
                taskTracker.complete(tracked.taskId(), Map.of(
                        "videoFileNodeId", videoFileNodeId == null ? "" : videoFileNodeId.toString()
                ));
            }
            ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "PhotoMotionConsumer");
        } catch (IOException ackException) {
            throw ackException;
        } catch (Throwable e) {
            log.error("动态视频提取失败: fileNodeId={}", event.fileNodeId(), e);
            failAndAck(channel, deliveryTag, tracked, event, e);
        } finally {
            if (tracked != null) {
                taskTracker.releaseHeartbeat(tracked.taskId());
            }
        }
    }

    /**
     * 回写失败状态并确认消息；状态本身写不进去时转死信，避免留下永远未确认的消息。
     */
    private void failAndAck(
            Channel channel,
            long deliveryTag,
            FilePostProcessingTaskTracker.TrackedTask tracked,
            FileUploadedEvent event,
            Throwable error
    ) throws IOException {
        if (tracked == null) {
            log.error("动态视频提取任务领取失败，消息转入死信: fileNodeId={}, errorType={}",
                    event.fileNodeId(), error.getClass().getSimpleName());
            channel.basicNack(deliveryTag, false, false);
            return;
        }
        try {
            taskTracker.handleFailure(
                    TASK_TYPE, QueueNames.PHOTO_MOTION_ROUTING_KEY, tracked.taskId(), event, error);
            ConsumerAckSupport.ackAfterCommit(channel, deliveryTag, "PhotoMotionConsumer");
        } catch (RuntimeException stateException) {
            log.error("动态视频提取失败状态写入失败，转入死信队列: taskId={}, errorType={}",
                    tracked.taskId(), stateException.getClass().getSimpleName(), stateException);
            channel.basicNack(deliveryTag, false, false);
        }
    }
}
