package com.omninest.common.ai;

/**
 * 本地 AI 侧车离线语音合成网关端口。
 *
 * <p>复用现有 {@code vision-sidecar} 容器的 HMAC-v3 双向防重放鉴权、懒加载与空闲内存回收机制，
 * 为阅读模块提供零新增容器、闲置零常驻内存的离线神经语音合成能力。</p>
 *
 * @author OmniNest
 */
public interface SpeechSynthesisGateway {

    /**
     * 侧车返回的离线合成音频载荷。
     *
     * @param bytes WAV 音频字节
     * @param contentType 媒体类型（如 {@code audio/wav}）
     */
    record SynthesizedSpeech(byte[] bytes, String contentType) {
    }

    /**
     * 调用本地 AI 侧车执行单句离线神经语音合成。
     *
     * @param text 待合成纯文本
     * @param voice 说话人标识（如 {@code zf_xiaoxiao}）
     * @param speed 语速倍率（0.5 - 2.0）
     * @param endpoint 侧车基础地址
     * @param timeoutSeconds 请求超时秒数
     * @return WAV 音频载荷
     */
    SynthesizedSpeech synthesizeSpeech(
            String text,
            String voice,
            double speed,
            String endpoint,
            int timeoutSeconds
    );
}
