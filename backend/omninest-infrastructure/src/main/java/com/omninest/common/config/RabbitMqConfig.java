package com.omninest.common.config;

import com.omninest.common.json.JsonSupport;
import com.omninest.common.messaging.QueueNames;
import java.lang.reflect.Type;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.AcknowledgeMode;
import org.springframework.amqp.core.Binding;
import org.springframework.amqp.core.BindingBuilder;
import org.springframework.amqp.core.DirectExchange;
import org.springframework.amqp.core.FanoutExchange;
import org.springframework.amqp.core.Message;
import org.springframework.amqp.core.MessageProperties;
import org.springframework.amqp.core.Queue;
import org.springframework.amqp.core.QueueBuilder;
import org.springframework.amqp.core.TopicExchange;
import org.springframework.amqp.rabbit.config.SimpleRabbitListenerContainerFactory;
import org.springframework.amqp.rabbit.connection.ConnectionFactory;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.amqp.support.converter.MessageConversionException;
import org.springframework.amqp.support.converter.MessageConverter;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.amqp.autoconfigure.SimpleRabbitListenerContainerFactoryConfigurer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * RabbitMQ 交换机、队列、死信队列与消息序列化配置。
 *
 * @author OmniNest
 */
@Slf4j
@Configuration
@RequiredArgsConstructor
public class RabbitMqConfig {

    private final RabbitMessagingProperties properties;

    @Bean
    FanoutExchange configRefreshExchange() {
        return new FanoutExchange(QueueNames.CONFIG_REFRESH_EXCHANGE, true, false);
    }

    @Bean
    TopicExchange syncEventExchange() {
        return new TopicExchange(QueueNames.SYNC_EVENT_EXCHANGE, true, false);
    }

    @Bean
    TopicExchange notificationEventExchange() {
        return new TopicExchange(QueueNames.NOTIFICATION_EVENT_EXCHANGE, true, false);
    }

    @Bean
    DirectExchange taskExchange() {
        return new DirectExchange(QueueNames.TASK_EXCHANGE, true, false);
    }

    @Bean
    DirectExchange deadLetterExchange() {
        return new DirectExchange(QueueNames.DEAD_LETTER_EXCHANGE, true, false);
    }

    @Bean
    Queue configRefreshQueue() {
        return QueueBuilder.nonDurable()
                .exclusive()
                .autoDelete()
                .build();
    }

    @Bean
    Binding configRefreshBinding(Queue configRefreshQueue, FanoutExchange configRefreshExchange) {
        return BindingBuilder.bind(configRefreshQueue).to(configRefreshExchange);
    }

    @Bean
    Queue fileRestoreIndexQueue() {
        return durableQueue(QueueNames.FILE_RESTORE_INDEX_QUEUE);
    }

    @Bean
    Queue mediaAutoImportQueue() {
        return durableQueue(QueueNames.MEDIA_AUTO_IMPORT_QUEUE);
    }

    @Bean
    Queue mediaQueue() {
        return durableQueue(QueueNames.MEDIA_QUEUE);
    }

    @Bean
    Queue mediaScanQueue() {
        return durableQueue(QueueNames.MEDIA_SCAN_QUEUE);
    }

    @Bean
    Queue videoTranscodeQueue() {
        return durableQueue(QueueNames.VIDEO_TRANSCODE_QUEUE);
    }

    @Bean
    Queue localVideoLibraryScanQueue() {
        return durableQueue(QueueNames.LOCAL_VIDEO_LIBRARY_SCAN_QUEUE);
    }

    @Bean
    Queue localVideoLibraryApplyQueue() {
        return durableQueue(QueueNames.LOCAL_VIDEO_LIBRARY_APPLY_QUEUE);
    }

    @Bean
    Queue externalMediaPromoteQueue() {
        return durableQueue(QueueNames.EXTERNAL_MEDIA_PROMOTE_QUEUE);
    }

    @Bean
    Queue externalImportQueue() {
        return durableQueue(QueueNames.EXTERNAL_IMPORT_QUEUE);
    }

