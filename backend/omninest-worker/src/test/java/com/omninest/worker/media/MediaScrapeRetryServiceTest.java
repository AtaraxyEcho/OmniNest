package com.omninest.worker.media;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.task.service.FailureResolution;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.modules.video.event.MediaScrapeRequestedEvent;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;

/**
 * 媒体刮削重试服务测试：验证退避重投与死信终态裁决。
 *
 * @author OmniNest
 */
class MediaScrapeRetryServiceTest {

    private static final UUID TASK_ID = UUID.fromString("40000000-0000-0000-0000-000000000001");
    private static final UUID OWNER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID FILE_ID = UUID.fromString("30000000-0000-0000-0000-000000000001");

    private final TaskRecordService taskRecordService = Mockito.mock(TaskRecordService.class);
    private final TaskDispatchService taskDispatchService = Mockito.mock(TaskDispatchService.class);
    private final MediaScrapeRetryService retryService =
            new MediaScrapeRetryService(taskRecordService, taskDispatchService);

    @Test
    void schedulesDelayedRedispatchThroughOutbox() {
        MediaScrapeRequestedEvent event = event();
        Instant nextRetryAt = Instant.now().plusSeconds(60);
        when(taskRecordService.resolveFailure(eq(TASK_ID), eq("IllegalStateException"), any(), any(Instant.class)))
                .thenReturn(new FailureResolution(true, false, 1, nextRetryAt));

        retryService.handleFailure(event, new IllegalStateException("provider unavailable"));

        verify(taskRecordService).resolveFailure(eq(TASK_ID), eq("IllegalStateException"), any(), any(Instant.class));
        verify(taskDispatchService).enqueueAt(
                eq(TASK_ID),
                eq(QueueNames.TASK_EXCHANGE),
                eq(QueueNames.MEDIA_SCRAPE_ROUTING_KEY),
                eq(event),
                eq(nextRetryAt)
        );
        verify(taskRecordService, never()).markDeadLetter(eq(TASK_ID), any(), any());
    }

    @Test
    void marksDeadLetterWhenRetriesExhausted() {
        MediaScrapeRequestedEvent event = event();
        when(taskRecordService.resolveFailure(eq(TASK_ID), eq("IllegalStateException"), any(), any(Instant.class)))
                .thenReturn(new FailureResolution(true, true, 3, null));

        retryService.handleFailure(event, new IllegalStateException("provider unavailable"));

        verify(taskRecordService).resolveFailure(eq(TASK_ID), eq("IllegalStateException"), any(), any(Instant.class));
        verify(taskRecordService, never()).markRetryWait(eq(TASK_ID), any(), any());
        verify(taskDispatchService, never()).enqueueAt(any(), any(), any(), any(), any());
    }

    private MediaScrapeRequestedEvent event() {
        return new MediaScrapeRequestedEvent(
                TASK_ID,
                OWNER_ID,
                FILE_ID,
                "测试影片",
                2026,
                null,
                null,
                false,
                null,
                null
        );
    }
}
