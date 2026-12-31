package com.omninest.modules.file.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.omninest.common.audit.AdminAuditRecorder;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.storage.ObjectStorageClient;
import com.omninest.common.sync.UserSyncEventRecorder;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FileObject;
import com.omninest.modules.file.domain.NodeType;
import com.omninest.modules.file.domain.ShareLink;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.domain.SourceType;
import com.omninest.modules.file.dto.ShareTransferRequest;
import com.omninest.modules.file.dto.ShareTransferResult;
import com.omninest.modules.file.repository.FileAccessRecordRepository;
import com.omninest.modules.file.repository.FileFavoriteRepository;
import com.omninest.modules.file.repository.FileNodeRepository;
import com.omninest.modules.file.repository.FileObjectRepository;
import com.omninest.modules.file.repository.FileShareRecipientRepository;
import com.omninest.modules.file.repository.ShareLinkRepository;
import com.omninest.modules.quota.service.StorageQuotaService;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.transaction.support.TransactionCallback;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 定向分享转存安全契约测试。
 *
 * @author OmniNest
 */
class FileShareTransferServiceTest {

    private static final UUID OWNER = UUID.fromString("20000000-0000-0000-0000-000000000001");
    private static final UUID RECIPIENT = UUID.fromString("20000000-0000-0000-0000-000000000002");
    private static final UUID SHARE_ID = UUID.fromString("20000000-0000-0000-0000-000000000003");
    private static final UUID SOURCE_ID = UUID.fromString("20000000-0000-0000-0000-000000000004");
    private static final UUID OBJECT_ID = UUID.fromString("20000000-0000-0000-0000-000000000005");
    private static final UUID TARGET_ID = UUID.fromString("20000000-0000-0000-0000-000000000006");
    private static final String TOKEN_HASH = "never-copy-this-token-hash";

    private final FileShareRecipientRepository recipientRepository = mock(FileShareRecipientRepository.class);
    private final ShareLinkRepository shareRepository = mock(ShareLinkRepository.class);
    private final FileNodeRepository nodeRepository = mock(FileNodeRepository.class);
    private final FileObjectRepository objectRepository = mock(FileObjectRepository.class);
    private final FileFavoriteRepository favoriteRepository = mock(FileFavoriteRepository.class);
    private final StorageQuotaService quotaService = mock(StorageQuotaService.class);
    private final SharedSpaceService sharedSpaceService = mock(SharedSpaceService.class);
    private final UserSyncEventRecorder syncEventRecorder = mock(UserSyncEventRecorder.class);
    private final AdminAuditRecorder auditRecorder = mock(AdminAuditRecorder.class);
    private final TransactionTemplate transactionTemplate = mock(TransactionTemplate.class);

    private final FileNodeSupport nodeSupport = new FileNodeSupport(
            userIds -> Map.of(),
            (ownerUserId, fileNodeIds) -> Map.of(),
            nodeRepository,
            sharedSpaceService,
            favoriteRepository
    );
    private final FileManagerService fileManagerService = new FileManagerService(
            nodeRepository,
            mock(FileAccessRecordRepository.class),
            objectRepository,
            mock(ObjectStorageClient.class),
            nodeSupport,
            quotaService,
            mock(SharedSpaceQuotaService.class),
            sharedSpaceService,
            syncEventRecorder,
            mock(FileDownloadContentService.class),
            transactionTemplate
    );
    private final FileShareTransferService service = new FileShareTransferService(
            recipientRepository,
            shareRepository,
            nodeRepository,
            fileManagerService,
            auditRecorder,
            transactionTemplate
    );

