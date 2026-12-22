package com.omninest.modules.file.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.omninest.common.audit.AdminAuditRecorder;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.config.LocalMediaStorageProperties;
import com.omninest.modules.file.domain.StorageLocation;
import com.omninest.modules.file.dto.StorageLocationDtos.CreateStorageLocationRequest;
import com.omninest.modules.file.repository.FileContentRefRepository;
import com.omninest.modules.file.repository.StorageLocationRepository;
import com.omninest.modules.quota.port.AdminActorVerifier;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

/**
 * 存储位置运行时门禁测试。
 *
 * @author OmniNest
 */
class StorageLocationServiceTest {
    private final StorageLocationRepository locationRepository = Mockito.mock(StorageLocationRepository.class);
    private final FileContentRefRepository contentRefRepository = Mockito.mock(FileContentRefRepository.class);
    private final LocalMediaPathResolver pathResolver = Mockito.mock(LocalMediaPathResolver.class);
    private final LocalMediaRuntimeConfigService runtimeConfigService =
            Mockito.mock(LocalMediaRuntimeConfigService.class);
    private final StorageLocationInserter locationInserter = Mockito.mock(StorageLocationInserter.class);
    private final StorageLocationService service = new StorageLocationService(
            locationRepository,
            contentRefRepository,
            pathResolver,
            new LocalMediaStorageProperties(),
            runtimeConfigService,
            locationInserter,
            List.of(),
            Mockito.mock(AdminActorVerifier.class),
            Mockito.mock(AdminAuditRecorder.class)
    );

    @Test
    void disabledRuntimeReturnsNoAccessibleLocations() {
        Mockito.when(runtimeConfigService.isEnabled()).thenReturn(false);

        assertThat(service.listAccessible(UUID.randomUUID())).isEmpty();
        Mockito.verifyNoInteractions(locationRepository);
    }

    @Test
    void listAccessibleIncludesUserScopedLocationsAssignedToCurrentUser() {
        Mockito.when(runtimeConfigService.isEnabled()).thenReturn(true);
        UUID userId = UUID.randomUUID();
        StorageLocation system = systemLocation("media", ".");
        StorageLocation assigned = systemLocation("media", "Movies");
        assigned.setScopeType("USER");
        assigned.setScopeId(userId);
        StorageLocation otherUser = systemLocation("media", "Music");
        otherUser.setScopeType("USER");
        otherUser.setScopeId(UUID.randomUUID());
        Mockito.when(locationRepository.findAllByOrderByNameAsc())
                .thenReturn(List.of(system, assigned, otherUser));

        var accessible = service.listAccessible(userId);

        assertThat(accessible).extracting(location -> location.id())
                .containsExactly(system.getId(), assigned.getId());
    }

    @Test
    void disabledRuntimeRejectsLocationAccessBeforeRepositoryLookup() {
        Mockito.when(runtimeConfigService.isEnabled()).thenReturn(false);

        assertThatThrownBy(() -> service.requireAccessibleLocation(UUID.randomUUID(), UUID.randomUUID()))
                .isInstanceOf(BusinessException.class)
                .extracting(exception -> ((BusinessException) exception).errorCode())
                .isEqualTo(ErrorCode.DEPENDENCY_UNAVAILABLE);
        Mockito.verifyNoInteractions(locationRepository, pathResolver);
    }

    @Test
    void createRejectsDuplicateSystemScopeLocationViaIsNullLookup() {
        Mockito.when(runtimeConfigService.isEnabled()).thenReturn(true);
        Mockito.when(locationRepository.existsByMountKeyAndRelativeRootAndScopeTypeAndScopeIdIsNull(
                        "media", ".", "SYSTEM"))
                .thenReturn(true);

        assertThatThrownBy(() -> service.create(UUID.randomUUID(), new CreateStorageLocationRequest(
                "重复位置", "media", ".", "SYSTEM", null, true)))
                .isInstanceOf(BusinessException.class)
                .extracting(exception -> ((BusinessException) exception).errorCode())
                .isEqualTo(ErrorCode.CONFLICT);
        Mockito.verify(locationRepository).existsByMountKeyAndRelativeRootAndScopeTypeAndScopeIdIsNull(
                "media", ".", "SYSTEM");
        Mockito.verify(locationRepository, Mockito.never())
                .existsByMountKeyAndRelativeRootAndScopeTypeAndScopeId(Mockito.any(), Mockito.any(),
                        Mockito.any(), Mockito.any());
    }

