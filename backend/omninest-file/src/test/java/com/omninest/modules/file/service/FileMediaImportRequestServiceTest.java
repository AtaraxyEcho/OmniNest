package com.omninest.modules.file.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FilePurgeState;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.MediaImportTaskDto;
import com.omninest.modules.file.dto.RequestMediaImportDto;
import com.omninest.modules.file.repository.FileNodeRepository;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * 媒体重导入请求的权限与空间隔离回归测试。
 *
 * @author OmniNest
 */
class FileMediaImportRequestServiceTest {
    private static final UUID UPLOADER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID OTHER_MEMBER_ID = UUID.fromString("10000000-0000-0000-0000-000000000002");
    private static final UUID NODE_ID = UUID.fromString("20000000-0000-0000-0000-000000000001");
    private static final UUID TASK_ID = UUID.fromString("30000000-0000-0000-0000-000000000001");

    private FileNodeRepository fileNodeRepository;
    private FileLifecycleGuard fileLifecycleGuard;
    private FilePostProcessingTaskService postProcessingTaskService;
    private SharedSpaceService sharedSpaceService;
    private FileMediaImportRequestService service;

    @BeforeEach
    void setUp() {
        fileNodeRepository = mock(FileNodeRepository.class);
        fileLifecycleGuard = mock(FileLifecycleGuard.class);
        postProcessingTaskService = mock(FilePostProcessingTaskService.class);
        sharedSpaceService = mock(SharedSpaceService.class);
        service = new FileMediaImportRequestService(
                fileNodeRepository,
                fileLifecycleGuard,
                postProcessingTaskService,
                sharedSpaceService
        );
    }

    @Test
    void rejectsReadOnlyMemberTriggeringMediaImportForOthersSharedFile() {
        FileNode sharedFile = mediaFile(SpaceType.SHARED, UPLOADER_ID, "concert.mp4");
        when(fileNodeRepository.findAllById(List.of(NODE_ID))).thenReturn(List.of(sharedFile));
        doThrow(new BusinessException(ErrorCode.FORBIDDEN, "无共享空间写权限"))
                .when(sharedSpaceService).requireSharedWrite(OTHER_MEMBER_ID);

        assertThatThrownBy(() -> service.request(
                OTHER_MEMBER_ID,
                new RequestMediaImportDto(List.of(NODE_ID), "VIDEO")
        ))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("无共享空间写权限");

        verify(fileLifecycleGuard).requireReadable(OTHER_MEMBER_ID, NODE_ID);
        verify(sharedSpaceService).requireSharedWrite(OTHER_MEMBER_ID);
        verify(postProcessingTaskService, never()).enqueueMediaAutoImport(any());
    }

    @Test
    void allowsOriginalUploaderToReimportOwnSharedFileWithoutExtraSharedWriteCheck() {
        FileNode sharedFile = mediaFile(SpaceType.SHARED, UPLOADER_ID, "concert.mp4");
        when(fileNodeRepository.findAllById(List.of(NODE_ID))).thenReturn(List.of(sharedFile));
        when(postProcessingTaskService.enqueueMediaAutoImport(any())).thenReturn(TASK_ID);

        List<MediaImportTaskDto> result = service.request(
                UPLOADER_ID,
                new RequestMediaImportDto(List.of(NODE_ID), "VIDEO")
        );

        assertThat(result).containsExactly(new MediaImportTaskDto(NODE_ID, TASK_ID));
        verify(fileLifecycleGuard).requireReadable(UPLOADER_ID, NODE_ID);
        verify(sharedSpaceService, never()).requireSharedWrite(any());
        verify(postProcessingTaskService).enqueueMediaAutoImport(any());
    }

    @Test
    void checksOwnedWritableForPersonalSpaceFile() {
        FileNode personalFile = mediaFile(SpaceType.PERSONAL, UPLOADER_ID, "song.flac");
        when(fileNodeRepository.findAllById(List.of(NODE_ID))).thenReturn(List.of(personalFile));
        when(fileLifecycleGuard.filterOwnedProcessable(UPLOADER_ID, Set.of(NODE_ID)))
                .thenReturn(Set.of(NODE_ID));
        when(postProcessingTaskService.enqueueMediaAutoImport(any())).thenReturn(TASK_ID);

        List<MediaImportTaskDto> result = service.request(
                UPLOADER_ID,
                new RequestMediaImportDto(List.of(NODE_ID), "MUSIC")
        );

        assertThat(result).containsExactly(new MediaImportTaskDto(NODE_ID, TASK_ID));
        verify(fileLifecycleGuard).requireOwnedWritable(UPLOADER_ID, NODE_ID);
        verify(sharedSpaceService, never()).requireSharedWrite(any());
    }

    private FileNode mediaFile(SpaceType spaceType, UUID ownerUserId, String name) {
        FileNode node = new FileNode();
        node.setId(NODE_ID);
        node.setOwnerUserId(ownerUserId);
        node.setSpaceType(spaceType);
        node.setNodeType("FILE");
        node.setName(name);
        node.setNormalizedPath("/" + name);
        node.setPurgeState(FilePurgeState.NONE);
        node.setDeleted(false);
        return node;
    }
}