    @BeforeEach
    void setUp() {
        when(transactionTemplate.execute(any())).thenAnswer(invocation -> {
            TransactionCallback<?> callback = invocation.getArgument(0);
            return callback.doInTransaction(null);
        });
        when(recipientRepository.existsByShareLink_IdAndRecipientUserId(SHARE_ID, RECIPIENT))
                .thenReturn(true);
        when(shareRepository.findByIdForUpdate(SHARE_ID)).thenReturn(Optional.of(share(NodeType.FILE)));
        when(shareRepository.consumeAccess(eq(SHARE_ID), any(Instant.class))).thenReturn(1);
        when(nodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(SOURCE_ID, OWNER))
                .thenReturn(Optional.of(source(NodeType.FILE)));
        when(nodeRepository.saveAll(anyList())).thenAnswer(invocation -> invocation.getArgument(0));
        when(objectRepository.findAllById(anyCollection())).thenAnswer(invocation -> {
            Collection<UUID> ids = invocation.getArgument(0);
            return ids.stream().map(this::storedObject).toList();
        });
    }

    @Test
    void transfersFileForRealRecipientAndRecordsQuotaAndAudit() {
        ShareTransferResult result = service.transfer(RECIPIENT, SHARE_ID, null);

        assertThat(result.targetNodeId()).isNotEqualTo(SOURCE_ID);
        assertThat(result.name()).isEqualTo("report.pdf");
        assertThat(result.nodeType()).isEqualTo(NodeType.FILE.getValue());
        assertThat(result.sizeBytes()).isEqualTo(2048L);
        assertThat(result.toString())
                .doesNotContain(TOKEN_HASH, "/report.pdf", "C:\\", "object-key");

        List<FileNode> copies = savedNodes();
        assertThat(copies).singleElement().satisfies(copy -> {
            assertThat(copy.getOwnerUserId()).isEqualTo(RECIPIENT);
            assertThat(copy.getSpaceType()).isEqualTo(SpaceType.PERSONAL);
            assertThat(copy.getSourceType()).isEqualTo(SourceType.SHARE.getValue());
            assertThat(copy.getCurrentObjectId()).isEqualTo(OBJECT_ID);
            assertThat(copy.isShared()).isFalse();
            assertThat(copy.getNormalizedPath()).isEqualTo("/report.pdf");
        });
        verify(shareRepository).consumeAccess(eq(SHARE_ID), any(Instant.class));
        verify(nodeRepository, never()).findOwnedForUpdate(any(), any());
        verify(quotaService).chargeUsage(RECIPIENT, 2048L);
        verify(syncEventRecorder).record(any());

        @SuppressWarnings("unchecked")
        ArgumentCaptor<Map<String, Object>> metadata = ArgumentCaptor.forClass(Map.class);
        verify(auditRecorder).recordWithMetadata(
                eq(RECIPIENT), eq("FILE_SHARE_TRANSFER"), eq("FILE_SHARE"), eq(SHARE_ID), metadata.capture());
        assertThat(metadata.getValue())
                .containsEntry("recipientUserId", RECIPIENT)
                .containsEntry("sourceOwnerUserId", OWNER)
                .containsEntry("sourceNodeId", SOURCE_ID)
                .containsEntry("targetNodeId", result.targetNodeId())
                .doesNotContainKey("token")
                .doesNotContainValue(TOKEN_HASH);
    }

    @Test
    void transfersIntoRecipientOwnedPersonalFolder() {
        FileNode target = folder(TARGET_ID, RECIPIENT, "/Documents");
        when(nodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(TARGET_ID, RECIPIENT))
                .thenReturn(Optional.of(target));

        ShareTransferResult result = service.transfer(
                RECIPIENT, SHARE_ID, new ShareTransferRequest(TARGET_ID));

        assertThat(savedNodes()).singleElement().satisfies(copy -> {
            assertThat(copy.getParentId()).isEqualTo(TARGET_ID);
            assertThat(copy.getNormalizedPath()).isEqualTo("/Documents/report.pdf");
            assertThat(copy.getSpaceType()).isEqualTo(SpaceType.PERSONAL);
        });
        assertThat(result.targetNodeId()).isNotNull();
    }