    @Bean
    Queue musicScanQueue() {
        return durableQueue(QueueNames.MUSIC_SCAN_QUEUE);
    }

    @Bean
    Queue musicScrapeQueue() {
        return durableQueue(QueueNames.MUSIC_SCRAPE_QUEUE);
    }

    @Bean
    Queue thumbnailQueue() {
        return durableQueue(QueueNames.THUMBNAIL_QUEUE);
    }

    @Bean
    Queue photoScanQueue() {
        return durableQueue(QueueNames.PHOTO_SCAN_QUEUE);
    }

    @Bean
    Queue photoThumbnailsQueue() {
        return durableQueue(QueueNames.PHOTO_THUMBNAILS_QUEUE);
    }

    @Bean
    Queue photoBatchQueue() {
        return durableQueue(QueueNames.PHOTO_BATCH_QUEUE);
    }

    @Bean
    Queue photoAiQueue() {
        return durableQueue(QueueNames.PHOTO_AI_QUEUE);
    }

    @Bean
    Queue photoGeoImportQueue() {
        return durableQueue(QueueNames.PHOTO_GEO_IMPORT_QUEUE);
    }

    @Bean
    Queue photoGeoBackfillQueue() {
        return durableQueue(QueueNames.PHOTO_GEO_BACKFILL_QUEUE);
    }

    @Bean
    Queue photoMotionQueue() {
        return durableQueue(QueueNames.PHOTO_MOTION_QUEUE);
    }

    @Bean
    Queue photoMotionRescanQueue() {
        return durableQueue(QueueNames.PHOTO_MOTION_RESCAN_QUEUE);
    }

    @Bean
    Queue comicParseQueue() {
        return durableQueue(QueueNames.COMIC_PARSE_QUEUE);
    }

    @Bean
    Queue readerParseQueue() {
        return durableQueue(QueueNames.READER_PARSE_QUEUE);
    }

    @Bean
    Queue readerScrapeQueue() {
        return durableQueue(QueueNames.READER_SCRAPE_QUEUE);
    }

    @Bean
    Queue filePurgeQueue() {
        return durableQueue(QueueNames.FILE_PURGE_QUEUE);
    }

    @Bean
    Queue fileSecurityScanQueue() {
        return durableQueue(QueueNames.FILE_SECURITY_SCAN_QUEUE);
    }

    @Bean
    Queue backdropSecurityScanQueue() {
        return durableQueue(QueueNames.BACKDROP_SECURITY_SCAN_QUEUE);
    }

    @Bean
    Queue notificationEmailQueue() {
        return durableQueue(QueueNames.NOTIFICATION_EMAIL_QUEUE);
    }

    @Bean
    Queue deadLetterQueue() {
        return new Queue(QueueNames.DEAD_LETTER_QUEUE, true);
    }

    @Bean
    Binding fileRestoreIndexBinding(Queue fileRestoreIndexQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(fileRestoreIndexQueue)
                .to(taskExchange)
                .with(QueueNames.FILE_RESTORE_INDEX_ROUTING_KEY);
    }

    @Bean
    Binding mediaAutoImportBinding(Queue mediaAutoImportQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(mediaAutoImportQueue)
                .to(taskExchange)
                .with(QueueNames.MEDIA_AUTO_IMPORT_ROUTING_KEY);
    }

    @Bean
    Binding mediaBinding(Queue mediaQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(mediaQueue).to(taskExchange).with(QueueNames.MEDIA_SCRAPE_ROUTING_KEY);
    }

    @Bean
    Binding mediaScanBinding(Queue mediaScanQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(mediaScanQueue).to(taskExchange).with(QueueNames.MEDIA_SCAN_ROUTING_KEY);
    }

    @Bean
    Binding videoTranscodeBinding(Queue videoTranscodeQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(videoTranscodeQueue).to(taskExchange).with(QueueNames.VIDEO_TRANSCODE_ROUTING_KEY);
    }

