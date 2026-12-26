package com.omninest.modules.reader.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.omninest.common.processing.TempStagingPort;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.reader.config.ReaderArchiveLimitsProperties;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

/**
 * EPUB 归档暂存服务测试，验证任意运行时异常下均会清理临时文件。
 *
 * @author OmniNest
 */
class ReaderEpubArchiveStagerTest {

    @TempDir
    Path tempDir;

    @Test
    void cleansUpTempFileOnUnexpectedRuntimeException() throws Exception {
        UUID ownerId = UUID.randomUUID();
        UUID fileNodeId = UUID.randomUUID();
        Path createdFile = Files.createTempFile(tempDir, "omninest-epub-", ".epub");
        FileQueryService fileQueryService = mock(FileQueryService.class);
        when(fileQueryService.openOwnedFileContent(ownerId, fileNodeId))
                .thenThrow(new IllegalStateException("storage client crashed"));
        TempStagingPort stagingPort = mock(TempStagingPort.class);
        when(stagingPort.createTempFile(any(), any(), any())).thenReturn(createdFile);

        ReaderEpubArchiveStager stager = new ReaderEpubArchiveStager(
                fileQueryService,
                new ReaderArchiveSafetyPolicy(new ReaderArchiveLimitsProperties()),
                stagingPort
        );
        FileDescriptor descriptor = new FileDescriptor(
                fileNodeId, ownerId, null, "FILE", "book.epub", "/book.epub",
                "application/epub+zip", 1024L, null, "UPLOAD", false, false,
                SpaceType.PERSONAL, ownerId, null, null);

        assertThatThrownBy(() -> stager.stage(descriptor))
                .isInstanceOf(IllegalStateException.class)
                .hasMessage("storage client crashed");
        assertThat(Files.exists(createdFile)).isFalse();
    }
}
