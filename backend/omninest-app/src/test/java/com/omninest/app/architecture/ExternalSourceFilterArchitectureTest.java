package com.omninest.app.architecture;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Pattern;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * 远程只读引用节点（{@code EXTERNAL}）隔离防退化架构测试。
 *
 * <p>凡是针对网盘目录、搜索、收藏、最近访问、去重、配额与统计过滤 {@code DERIVED} 或
 * {@code LOCAL_FILESYSTEM} 的仓储查询，必须同步排除 {@code EXTERNAL}，避免外部云端引用
 * 节点泄漏到网盘文件树、全文搜索、每日上传统计或配额对账。</p>
 *
 * @author OmniNest
 */
class ExternalSourceFilterArchitectureTest {

    private static final List<String> GUARDED_REPOSITORIES = List.of(
            "omninest-file/src/main/java/com/omninest/modules/file/repository/FileNodeRepository.java",
            "omninest-file/src/main/java/com/omninest/modules/file/repository/FileNodeFolderQueries.java",
            "omninest-file/src/main/java/com/omninest/modules/file/repository/FileNodeScanQueryRepository.java",
            "omninest-file/src/main/java/com/omninest/modules/file/repository/FileMetricsRepository.java",
            "omninest-file/src/main/java/com/omninest/modules/file/repository/FileAccessRecordRepository.java",
            "omninest-file/src/main/java/com/omninest/modules/file/repository/FileFavoriteRepository.java",
            "omninest-system/src/main/java/com/omninest/modules/user/repository/AdminAnalyticsRepository.java"
    );

    private static final Pattern STALE_TWO_VALUE_EXCLUSION = Pattern.compile(
            "not\\s+in\\s*\\(\\s*'DERIVED'\\s*,\\s*'LOCAL_FILESYSTEM'\\s*\\)",
            Pattern.CASE_INSENSITIVE
    );

    private static final Pattern DERIVED_ONLY_EXCLUSION = Pattern.compile(
            "(?:sourceType|source_type)\\s*(?:!=|<>)\\s*'DERIVED'"
    );

    @Test
    @DisplayName("网盘与统计仓储排除 DERIVED/LOCAL_FILESYSTEM 时必须同步排除 EXTERNAL")
    void fileAndAnalyticsRepositoriesMustExcludeExternalAlongsideLocalFilesystem() throws IOException {
        Path backendRoot = findBackendRoot();
        List<String> violations = new ArrayList<>();
        for (String relativePath : GUARDED_REPOSITORIES) {
            Path file = backendRoot.resolve(relativePath);
            assertThat(Files.isRegularFile(file)).as("受守卫仓储文件必须存在: " + relativePath).isTrue();
            List<String> lines = Files.readAllLines(file);
            for (int index = 0; index < lines.size(); index++) {
                String line = lines.get(index);
                if (STALE_TWO_VALUE_EXCLUSION.matcher(line).find()) {
                    violations.add(relativePath + ":" + (index + 1) + " 漏排 EXTERNAL -> " + line.trim());
                }
                if (DERIVED_ONLY_EXCLUSION.matcher(line).find()
                        && !isCurrentObjectProtectedIndexQuery(lines, index)) {
                    violations.add(relativePath + ":" + (index + 1) + " 仅排除 DERIVED 未排除 LOCAL_FILESYSTEM/EXTERNAL -> "
                            + line.trim());
                }
            }
        }
        assertThat(violations).isEmpty();
    }

    private static boolean isCurrentObjectProtectedIndexQuery(List<String> lines, int lineIndex) {
        int start = Math.max(0, lineIndex - 3);
        for (int i = start; i <= lineIndex; i++) {
            if (lines.get(i).contains("currentObjectId IS NOT NULL")) {
                return true;
            }
        }
        return false;
    }

    private static Path findBackendRoot() {
        Path current = Path.of("").toAbsolutePath().normalize();
        for (int depth = 0; depth < 5 && current != null; depth++) {
            if (Files.isDirectory(current.resolve("omninest-common"))
                    && Files.isRegularFile(current.resolve("pom.xml"))) {
                return current;
            }
            if (Files.isDirectory(current.resolve("backend/omninest-common"))) {
                return current.resolve("backend");
            }
            current = current.getParent();
        }
        throw new IllegalStateException("无法定位 backend 根目录");
    }
}