    @Bean
    Binding localVideoLibraryScanBinding(Queue localVideoLibraryScanQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(localVideoLibraryScanQueue)
                .to(taskExchange)
                .with(QueueNames.LOCAL_VIDEO_LIBRARY_SCAN_ROUTING_KEY);
    }

    @Bean
    Binding localVideoLibraryApplyBinding(Queue localVideoLibraryApplyQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(localVideoLibraryApplyQueue)
                .to(taskExchange)
                .with(QueueNames.LOCAL_VIDEO_LIBRARY_APPLY_ROUTING_KEY);
    }

    @Bean
    Binding externalMediaPromoteBinding(Queue externalMediaPromoteQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(externalMediaPromoteQueue)
                .to(taskExchange)
                .with(QueueNames.EXTERNAL_MEDIA_PROMOTE_ROUTING_KEY);
    }

    @Bean
    Binding externalImportBinding(Queue externalImportQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(externalImportQueue).to(taskExchange).with(QueueNames.EXTERNAL_IMPORT_ROUTING_KEY);
    }

    @Bean
    Binding musicScanBinding(Queue musicScanQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(musicScanQueue).to(taskExchange).with(QueueNames.MUSIC_SCAN_ROUTING_KEY);
    }

    @Bean
    Binding musicScrapeBinding(Queue musicScrapeQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(musicScrapeQueue).to(taskExchange).with(QueueNames.MUSIC_SCRAPE_ROUTING_KEY);
    }

    @Bean
    Binding thumbnailBinding(Queue thumbnailQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(thumbnailQueue).to(taskExchange).with(QueueNames.THUMBNAIL_ROUTING_KEY);
    }

    @Bean
    Binding photoScanBinding(Queue photoScanQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(photoScanQueue).to(taskExchange).with(QueueNames.PHOTO_SCAN_ROUTING_KEY);
    }

    @Bean
    Binding photoThumbnailsBinding(Queue photoThumbnailsQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(photoThumbnailsQueue).to(taskExchange).with(QueueNames.PHOTO_THUMBNAILS_ROUTING_KEY);
    }

    @Bean
    Binding photoBatchBinding(Queue photoBatchQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(photoBatchQueue).to(taskExchange).with(QueueNames.PHOTO_BATCH_ROUTING_KEY);
    }

    @Bean
    Binding photoAiBinding(Queue photoAiQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(photoAiQueue).to(taskExchange).with(QueueNames.PHOTO_AI_ROUTING_KEY);
    }

    @Bean
    Binding photoGeoImportBinding(Queue photoGeoImportQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(photoGeoImportQueue).to(taskExchange).with(QueueNames.PHOTO_GEO_IMPORT_ROUTING_KEY);
    }

    @Bean
    Binding photoGeoBackfillBinding(Queue photoGeoBackfillQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(photoGeoBackfillQueue).to(taskExchange).with(QueueNames.PHOTO_GEO_BACKFILL_ROUTING_KEY);
    }

    @Bean
    Binding photoMotionBinding(Queue photoMotionQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(photoMotionQueue).to(taskExchange).with(QueueNames.PHOTO_MOTION_ROUTING_KEY);
    }

    @Bean
    Binding photoMotionRescanBinding(Queue photoMotionRescanQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(photoMotionRescanQueue).to(taskExchange).with(QueueNames.PHOTO_MOTION_RESCAN_ROUTING_KEY);
    }

    @Bean
    Binding comicParseBinding(Queue comicParseQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(comicParseQueue).to(taskExchange).with(QueueNames.COMIC_PARSE_ROUTING_KEY);
    }

    @Bean
    Binding readerParseBinding(Queue readerParseQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(readerParseQueue).to(taskExchange).with(QueueNames.READER_PARSE_ROUTING_KEY);
    }

    @Bean
    Binding readerScrapeBinding(Queue readerScrapeQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(readerScrapeQueue).to(taskExchange).with(QueueNames.READER_SCRAPE_ROUTING_KEY);
    }

    @Bean
    Binding filePurgeBinding(Queue filePurgeQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(filePurgeQueue).to(taskExchange).with(QueueNames.FILE_PURGE_ROUTING_KEY);
    }