    @Test
    void copiesWholeFolderAndChargesOnlyFileBytes() {
        when(shareRepository.findByIdForUpdate(SHARE_ID)).thenReturn(Optional.of(share(NodeType.FOLDER)));
        FileNode root = source(NodeType.FOLDER);
        root.setName("docs");
        root.setNormalizedPath("/docs");
        root.setSizeBytes(0L);
        root.setCurrentObjectId(null);
        when(nodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(SOURCE_ID, OWNER))
                .thenReturn(Optional.of(root));
        UUID subId = UUID.randomUUID();
        UUID childId = UUID.randomUUID();
        UUID childObjectId = UUID.randomUUID();
        FileNode sub = folder(subId, OWNER, "/docs/sub");
        sub.setParentId(SOURCE_ID);
        FileNode child = source(NodeType.FILE);
        child.setId(childId);
        child.setParentId(subId);
        child.setName("a.txt");
        child.setNormalizedPath("/docs/sub/a.txt");
        child.setSizeBytes(1024L);
        child.setCurrentObjectId(childObjectId);
        when(nodeRepository.findByOwnerUserIdAndSpaceTypeAndNormalizedPathStartingWithAndDeletedFalse(
                OWNER, SpaceType.PERSONAL, "/docs/")).thenReturn(List.of(child, sub));

        service.transfer(RECIPIENT, SHARE_ID, null);

        List<FileNode> copies = savedNodes();
        assertThat(copies).hasSize(3);
        assertThat(copies).allSatisfy(copy -> {
            assertThat(copy.getOwnerUserId()).isEqualTo(RECIPIENT);
            assertThat(copy.getSpaceType()).isEqualTo(SpaceType.PERSONAL);
            assertThat(copy.getSourceType()).isEqualTo(SourceType.SHARE.getValue());
        });
        assertThat(copies).anySatisfy(copy -> {
            assertThat(copy.getName()).isEqualTo("a.txt");
            assertThat(copy.getCurrentObjectId()).isEqualTo(childObjectId);
            assertThat(copy.getNormalizedPath()).isEqualTo("/docs/sub/a.txt");
        });
        verify(quotaService).chargeUsage(RECIPIENT, 1024L);
        verify(auditRecorder).recordWithMetadata(
                eq(RECIPIENT), eq("FILE_SHARE_TRANSFER"), eq("FILE_SHARE"), eq(SHARE_ID), any());
    }

    @Test
    void rejectsNonRecipientBeforeReadingShare() {
        when(recipientRepository.existsByShareLink_IdAndRecipientUserId(SHARE_ID, RECIPIENT))
                .thenReturn(false);

        assertFailure(ErrorCode.FORBIDDEN, "不是分享给你的");

        verify(shareRepository, never()).findByIdForUpdate(any());
        verify(shareRepository, never()).consumeAccess(any(), any());
        verify(nodeRepository, never()).findOwnedForUpdate(any(), any());
        verify(nodeRepository, never()).saveAll(anyList());
        verify(objectRepository, never()).findAllById(anyCollection());
        verifyNoInteractions(quotaService, auditRecorder);
    }

    @Test
    void rejectsMissingShareForRecipient() {
        when(shareRepository.findByIdForUpdate(SHARE_ID)).thenReturn(Optional.empty());

        assertFailure(ErrorCode.FILE_NOT_FOUND, "分享链接不存在");

        verify(shareRepository, never()).consumeAccess(any(), any());
    }

    @Test
    void rejectsRevokedShare() {
        ShareLink revoked = share(NodeType.FILE);
        revoked.setDisabledAt(Instant.now().minusSeconds(30));
        when(shareRepository.findByIdForUpdate(SHARE_ID)).thenReturn(Optional.of(revoked));

        assertFailure(ErrorCode.CONFLICT, "已撤销");

        verify(shareRepository, never()).consumeAccess(any(), any());
        verifyNoInteractions(quotaService, auditRecorder);
    }