    @Test
    void createRejectsDuplicateUserScopeLocationViaEqualityLookup() {
        Mockito.when(runtimeConfigService.isEnabled()).thenReturn(true);
        UUID scopeId = UUID.randomUUID();
        Mockito.when(locationRepository.existsByMountKeyAndRelativeRootAndScopeTypeAndScopeId(
                        "media", "Movies", "USER", scopeId))
                .thenReturn(true);

        assertThatThrownBy(() -> service.create(UUID.randomUUID(), new CreateStorageLocationRequest(
                "重复位置", "media", "Movies", "USER", scopeId, true)))
                .isInstanceOf(BusinessException.class)
                .extracting(exception -> ((BusinessException) exception).errorCode())
                .isEqualTo(ErrorCode.CONFLICT);
        Mockito.verify(locationRepository).existsByMountKeyAndRelativeRootAndScopeTypeAndScopeId(
                "media", "Movies", "USER", scopeId);
        Mockito.verify(locationRepository, Mockito.never())
                .existsByMountKeyAndRelativeRootAndScopeTypeAndScopeIdIsNull(Mockito.any(), Mockito.any(),
                        Mockito.any());
    }

    @Test
    void findOrCreateSystemLocationReusesExistingEnabledLocation() {
        Mockito.when(runtimeConfigService.isEnabled()).thenReturn(true);
        StorageLocation existing = systemLocation("media", ".");
        Mockito.when(locationRepository.findFirstByMountKeyAndRelativeRootAndScopeTypeAndScopeIdIsNull(
                "media", ".", "SYSTEM")).thenReturn(Optional.of(existing));

        var resolution = service.findOrCreateSystemLocation(UUID.randomUUID(), "media", ".");

        assertThat(resolution.location()).isSameAs(existing);
        assertThat(resolution.created()).isFalse();
        Mockito.verifyNoInteractions(locationInserter);
    }

    @Test
    void findOrCreateSystemLocationRejectsDisabledExistingLocation() {
        Mockito.when(runtimeConfigService.isEnabled()).thenReturn(true);
        StorageLocation disabled = systemLocation("media", ".");
        disabled.setEnabled(false);
        Mockito.when(locationRepository.findFirstByMountKeyAndRelativeRootAndScopeTypeAndScopeIdIsNull(
                "media", ".", "SYSTEM")).thenReturn(Optional.of(disabled));

        assertThatThrownBy(() -> service.findOrCreateSystemLocation(UUID.randomUUID(), "media", "."))
                .isInstanceOf(BusinessException.class)
                .extracting(exception -> ((BusinessException) exception).errorCode())
                .isEqualTo(ErrorCode.DEPENDENCY_UNAVAILABLE);
        Mockito.verifyNoInteractions(locationInserter);
    }

