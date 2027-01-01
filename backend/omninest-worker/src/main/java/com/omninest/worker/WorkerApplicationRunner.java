package com.omninest.worker;

import com.omninest.worker.runtime.WorkerRuntimeReporter;
import lombok.RequiredArgsConstructor;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * 在 Worker 角色启动完成后记录运行状态。
 *
 * @author OmniNest
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(prefix = "omninest.runtime", name = "role", havingValue = "worker")
public class WorkerApplicationRunner implements ApplicationRunner {
    private static final Logger log = LoggerFactory.getLogger(WorkerApplicationRunner.class);

    private final WorkerRuntimeReporter runtimeReporter;

    @Override
    public void run(ApplicationArguments args) {
        try {
            runtimeReporter.publish();
        } catch (RuntimeException exception) {
            // 启动阶段单次状态上报失败不应阻断 Worker 进程启动，后续定时心跳会继续重试上报。
            log.warn("Worker 启动初始运行状态上报失败，将由定时心跳重试: errorType={}",
                    exception.getClass().getSimpleName(), exception);
        }
        log.info("OmniNest worker role started");
    }
}