    @Bean
    Binding fileSecurityScanBinding(Queue fileSecurityScanQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(fileSecurityScanQueue)
                .to(taskExchange)
                .with(QueueNames.FILE_SECURITY_SCAN_ROUTING_KEY);
    }

    @Bean
    Binding backdropSecurityScanBinding(Queue backdropSecurityScanQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(backdropSecurityScanQueue)
                .to(taskExchange)
                .with(QueueNames.BACKDROP_SECURITY_SCAN_ROUTING_KEY);
    }

    @Bean
    Binding notificationEmailBinding(Queue notificationEmailQueue, DirectExchange taskExchange) {
        return BindingBuilder.bind(notificationEmailQueue)
                .to(taskExchange)
                .with(QueueNames.NOTIFICATION_EMAIL_ROUTING_KEY);
    }

    @Bean
    Binding deadLetterBinding(Queue deadLetterQueue, DirectExchange deadLetterExchange) {
        return BindingBuilder.bind(deadLetterQueue).to(deadLetterExchange).with(QueueNames.DEAD_LETTER_ROUTING_KEY);
    }

    @Bean
    public SimpleRabbitListenerContainerFactory rabbitListenerContainerFactory(
            ObjectProvider<SimpleRabbitListenerContainerFactoryConfigurer> configurerProvider,
            ConnectionFactory connectionFactory,
            MessageConverter rabbitMessageConverter
    ) {
        return createListenerContainerFactory(
                configurerProvider.getIfAvailable(),
                connectionFactory,
                rabbitMessageConverter,
                consumerPrefetch(),
                AcknowledgeMode.MANUAL
        );
    }

    @Bean
    public SimpleRabbitListenerContainerFactory transcodeListenerContainerFactory(
            ObjectProvider<SimpleRabbitListenerContainerFactoryConfigurer> configurerProvider,
            ConnectionFactory connectionFactory,
            MessageConverter rabbitMessageConverter
    ) {
        return createListenerContainerFactory(
                configurerProvider.getIfAvailable(),
                connectionFactory,
                rabbitMessageConverter,
                1,
                AcknowledgeMode.MANUAL
        );
    }

    @Bean
    public SimpleRabbitListenerContainerFactory localMediaTaskListenerContainerFactory(
            ObjectProvider<SimpleRabbitListenerContainerFactoryConfigurer> configurerProvider,
            ConnectionFactory connectionFactory,
            MessageConverter rabbitMessageConverter
    ) {
        return createListenerContainerFactory(
                configurerProvider.getIfAvailable(),
                connectionFactory,
                rabbitMessageConverter,
                1,
                AcknowledgeMode.MANUAL
        );
    }

    /**
     * 创建广播事件使用的自动确认监听容器。
     *
     * @param configurerProvider Spring Boot 监听容器自动配置器提供者
     * @param connectionFactory RabbitMQ 连接工厂
     * @param rabbitMessageConverter 消息转换器
     * @return 自动确认监听容器工厂
     */
    @Bean
    public SimpleRabbitListenerContainerFactory broadcastListenerContainerFactory(
            ObjectProvider<SimpleRabbitListenerContainerFactoryConfigurer> configurerProvider,
            ConnectionFactory connectionFactory,
            MessageConverter rabbitMessageConverter
    ) {
        return createListenerContainerFactory(
                configurerProvider.getIfAvailable(),
                connectionFactory,
                rabbitMessageConverter,
                consumerPrefetch(),
                AcknowledgeMode.AUTO
        );
    }