    @Test
    void rejectsExpiredShare() {
        ShareLink expired = share(NodeType.FILE);
        expired.setExpiresAt(Instant.now().minusSeconds(1));
        when(shareRepository.findByIdForUpdate(SHARE_ID)).thenReturn(Optional.of(expired));

        assertFailure(ErrorCode.CONFLICT, "已过期");

        verify(shareRepository, never()).consumeAccess(any(), any());
        verifyNoInteractions(quotaService, auditRecorder);
    }

    @Test
    void rejectsExhaustedAccessCount() {
        ShareLink exhausted = share(NodeType.FILE);
        exhausted.setMaxAccessCount(1);
        exhausted.setAccessCount(1);
        when(shareRepository.findByIdForUpdate(SHARE_ID)).thenReturn(Optional.of(exhausted));

        assertFailure(ErrorCode.CONFLICT, "访问次数已达上限");

        verify(shareRepository, never()).consumeAccess(any(), any());
        verifyNoInteractions(quotaService, auditRecorder);
    }

    @Test
    void rejectsShareWithoutDownloadCapability() {
        ShareLink previewOnly = share(NodeType.FILE);
        previewOnly.setAllowDownloads(false);
        when(shareRepository.findByIdForUpdate(SHARE_ID)).thenReturn(Optional.of(previewOnly));

        assertFailure(ErrorCode.FORBIDDEN, "禁止下载和转存");

        verify(shareRepository, never()).consumeAccess(any(), any());
        verifyNoInteractions(quotaService, auditRecorder);
    }

    @Test
    void rejectsConcurrentAccessExhaustionAtomically() {
        ShareLink exhausted = share(NodeType.FILE);
        exhausted.setMaxAccessCount(1);
        exhausted.setAccessCount(1);
        when(shareRepository.consumeAccess(eq(SHARE_ID), any(Instant.class))).thenReturn(0);
        when(shareRepository.findByIdForUpdate(SHARE_ID))
                .thenReturn(Optional.of(share(NodeType.FILE)), Optional.of(exhausted));

        assertFailure(ErrorCode.CONFLICT, "访问次数已达上限");

        verify(nodeRepository, never()).saveAll(anyList());
        verifyNoInteractions(quotaService, auditRecorder);
    }

    @Test
    void rejectsDeletedOrNonPersonalSource() {
        FileNode deleted = source(NodeType.FILE);
        deleted.setDeleted(true);
        when(nodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(SOURCE_ID, OWNER))
                .thenReturn(Optional.of(deleted));
        assertFailure(ErrorCode.FILE_NOT_FOUND, "分享源文件不存在");

        FileNode shared = source(NodeType.FILE);
        shared.setSpaceType(SpaceType.SHARED);
        when(nodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(SOURCE_ID, OWNER))
                .thenReturn(Optional.of(shared));
        assertFailure(ErrorCode.FILE_NOT_FOUND, "分享源文件不存在");

        verify(nodeRepository, never()).saveAll(anyList());
        verifyNoInteractions(quotaService, auditRecorder);
    }

    @Test
    void rejectsSourceWhoseTypeNoLongerMatchesShare() {
        when(nodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(SOURCE_ID, OWNER))
                .thenReturn(Optional.of(source(NodeType.FOLDER)));

        assertFailure(ErrorCode.FILE_NOT_FOUND, "分享源文件不存在");

        verify(nodeRepository, never()).saveAll(anyList());
    }

    @Test
    void rejectsMissingContentObjectBeforeQuotaOrAudit() {
        when(objectRepository.findAllById(anyCollection())).thenReturn(List.of());

        assertFailure(ErrorCode.FILE_NOT_FOUND, "内容不存在或已被删除");

        verify(nodeRepository, never()).saveAll(anyList());
        verifyNoInteractions(quotaService, auditRecorder);
    }

