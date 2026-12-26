package com.omninest.modules.video.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.Duration;
import java.util.List;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * ffmpeg 运行位置、协议白名单与 WebP 编码器能力探测测试。
 *
 * @author OmniNest
 */
class VideoFfmpegRuntimeTest {

    private final VideoProcessExecutor processExecutor = mock(VideoProcessExecutor.class);
    private final VideoFfmpegRuntime runtime = new VideoFfmpegRuntime(processExecutor);

    @Test
    @DisplayName("HTTP 输入只放行网络协议，本地路径只放行文件协议")
    void protocolWhitelistDependsOnInputKind() {
        assertThat(runtime.protocolWhitelist("http://seaweedfs:8333/video.mp4"))
                .isEqualTo("http,https,tcp,tls");
        assertThat(runtime.protocolWhitelist("/mnt/local-media/movie.mkv"))
                .isEqualTo("file,crypto,data");
    }

    @Test
    @DisplayName("本地命令在 -i 之前声明协议白名单")
    void localCommandPutsWhitelistBeforeInput() {
        List<String> command = runtime.localCommand(
                "http://seaweedfs:8333/video.mp4", List.of("-c:v", "copy", "out.mp4"));

        assertThat(command).startsWith("ffmpeg", "-y", "-protocol_whitelist");
        assertThat(command.indexOf("-protocol_whitelist")).isLessThan(command.indexOf("-i"));
        assertThat(command).containsSubsequence("-i", "http://seaweedfs:8333/video.mp4", "-c:v", "copy");
    }

    @Test
    @DisplayName("仅存在 libwebp_anim 时不误判支持静态 libwebp，且两次能力查询共享单次探测缓存")
    void distinguishesStaticLibwebpFromAnimatedAndCachesSingleProbe() throws Exception {
        when(processExecutor.execute(eq(List.of("ffmpeg", "-version")), any(Duration.class)))
                .thenReturn(new VideoProcessExecutor.Result(0, "ffmpeg version 8.1.4", false, false));
        when(processExecutor.execute(eq(List.of("ffmpeg", "-hide_banner", "-encoders")), any(Duration.class)))
                .thenReturn(new VideoProcessExecutor.Result(
                        0,
                        " V....D libwebp_anim         libwebp WebP image (codec webp)\n",
                        false,
                        false
                ));

        assertThat(runtime.supportsWebp()).isFalse();
        assertThat(runtime.supportsAnimatedWebp()).isTrue();
        assertThat(runtime.supportsWebp()).isFalse();
        verify(processExecutor, times(1))
                .execute(eq(List.of("ffmpeg", "-hide_banner", "-encoders")), any(Duration.class));
    }

    @Test
    @DisplayName("同时存在 libwebp 与 libwebp_anim 时两者均返回 true")
    void detectsBothStaticAndAnimatedWebpEncoders() throws Exception {
        when(processExecutor.execute(eq(List.of("ffmpeg", "-version")), any(Duration.class)))
                .thenReturn(new VideoProcessExecutor.Result(0, "ffmpeg version 8.1.4", false, false));
        when(processExecutor.execute(eq(List.of("ffmpeg", "-hide_banner", "-encoders")), any(Duration.class)))
                .thenReturn(new VideoProcessExecutor.Result(
                        0,
                        " V....D libwebp_anim         libwebp WebP image (codec webp)\n"
                                + " V....D libwebp              libwebp WebP image (codec webp)\n",
                        false,
                        false
                ));

        assertThat(runtime.supportsWebp()).isTrue();
        assertThat(runtime.supportsAnimatedWebp()).isTrue();
        verify(processExecutor, times(1))
                .execute(eq(List.of("ffmpeg", "-hide_banner", "-encoders")), any(Duration.class));
    }

    @Test
    @DisplayName("ffmpeg 不可用时静态与动图 WebP 均快速返回 false 且不触发编码器探测")
    void returnsFalseWhenFfmpegDisabled() throws Exception {
        when(processExecutor.execute(eq(List.of("ffmpeg", "-version")), any(Duration.class)))
                .thenReturn(new VideoProcessExecutor.Result(127, "not found", false, false));

        assertThat(runtime.isDisabled()).isTrue();
        assertThat(runtime.supportsWebp()).isFalse();
        assertThat(runtime.supportsAnimatedWebp()).isFalse();
        verify(processExecutor, times(0))
                .execute(eq(List.of("ffmpeg", "-hide_banner", "-encoders")), any(Duration.class));
    }
}
