package com.omninest.modules.file.repository;

/**
 * 重复文件分组聚合投影。
 *
 * @author OmniNest
 */
public interface DuplicateGroupProjection {

    String getSha256();

    long getFileCount();

    long getSingleFileBytes();

    long getReclaimableBytes();
}
