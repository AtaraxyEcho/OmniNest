package com.omninest.modules.file.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.SessionRevocationChecker;
import com.omninest.common.user.UserAccountQuery;
import com.omninest.modules.file.domain.FileContentRef;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FilePurgeState;
import com.omninest.modules.file.domain.NodeType;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.domain.StorageLocation;
import com.omninest.modules.file.dto.FileContentResource;
import com.omninest.modules.file.dto.FileDownloadUrlDto;
import com.omninest.modules.file.repository.FileContentRefRepository;
import com.omninest.modules.file.repository.FileNodeRepository;
import com.omninest.modules.file.repository.FileObjectRepository;
import com.omninest.modules.file.repository.StorageExternalAccountRepository;
import com.omninest.modules.file.repository.StorageLocationRepository;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.core.io.FileSystemResource;

/**
 * 本地媒体令牌读取时复核测试。
 *
 * <p>令牌在 2 小时有效期内不再等同于"仍有权限"：分享撤销、成员降权、空间变化或
 * 文件进入清理流程后，已发地址必须在读取时被拒。</p>
 *
 * @author OmniNest
 */
class FileContentAccessServiceTest {

    private static final UUID OWNER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID MEMBER_ID = UUID.fromString("10000000-0000-0000-0000-000000000002");
    private static final UUID FILE_ID = UUID.fromString("20000000-0000-0000-0000-000000000001");
    private static final FileContentResource RESOURCE = new FileContentResource(
            new FileSystemResource("movie.mkv"), "movie.mkv", 1024L, "video/x-matroska");

    private final FileContentProvider provider = mock(FileContentProvider.class);
    private final FileNodeRepository fileNodeRepository = mock(FileNodeRepository.class);
    private final FileObjectRepository fileObjectRepository = mock(FileObjectRepository.class);
    private final LocalContentAccessTokenService tokenService =
            mock(LocalContentAccessTokenService.class);
    private final SharedSpaceService sharedSpaceService = mock(SharedSpaceService.class);
    private final FileShareRecipientAccessService shareRecipientAccessService =
            mock(FileShareRecipientAccessService.class);
    private final FileContentAccessService service = new FileContentAccessService(
            List.of(provider),
            fileNodeRepository,
            fileObjectRepository,
            tokenService,
            sharedSpaceService,
            shareRecipientAccessService
    );

    @Test
    @DisplayName("所有者自己的令牌在有效期内正常读取")
    void ownerGrantStillReads() {
        FileNode node = file(SpaceType.PERSONAL, OWNER_ID);
        grant(OWNER_ID, SpaceType.PERSONAL);
        when(fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(FILE_ID, OWNER_ID))
                .thenReturn(Optional.of(node));
        when(provider.supports(node)).thenReturn(true);
        when(provider.providerType()).thenReturn("LOCAL_FILESYSTEM");
        when(provider.findRangeResource(node)).thenReturn(Optional.of(RESOURCE));

        assertThat(service.openPublicLocalResource("token").fileName()).isEqualTo("movie.mkv");
    }

