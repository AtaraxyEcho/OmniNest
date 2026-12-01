package com.omninest.modules.file.repository;

import java.time.Instant;
import java.util.UUID;

/**
 * 重复文件组内单文件节点投影。
 *
 * @author OmniNest
 */
public interface DuplicateFileNodeProjection {

    UUID getId();

    UUID getParentId();

    String getName();

    String getNormalizedPath();

    String getMimeType();

    long getSizeBytes();

    Instant getCreatedAt();

    Instant getUpdatedAt();

    String getSha256();
}