    @Test
    void rejectsForeignOrSharedTargetFolder() {
        when(nodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(TARGET_ID, RECIPIENT))
                .thenReturn(Optional.empty());
        assertFailure(ErrorCode.FILE_NOT_FOUND, "目标文件夹不存在", new ShareTransferRequest(TARGET_ID));

        FileNode shared = folder(TARGET_ID, RECIPIENT, "/Shared");
        shared.setSpaceType(SpaceType.SHARED);
        when(nodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(TARGET_ID, RECIPIENT))
                .thenReturn(Optional.of(shared));
        assertFailure(ErrorCode.FILE_PATH_INVALID, "目标必须是个人空间文件夹", new ShareTransferRequest(TARGET_ID));

        verify(nodeRepository, never()).saveAll(anyList());
        verifyNoInteractions(quotaService, auditRecorder);
    }

    @Test
    void quotaFailurePreventsNodeSyncAndAuditWrites() {
        doThrow(new BusinessException(ErrorCode.FILE_QUOTA_EXCEEDED, "存储配额不足"))
                .when(quotaService).chargeUsage(RECIPIENT, 2048L);

        assertFailure(ErrorCode.FILE_QUOTA_EXCEEDED, "存储配额不足");

        verify(nodeRepository, never()).saveAll(anyList());
        verifyNoInteractions(syncEventRecorder, auditRecorder);
    }

    private void assertFailure(ErrorCode errorCode, String message) {
        assertFailure(errorCode, message, null);
    }

    private void assertFailure(ErrorCode errorCode, String message, ShareTransferRequest request) {
        assertThatThrownBy(() -> service.transfer(RECIPIENT, SHARE_ID, request))
                .isInstanceOfSatisfying(BusinessException.class, exception -> {
                    assertThat(exception.errorCode()).isEqualTo(errorCode);
                    assertThat(exception.getMessage()).contains(message);
                });
    }

    private ShareLink share(NodeType nodeType) {
        ShareLink link = new ShareLink();
        link.setId(SHARE_ID);
        link.setOwnerUserId(OWNER);
        link.setResourceType(nodeType.getValue());
        link.setResourceId(SOURCE_ID);
        link.setTokenHash(TOKEN_HASH);
        link.setAllowDownloads(true);
        return link;
    }

    private FileNode source(NodeType nodeType) {
        FileNode node = new FileNode();
        node.setId(SOURCE_ID);
        node.setOwnerUserId(OWNER);
        node.setParentId(null);
        node.setNodeType(nodeType.getValue());
        node.setName(nodeType == NodeType.FILE ? "report.pdf" : "docs");
        node.setNormalizedPath(nodeType == NodeType.FILE ? "/report.pdf" : "/docs");
        node.setMimeType(nodeType == NodeType.FILE ? "application/pdf" : null);
        node.setSizeBytes(nodeType == NodeType.FILE ? 2048L : 0L);
        node.setCurrentObjectId(nodeType == NodeType.FILE ? OBJECT_ID : null);
        node.setSourceType(SourceType.LOCAL.getValue());
        node.setSpaceType(SpaceType.PERSONAL);
        return node;
    }

    private FileNode folder(UUID id, UUID ownerUserId, String path) {
        FileNode folder = new FileNode();
        folder.setId(id);
        folder.setOwnerUserId(ownerUserId);
        folder.setNodeType(NodeType.FOLDER.getValue());
        folder.setName(path.substring(path.lastIndexOf('/') + 1));
        folder.setNormalizedPath(path);
        folder.setSizeBytes(0L);
        folder.setSpaceType(SpaceType.PERSONAL);
        return folder;
    }

    private FileObject storedObject(UUID id) {
        FileObject object = new FileObject();
        object.setId(id);
        object.setBucketName("bucket");
        object.setObjectKey("object-key/" + id);
        object.setSizeBytes(2048L);
        object.setMimeType("application/pdf");
        return object;
    }

    @SuppressWarnings("unchecked")
    private List<FileNode> savedNodes() {
        ArgumentCaptor<Iterable<FileNode>> captor = ArgumentCaptor.forClass(Iterable.class);
        verify(nodeRepository).saveAll(captor.capture());
        List<FileNode> nodes = new ArrayList<>();
        captor.getValue().forEach(nodes::add);
        return nodes;
    }
}