    private SimpleRabbitListenerContainerFactory createListenerContainerFactory(
            SimpleRabbitListenerContainerFactoryConfigurer configurer,
            ConnectionFactory connectionFactory,
            MessageConverter rabbitMessageConverter,
            int prefetchCount,
            AcknowledgeMode acknowledgeMode
    ) {
        SimpleRabbitListenerContainerFactory factory = new SimpleRabbitListenerContainerFactory();
        if (configurer != null) {
            // 先套用 Spring Boot 自动配置器，确保虚拟线程执行器及 spring.rabbitmq.listener.simple.* 生效。
            configurer.configure(factory, connectionFactory);
        } else {
            factory.setConnectionFactory(connectionFactory);
        }
        factory.setPrefetchCount(prefetchCount);
        factory.setAcknowledgeMode(acknowledgeMode);
        factory.setMessageConverter(rabbitMessageConverter);
        // 监听异常与转换失败的消息直接进死信队列，避免毒消息无限 requeue 热循环。
        factory.setDefaultRequeueRejected(false);
        return factory;
    }

    @Bean
    public MessageConverter rabbitMessageConverter() {
        return new MessageConverter() {
            @Override
            public Message toMessage(Object object, MessageProperties messageProperties)
                    throws MessageConversionException {
                byte[] body = JsonSupport.toBytes(object);
                validateMessageSize(body);
                messageProperties.setContentType(MessageProperties.CONTENT_TYPE_JSON);
                messageProperties.setContentEncoding(StandardCharsets.UTF_8.name());
                messageProperties.setContentLength(body.length);
                applyMessageTtl(messageProperties);
                return new Message(body, messageProperties);
            }

            @Override
            public Object fromMessage(Message message) throws MessageConversionException {
                byte[] body = message.getBody();
                if (body == null || body.length == 0) {
                    throw new MessageConversionException("RabbitMQ 消息体为空");
                }
                validateMessageSize(body);
                Type targetType = message.getMessageProperties().getInferredArgumentType();
                try {
                    if (targetType == null || Object.class.equals(targetType)) {
                        return JsonSupport.fromJson(body, Object.class);
                    }
                    return JsonSupport.fromJson(body, targetType);
                } catch (RuntimeException exception) {
                    // 包装为 Spring AMQP MessageConversionException，确保坏消息被识别为致命转换错误而非无限卡死。
                    throw new MessageConversionException("RabbitMQ 消息 JSON 反序列化失败", exception);
                }
            }
        };
    }

    @Bean
    public RabbitTemplate rabbitTemplate(
            ConnectionFactory connectionFactory,
            MessageConverter rabbitMessageConverter
    ) {
        RabbitTemplate rabbitTemplate = new RabbitTemplate(connectionFactory);
        rabbitTemplate.setMessageConverter(rabbitMessageConverter);
        rabbitTemplate.setMandatory(true);
        rabbitTemplate.setConfirmCallback((correlationData, acknowledged, cause) -> {
            if (!acknowledged) {
                log.error("RabbitMQ 发布被拒绝: correlationId={}, cause={}",
                        correlationData == null ? null : correlationData.getId(), cause);
            }
        });
        rabbitTemplate.setReturnsCallback(returned -> log.warn(
                "RabbitMQ 消息未路由: exchange={}, routingKey={}, replyCode={}, replyText={}",
                returned.getExchange(),
                returned.getRoutingKey(),
                returned.getReplyCode(),
                returned.getReplyText()
        ));
        return rabbitTemplate;
    }

    private Queue durableQueue(String queueName) {
        return QueueBuilder.durable(queueName)
                .withArgument("x-dead-letter-exchange", QueueNames.DEAD_LETTER_EXCHANGE)
                .withArgument("x-dead-letter-routing-key", QueueNames.DEAD_LETTER_ROUTING_KEY)
                .build();
    }

    private int consumerPrefetch() {
        return Math.max(1, Math.min(properties.getConsumerPrefetch(), 1000));
    }

    private void validateMessageSize(byte[] body) {
        int maximumBytes = Math.max(1, properties.getMaximumMessageBytes());
        if (body.length > maximumBytes) {
            throw new MessageConversionException("RabbitMQ 消息体超过容量限制");
        }
    }

    private void applyMessageTtl(MessageProperties messageProperties) {
        Duration messageTtl = properties.getMessageTtl();
        if (messageTtl == null || messageTtl.isZero() || messageTtl.isNegative()) {
            return;
        }
        messageProperties.setExpiration(Long.toString(messageTtl.toMillis()));
    }
}
