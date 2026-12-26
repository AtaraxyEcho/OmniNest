package com.omninest.modules.reader.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyMap;
import static org.mockito.ArgumentMatchers.anySet;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.event.ReaderParseTaskEvent;
import com.omninest.modules.reader.repository.ReaderItemRepository;
import com.omninest.modules.task.domain.TaskRecord;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskRecordService;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

/**
 * 文本书籍解析任务提交服务测试，验证并发活跃任务去重与正常提交。
 *
 * @author OmniNest
 */
@ExtendWith(MockitoExtension.class)
class ReaderTextParseSubmissionServiceTest {

    private static final UUID OWNER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID ITEM_ID = UUID.fromString("20000000-0000-0000-0000-000000000001");
    private static final UUID FILE_NODE_ID = UUID.fromString("30000000-0000-0000-0000-000000000001");
    private static final UUID EXISTING_TASK_ID = UUID.fromString("40000000-0000-0000-0000-000000000001");

    @Mock
    private ReaderItemRepository itemRepository;

    @Mock
    private FileMetadataQueryService fileMetadataQueryService;

    @Mock
    private TaskRecordService taskRecordService;

    @Mock
    private TaskDispatchService taskDispatchService;

    @InjectMocks
    private ReaderTextParseSubmissionService service;

    @Test
    void submitReusesExistingActiveTaskWithoutCreatingDuplicate() {
        ReaderItem item = textItem();
        TaskRecord active = new TaskRecord();
        active.setId(EXISTING_TASK_ID);
        when(taskRecordService.findActiveResourceTask(
                eq(OWNER_ID), eq("READER_PARSE"), eq("READER_ITEM"), eq(ITEM_ID), anySet()))
                .thenReturn(Optional.of(active));

        UUID taskId = service.submit(item, false);

        assertThat(taskId).isEqualTo(EXISTING_TASK_ID);
        verify(itemRepository, never()).save(any());
        verify(taskRecordService, never()).createQueuedTask(
                any(), any(), any(), any(), any(), any(), any(), anyMap());
        verifyNoInteractions(taskDispatchService);
    }

    @Test
    void submitCreatesAndDispatchesTaskWhenNoActiveTaskExists() {
        ReaderItem item = textItem();
        FileDescriptor fileNode = new FileDescriptor(
                FILE_NODE_ID, OWNER_ID, null, "FILE", "book.epub", "/book.epub",
                "application/epub+zip", 1024L, null, "UPLOAD", false, false,
                SpaceType.PERSONAL, OWNER_ID, null, null);
        when(taskRecordService.findActiveResourceTask(
                eq(OWNER_ID), eq("READER_PARSE"), eq("READER_ITEM"), eq(ITEM_ID), anySet()))
                .thenReturn(Optional.empty());
        when(fileMetadataQueryService.findById(FILE_NODE_ID)).thenReturn(Optional.of(fileNode));

        UUID taskId = service.submit(item, false);

        assertThat(taskId).isNotNull();
        assertThat(item.getImportStatus()).isEqualTo("PARSING");
        verify(itemRepository).save(item);
        verify(taskRecordService).createQueuedTask(
                eq(taskId), eq(OWNER_ID), eq("READER_PARSE"),
                eq(QueueNames.READER_PARSE_ROUTING_KEY), eq("PENDING"),
                eq("READER_ITEM"), eq(ITEM_ID), anyMap());
        verify(taskDispatchService).enqueue(
                eq(taskId), eq(QueueNames.TASK_EXCHANGE),
                eq(QueueNames.READER_PARSE_ROUTING_KEY), any(ReaderParseTaskEvent.class));
    }

    private ReaderItem textItem() {
        ReaderItem item = new ReaderItem();
        item.setId(ITEM_ID);
        item.setOwnerUserId(OWNER_ID);
        item.setFileNodeId(FILE_NODE_ID);
        item.setItemType("EPUB");
        item.setContentKind("TEXT");
        item.setContentHash("hash");
        return item;
    }
}
