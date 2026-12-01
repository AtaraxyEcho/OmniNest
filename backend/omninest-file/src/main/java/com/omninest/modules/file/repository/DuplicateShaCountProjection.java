package com.omninest.modules.file.repository;

/**
 * 按 SHA-256 统计活跃个人文件数量的投影。
 *
 * @author OmniNest
 */
public interface DuplicateShaCountProjection {

    String getSha256();

    long getTotalCount();
}
