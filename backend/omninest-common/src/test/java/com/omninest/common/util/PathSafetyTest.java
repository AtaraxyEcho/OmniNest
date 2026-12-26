package com.omninest.common.util;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

class PathSafetyTest {

    @TempDir
    Path tempDir;

    @Test
    void normalizesPathUnderBaseDirectory() {
        Path baseDirectory = Path.of("target", "path-safety").toAbsolutePath().normalize();

        Path resolved = PathSafety.normalizeUnderBase(baseDirectory, "users/alice/file.txt");

        assertThat(resolved).isEqualTo(baseDirectory.resolve("users/alice/file.txt").normalize());
    }

    @Test
    void rejectsPathTraversalOutsideBaseDirectory() {
        Path baseDirectory = Path.of("target", "path-safety").toAbsolutePath().normalize();

        assertThatThrownBy(() -> PathSafety.normalizeUnderBase(baseDirectory, "../etc/passwd"))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("escapes base");
    }

    @Test
    void rejectsSymbolicLinkEscapingBaseDirectory() throws IOException {
        Path base = Files.createDirectories(tempDir.resolve("base"));
        Path outside = Files.createDirectories(tempDir.resolve("outside"));
        Path link = base.resolve("escape");
        try {
            Files.createSymbolicLink(link, outside);
        } catch (IOException | UnsupportedOperationException exception) {
            Assumptions.assumeTrue(false, "当前环境无创建符号链接权限，跳过符号链接逃逸校验");
        }

        assertThatThrownBy(() -> PathSafety.normalizeUnderBase(base, "escape/secret.txt"))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("symbolic link");
    }
}