    @Test
    @DisplayName("定向分享被撤销后，已发地址在有效期内也必须失效")
    void revokedRecipientShareIsRejected() {
        FileNode node = file(SpaceType.PERSONAL, OWNER_ID);
        grant(MEMBER_ID, SpaceType.PERSONAL);
        when(fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(FILE_ID, OWNER_ID))
                .thenReturn(Optional.of(node));
        when(shareRecipientAccessService.canDownloadRecipientNode(MEMBER_ID, node)).thenReturn(false);

        assertThatThrownBy(() -> service.openPublicLocalResource("token"))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).errorCode())
                .isEqualTo(ErrorCode.FORBIDDEN);
    }

    @Test
    @DisplayName("共享空间成员失去下载位后，已发地址不再可读")
    void demotedSharedMemberIsRejected() {
        FileNode node = file(SpaceType.SHARED, OWNER_ID);
        grant(MEMBER_ID, SpaceType.SHARED);
        when(fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(FILE_ID, OWNER_ID))
                .thenReturn(Optional.of(node));
        when(sharedSpaceService.canDownload(MEMBER_ID)).thenReturn(false);

        assertThatThrownBy(() -> service.openPublicLocalResource("token"))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).errorCode())
                .isEqualTo(ErrorCode.FORBIDDEN);
    }

    @Test
    @DisplayName("共享空间成员仍具备下载位时继续可读")
    void sharedMemberWithPermissionStillReads() {
        FileNode node = file(SpaceType.SHARED, OWNER_ID);
        grant(MEMBER_ID, SpaceType.SHARED);
        when(fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(FILE_ID, OWNER_ID))
                .thenReturn(Optional.of(node));
        when(sharedSpaceService.canDownload(MEMBER_ID)).thenReturn(true);
        when(provider.supports(node)).thenReturn(true);
        when(provider.providerType()).thenReturn("LOCAL_FILESYSTEM");
        when(provider.findRangeResource(node)).thenReturn(Optional.of(RESOURCE));

        assertThat(service.openPublicLocalResource("token").sizeBytes()).isEqualTo(1024L);
    }

    @Test
    @DisplayName("文件换空间后旧地址按授权失效处理")
    void spaceMismatchIsRejected() {
        FileNode node = file(SpaceType.SHARED, OWNER_ID);
        grant(OWNER_ID, SpaceType.PERSONAL);
        when(fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(FILE_ID, OWNER_ID))
                .thenReturn(Optional.of(node));

        assertThatThrownBy(() -> service.openPublicLocalResource("token"))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).errorCode())
                .isEqualTo(ErrorCode.FORBIDDEN);
    }

    @Test
    @DisplayName("文件进入永久删除流程后拒绝继续读")
    void purgingFileIsRejected() {
        FileNode node = file(SpaceType.PERSONAL, OWNER_ID);
        node.setPurgeState(FilePurgeState.QUEUED);
        grant(OWNER_ID, SpaceType.PERSONAL);
        when(fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(FILE_ID, OWNER_ID))
                .thenReturn(Optional.of(node));

        assertThatThrownBy(() -> service.openPublicLocalResource("token"))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).errorCode())
                .isEqualTo(ErrorCode.FILE_LIFECYCLE_CONFLICT);
    }

    @Test
    @DisplayName("批量签名为本地文件使用请求者身份创建短期地址")
    void batchCreatesLocalFileUrlForRequester() {
        FileNode node = file(SpaceType.SHARED, OWNER_ID);
        FileDownloadUrlDto expected = new FileDownloadUrlDto(
                FILE_ID, "movie.mkv", "/api/v1/public/file-content/local-token",
                Instant.now().plusSeconds(3600));
        when(provider.supports(node)).thenReturn(true);
        when(provider.createDownloadUrl(node, MEMBER_ID)).thenReturn(expected);

        Map<UUID, FileDownloadUrlDto> result = service.createDownloadUrls(
                MEMBER_ID, List.of(node));

        assertThat(result).containsEntry(FILE_ID, expected);
        verify(provider).createDownloadUrl(node, MEMBER_ID);
    }

    @Test
    @DisplayName("非受管批量签名预先批量加载引用与位置，直接按提供者类型分派而不逐节点探测")
    void batchPreloadsRefsAndLocationsForNonManagedNodes() {
        FileContentRefRepository refRepository = mock(FileContentRefRepository.class);
        StorageLocationRepository locationRepository = mock(StorageLocationRepository.class);
        StorageExternalAccountRepository accountRepository = mock(StorageExternalAccountRepository.class);
        FileContentAccessService batchService = new FileContentAccessService(
                List.of(provider),
                fileNodeRepository,
                fileObjectRepository,
                tokenService,
                sharedSpaceService,
                shareRecipientAccessService,
                null,
                null,
                refRepository,
                locationRepository,
                accountRepository
        );
        UUID secondFileId = UUID.fromString("20000000-0000-0000-0000-000000000002");
        UUID locationId = UUID.fromString("30000000-0000-0000-0000-000000000001");
        FileNode node1 = file(SpaceType.PERSONAL, OWNER_ID);
        FileNode node2 = file(SpaceType.PERSONAL, OWNER_ID);
        node2.setId(secondFileId);
        node2.setName("photo.jpg");

        FileContentRef ref1 = new FileContentRef();
        ref1.setFileNodeId(FILE_ID);
        ref1.setStorageLocationId(locationId);
        FileContentRef ref2 = new FileContentRef();
        ref2.setFileNodeId(secondFileId);
        ref2.setStorageLocationId(locationId);

        StorageLocation location = new StorageLocation();
        location.setId(locationId);
        location.setProviderType("LOCAL_FILESYSTEM");
        location.setEnabled(true);

        FileDownloadUrlDto dto1 = new FileDownloadUrlDto(
                FILE_ID, "movie.mkv", "/api/v1/public/file-content/t1", Instant.now().plusSeconds(3600));
        FileDownloadUrlDto dto2 = new FileDownloadUrlDto(
                secondFileId, "photo.jpg", "/api/v1/public/file-content/t2", Instant.now().plusSeconds(3600));

        when(provider.providerType()).thenReturn("LOCAL_FILESYSTEM");
        when(refRepository.findByFileNodeIdIn(List.of(FILE_ID, secondFileId)))
                .thenReturn(List.of(ref1, ref2));
        when(locationRepository.findAllById(any())).thenReturn(List.of(location));
        when(provider.createDownloadUrls(
                any(), any(), any(), any(), any()
        )).thenReturn(Map.of(FILE_ID, dto1, secondFileId, dto2));

        Map<UUID, FileDownloadUrlDto> result = batchService.createDownloadUrls(
                OWNER_ID, List.of(node1, node2));

        assertThat(result).containsEntry(FILE_ID, dto1).containsEntry(secondFileId, dto2);
        verify(provider, never()).supports(any());
        verify(provider, never()).createDownloadUrl(any(), any(UUID.class));
        verify(refRepository).findByFileNodeIdIn(List.of(FILE_ID, secondFileId));
    }

    @Test
    @DisplayName("账号停用、会话吊销或共享空间关闭时，即使是所有者也拒绝继续使用旧令牌")
    void rejectsDisabledOwnerRevokedSessionAndDisabledSharedSpace() {
        UserAccountQuery accountQuery = mock(UserAccountQuery.class);
        SessionRevocationChecker revocationChecker = mock(SessionRevocationChecker.class);
        FileContentAccessService guardedService = new FileContentAccessService(
                List.of(provider),
                fileNodeRepository,
                fileObjectRepository,
                tokenService,
                sharedSpaceService,
                shareRecipientAccessService,
                accountQuery,
                revocationChecker
        );
        UUID sessionId = UUID.randomUUID();
        Instant issuedAt = Instant.now().minusSeconds(30);
        Instant expiresAt = Instant.now().plusSeconds(3600);
        FileNode personalNode = file(SpaceType.PERSONAL, OWNER_ID);
        when(fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(FILE_ID, OWNER_ID))
                .thenReturn(Optional.of(personalNode));
        when(tokenService.requireGrant("token")).thenReturn(
                new LocalContentAccessTokenService.AccessGrant(
                        OWNER_ID, FILE_ID, OWNER_ID, SpaceType.PERSONAL, issuedAt, expiresAt, sessionId));

        // 1. 账号被禁用
        when(accountQuery.findStatuses(List.of(OWNER_ID))).thenReturn(Map.of(OWNER_ID, "DISABLED"));
        assertThatThrownBy(() -> guardedService.openPublicLocalResource("token"))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).errorCode())
                .isEqualTo(ErrorCode.FORBIDDEN);

        // 2. 会话已吊销
        when(accountQuery.findStatuses(List.of(OWNER_ID))).thenReturn(Map.of(OWNER_ID, "ACTIVE"));
        when(revocationChecker.isRevoked(OWNER_ID, sessionId)).thenReturn(true);
        assertThatThrownBy(() -> guardedService.openPublicLocalResource("token"))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).errorCode())
                .isEqualTo(ErrorCode.FORBIDDEN);

        // 3. 权限变更导致旧令牌陈旧
        when(revocationChecker.isRevoked(OWNER_ID, sessionId)).thenReturn(false);
        when(revocationChecker.isTokenStale(OWNER_ID, issuedAt)).thenReturn(true);
        assertThatThrownBy(() -> guardedService.openPublicLocalResource("token"))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).errorCode())
                .isEqualTo(ErrorCode.FORBIDDEN);

        // 4. 共享空间关闭后，原上传者也被拒绝
        when(revocationChecker.isTokenStale(OWNER_ID, issuedAt)).thenReturn(false);
        FileNode sharedNode = file(SpaceType.SHARED, OWNER_ID);
        when(fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(FILE_ID, OWNER_ID))
                .thenReturn(Optional.of(sharedNode));
        when(tokenService.requireGrant("token")).thenReturn(
                new LocalContentAccessTokenService.AccessGrant(
                        OWNER_ID, FILE_ID, OWNER_ID, SpaceType.SHARED, issuedAt, expiresAt, sessionId));
        when(sharedSpaceService.canDownload(OWNER_ID)).thenReturn(false);
        assertThatThrownBy(() -> guardedService.openPublicLocalResource("token"))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).errorCode())
                .isEqualTo(ErrorCode.FORBIDDEN);
    }

    private void grant(UUID requesterUserId, SpaceType spaceType) {
        when(tokenService.requireGrant("token")).thenReturn(
                new LocalContentAccessTokenService.AccessGrant(
                        OWNER_ID,
                        FILE_ID,
                        requesterUserId,
                        spaceType,
                        java.time.Instant.now().plusSeconds(3600)
                ));
    }

    private FileNode file(SpaceType spaceType, UUID owner) {
        FileNode node = new FileNode();
        node.setId(FILE_ID);
        node.setNodeType(NodeType.FILE.getValue());
        node.setSpaceType(spaceType);
        node.setOwnerUserId(owner);
        node.setName("movie.mkv");
        node.setSizeBytes(1024L);
        return node;
    }
}