    @Test
    void findOrCreateSystemLocationCreatesValidatedLocationWithAutoName() {
        Mockito.when(runtimeConfigService.isEnabled()).thenReturn(true);
        Mockito.when(locationRepository.findFirstByMountKeyAndRelativeRootAndScopeTypeAndScopeIdIsNull(
                "media", ".", "SYSTEM")).thenReturn(Optional.empty());
        Mockito.when(locationInserter.insert(Mockito.any(StorageLocation.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));

        var resolution = service.findOrCreateSystemLocation(UUID.randomUUID(), "media", ".");

        assertThat(resolution.created()).isTrue();
        StorageLocation created = resolution.location();
        assertThat(created.getMountKey()).isEqualTo("media");
        assertThat(created.getRelativeRoot()).isEqualTo(".");
        assertThat(created.getName()).isEqualTo("media");
        assertThat(created.getScopeType()).isEqualTo("SYSTEM");
        assertThat(created.isEnabled()).isTrue();
        Mockito.verify(pathResolver).resolveLocationRoot(created);
        Mockito.verify(locationInserter).insert(created);
    }

    @Test
    void findOrCreateSystemLocationTruncatesAutoNameByCodePoints() {
        Mockito.when(runtimeConfigService.isEnabled()).thenReturn(true);
        String longSegment = "影".repeat(200);
        Mockito.when(locationRepository.findFirstByMountKeyAndRelativeRootAndScopeTypeAndScopeIdIsNull(
                Mockito.eq("media"), Mockito.eq(longSegment), Mockito.eq("SYSTEM")))
                .thenReturn(Optional.empty());
        Mockito.when(locationInserter.insert(Mockito.any(StorageLocation.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));

        var resolution = service.findOrCreateSystemLocation(UUID.randomUUID(), "media", longSegment);

        String name = resolution.location().getName();
        assertThat(name.codePointCount(0, name.length())).isEqualTo(160);
        assertThat(name).startsWith("media/");
        assertThat(name.chars().noneMatch(value -> Character.isSurrogate((char) value))).isTrue();
    }

    @Test
    void findOrCreateSystemLocationRefetchesAfterConcurrentUniqueConflict() {
        Mockito.when(runtimeConfigService.isEnabled()).thenReturn(true);
        StorageLocation winner = systemLocation("media", ".");
        Mockito.when(locationRepository.findFirstByMountKeyAndRelativeRootAndScopeTypeAndScopeIdIsNull(
                "media", ".", "SYSTEM"))
                .thenReturn(Optional.empty())
                .thenReturn(Optional.of(winner));
        Mockito.when(locationInserter.insert(Mockito.any(StorageLocation.class)))
                .thenThrow(new org.springframework.dao.DataIntegrityViolationException("唯一键冲突"));

        var resolution = service.findOrCreateSystemLocation(UUID.randomUUID(), "media", ".");

        assertThat(resolution.location()).isSameAs(winner);
        assertThat(resolution.created()).isFalse();
    }

    @Test
    void probeReturnsAvailableForReadableLocalLocation() {
        Mockito.when(runtimeConfigService.isEnabled()).thenReturn(true);
        StorageLocation location = systemLocation("media", ".");
        Mockito.when(locationRepository.findById(location.getId())).thenReturn(Optional.of(location));

        var result = service.probe(UUID.randomUUID(), location.getId());

        assertThat(result.reachable()).isTrue();
        assertThat(result.healthStatus()).isEqualTo("AVAILABLE");
        Mockito.verify(pathResolver).resolveLocationRoot(location);
    }

    @Test
    void probeReturnsDisabledForDisabledLocation() {
        StorageLocation location = systemLocation("media", ".");
        location.setEnabled(false);
        Mockito.when(locationRepository.findById(location.getId())).thenReturn(Optional.of(location));

        var result = service.probe(UUID.randomUUID(), location.getId());

        assertThat(result.reachable()).isFalse();
        assertThat(result.healthStatus()).isEqualTo("DISABLED");
        Mockito.verifyNoInteractions(pathResolver);
    }

    @Test
    void probeReturnsUnavailableWhenLocalPathResolutionFails() {
        Mockito.when(runtimeConfigService.isEnabled()).thenReturn(true);
        StorageLocation location = systemLocation("media", ".");
        Mockito.when(locationRepository.findById(location.getId())).thenReturn(Optional.of(location));
        Mockito.doThrow(new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "不可用"))
                .when(pathResolver).resolveLocationRoot(location);

        var result = service.probe(UUID.randomUUID(), location.getId());

        assertThat(result.reachable()).isFalse();
        assertThat(result.healthStatus()).isEqualTo("UNAVAILABLE");
    }

    private StorageLocation systemLocation(String mountKey, String relativeRoot) {
        StorageLocation location = new StorageLocation();
        location.setId(UUID.randomUUID());
        location.setName(mountKey);
        location.setProviderType("LOCAL_FILESYSTEM");
        location.setManagementMode("READ_ONLY");
        location.setMountKey(mountKey);
        location.setRelativeRoot(relativeRoot);
        location.setScopeType("SYSTEM");
        location.setEnabled(true);
        return location;
    }
}
