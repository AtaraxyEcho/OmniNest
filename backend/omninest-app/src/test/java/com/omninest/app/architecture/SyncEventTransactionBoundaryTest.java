package com.omninest.app.architecture;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Stream;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * 同步事件事务边界棘轮测试。
 *
 * <p>{@code SyncEventRecorder} 要求 {@code Propagation.MANDATORY}：
 * 严禁在 {@code TransactionSynchronization.afterCommit()} 回调中裸调
 * {@code syncEventService.invalidate(...)} / {@code syncEventRecorder.record(...)}，
 * 否则主事务已提交后会抛出 {@code IllegalTransactionStateException} 并被静默吞掉。</p>
 */
class SyncEventTransactionBoundaryTest {

    private static final Pattern AFTER_COMMIT_BLOCK =
            Pattern.compile("public\\s+void\\s+afterCommit\\s*\\(\\s*\\)\\s*\\{");

    private static final Pattern SYNC_EVENT_CALL =
            Pattern.compile("\\b(syncEventService|mediaSyncEventService|syncEventRecorder)\\.(invalidate|record|recordAll)\\s*\\(");

    @Test
    @DisplayName("afterCommit 回调内不得裸调需要 MANDATORY 事务的同步事件写入")
    void syncEventRecordingMustNotRunBareInsideAfterCommit() throws IOException {
        List<String> violations = new ArrayList<>();
        for (Path file : mainJavaFiles()) {
            String content = Files.readString(file);
            if (!content.contains("afterCommit") || !SYNC_EVENT_CALL.matcher(content).find()) {
                continue;
            }
            Matcher matcher = AFTER_COMMIT_BLOCK.matcher(content);
            while (matcher.find()) {
                String block = extractBraceBlock(content, matcher.end() - 1);
                if (SYNC_EVENT_CALL.matcher(block).find()
                        && !block.contains("transactionTemplate.execute")) {
                    violations.add(relative(file));
                }
            }
        }
        assertThat(violations)
                .as("afterCommit 回调执行时外层事务已结束，直接调用 MANDATORY 同步事件会抛 IllegalTransactionStateException；"
                        + "应改在主事务内调用或显式包裹 transactionTemplate.execute*")
                .isEmpty();
    }

    private static String extractBraceBlock(String source, int openBraceIndex) {
        int depth = 0;
        for (int index = openBraceIndex; index < source.length(); index++) {
            char current = source.charAt(index);
            if (current == '{') {
                depth++;
            } else if (current == '}') {
                depth--;
                if (depth == 0) {
                    return source.substring(openBraceIndex, index + 1);
                }
            }
        }
        return source.substring(openBraceIndex);
    }

    private static List<Path> mainJavaFiles() throws IOException {
        Path root = backendRoot();
        List<Path> files = new ArrayList<>();
        try (Stream<Path> stream = Files.walk(root)) {
            stream.filter(Files::isRegularFile)
                    .filter(path -> path.toString().endsWith(".java"))
                    .filter(path -> path.toString().replace('\\', '/').contains("/src/main/java/"))
                    .forEach(files::add);
        }
        return files;
    }

    private static Path backendRoot() {
        Path candidate = Path.of("").toAbsolutePath();
        if (Files.exists(candidate.resolve("pom.xml"))
                && Files.isDirectory(candidate.resolve("omninest-app"))) {
            return candidate;
        }
        if (Files.exists(candidate.resolve("backend/pom.xml"))) {
            return candidate.resolve("backend");
        }
        if (candidate.getParent() != null
                && Files.exists(candidate.getParent().resolve("pom.xml"))
                && Files.isDirectory(candidate.getParent().resolve("omninest-app"))) {
            return candidate.getParent();
        }
        throw new IllegalStateException("无法定位 backend 根目录: " + candidate);
    }

    private static String relative(Path file) {
        return backendRoot().relativize(file).toString().replace('\\', '/');
    }
}
