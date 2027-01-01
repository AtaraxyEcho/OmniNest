package com.omninest.modules.reader.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * Phase C OPDS 令牌管理与语义重复治理 DTO。
 *
 * @author OmniNest
 */
public final class ReaderOpdsDtos {

    private ReaderOpdsDtos() {
    }

    public record ReaderOpdsTokenDto(
            UUID id,
            String label,
            String tokenPrefix,
            Instant lastUsedAt,
            Instant expiresAt,
            Instant createdAt
    ) {
    }

    public record ReaderOpdsOverviewDto(
            boolean enabled,
            int pageSize,
            String opdsV12Path,
            String opdsV20Path,
            List<ReaderOpdsTokenDto> tokens
    ) {
    }

    public record CreateOpdsTokenRequest(
            @NotBlank @Size(max = 120) String label,
            @Min(1) @Max(3650) Integer expiresInDays
    ) {
    }

    public record CreateOpdsTokenResponse(
            ReaderOpdsTokenDto token,
            String rawToken
    ) {
    }

    public record ReaderDuplicateCandidateDto(
            UUID itemId,
            String title,
            String authorName,
            String itemType,
            String contentKind,
            String spaceType,
            long fileSizeBytes,
            double progressPercent,
            String readingStatus,
            long annotationCount,
            long bookmarkCount,
            Instant updatedAt
    ) {
    }

    public record ReaderDuplicateGroupDto(
            String groupKey,
            String matchReason,
            String displayLabel,
            List<ReaderDuplicateCandidateDto> items
    ) {
    }

    public record ReaderDuplicateMergeRequest(
            @NotNull UUID keepItemId,
            @NotNull @Size(min = 1, max = 100) List<@NotNull UUID> removeItemIds,
            Boolean migrateAnnotationsAndBookmarks,
            Boolean deleteSourceFiles
    ) {
    }

    public record ReaderDuplicateMergeResultDto(
            UUID keepItemId,
            List<UUID> removedItemIds,
            int migratedAnnotations,
            int migratedBookmarks,
            int migratedCollections
    ) {
    }
}
