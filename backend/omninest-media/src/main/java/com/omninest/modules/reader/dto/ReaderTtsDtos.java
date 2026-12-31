package com.omninest.modules.reader.dto;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.List;

/**
 * 阅读器多源神经语音（本地 AI 侧车 / 微软 Azure Speech / OpenAI 兼容）代理相关请求与响应模型。
 *
 * @author OmniNest
 */
public final class ReaderTtsDtos {

    private ReaderTtsDtos() {
    }

    /**
     * 单个可选神经语音音色元数据（供阅读器内音色选择器与配置中心展示）。
     *
     * @param id 音色编码（例如 {@code zf_xiaoxiao}、{@code zh-CN-XiaoxiaoNeural}）
     * @param label 友好展示名（例如 {@code 晓晓}）
     * @param language 语言标签（例如 {@code zh-CN}、{@code en-US}）
     * @param style 风格/声线描述（例如 {@code 温和叙事 · 女声}）
     */
    public record ReaderTtsVoiceOptionDto(
            String id,
            String label,
            String language,
            String style
    ) {
    }

    /**
     * 单个已由管理员配置并开放给读者的神经语音渠道描述。
     *
     * @param id 渠道编码（{@code sidecar} / {@code azure} / {@code openai}）
     * @param label 友好展示名（例如 {@code 本地离线}、{@code 微软 Azure}、{@code OpenAI 兼容}）
     * @param model 当前渠道模型标识
     * @param defaultVoice 当前渠道默认音色编码
     * @param voices 当前渠道可选音色清单
     */
    public record ReaderTtsProviderOptionDto(
            String id,
            String label,
            String model,
            String defaultVoice,
            List<ReaderTtsVoiceOptionDto> voices
    ) {
        public ReaderTtsProviderOptionDto {
            voices = voices == null ? List.of() : List.copyOf(voices);
        }
    }

    /**
     * 面向普通阅读客户端的 TTS 能力状态（严禁回传密钥或内部地址）。
     *
     * @param neuralEnabled 是否至少存在一个已启用且就绪的神经语音渠道
     * @param provider 默认推荐渠道标识（{@code sidecar} / {@code azure} / {@code openai} / {@code system}）
     * @param model 默认推荐渠道的模型名
     * @param defaultVoice 默认推荐渠道的默认音色名
     * @param voices 默认推荐渠道的精选音色清单（兼容旧客户端）
     * @param providers 全部已启用且配置就绪的神经语音渠道清单（供读者在阅读器内自由选用）
     */
    public record ReaderTtsConfigStatusDto(
            boolean neuralEnabled,
            String provider,
            String model,
            String defaultVoice,
            List<ReaderTtsVoiceOptionDto> voices,
            List<ReaderTtsProviderOptionDto> providers
    ) {
        public ReaderTtsConfigStatusDto {
            voices = voices == null ? List.of() : List.copyOf(voices);
            providers = providers == null ? List.of() : List.copyOf(providers);
        }
    }

    /**
     * 单句语音合成请求。
     *
     * @param text 待合成语句纯文本（单次上限 1200 字，规避上游超时与内存放大）
     * @param speed 播放语速（0.5 - 2.0，默认 1.0）
     * @param voice 可选音色覆盖（缺省使用对应渠道默认音色）
     * @param provider 可选指定渠道（{@code sidecar} / {@code azure} / {@code openai}；留空走服务端默认渠道）
     */
    public record ReaderTtsSynthesizeRequest(
            @NotBlank(message = "待朗读文本不能为空")
            @Size(max = 1200, message = "单次语音合成文本不能超过 1200 字符")
            String text,
            @DecimalMin(value = "0.5", message = "语速不能低于 0.5x")
            @DecimalMax(value = "2.0", message = "语速不能高于 2.0x")
            Double speed,
            @Size(max = 128, message = "音色名称长度不能超过 128 字符")
            String voice,
            @Size(max = 32, message = "渠道标识长度不能超过 32 字符")
            String provider
    ) {
        public ReaderTtsSynthesizeRequest(String text, Double speed, String voice) {
            this(text, speed, voice, null);
        }
    }

    /**
     * 管理员配置中心试听测试请求（允许传入尚未保存的草稿参数对任意提供方做即时连通验证）。
     *
     * @param provider 可选草稿提供方（{@code sidecar} / {@code azure} / {@code openai}；留空沿用当前配置）
     * @param text 试听文本（留空使用默认测试句）
     * @param baseUrl OpenAI 兼容模式草稿服务地址（留空使用已保存配置）
     * @param azureRegion Azure 模式草稿区域编码（如 {@code eastasia}）
     * @param apiKey 草稿密钥（留空且未改目标地址时沿用已保存密钥）
     * @param model OpenAI 兼容模式草稿模型名
     * @param voice 草稿音色名
     * @param speed 试听语速
     */
    public record ReaderTtsTestRequest(
            @Size(max = 32, message = "提供方标识长度不能超过 32 字符")
            String provider,
            @Size(max = 300, message = "试听文本不能超过 300 字符")
            String text,
            @Size(max = 512, message = "服务地址长度不能超过 512 字符")
            String baseUrl,
            @Size(max = 64, message = "区域编码长度不能超过 64 字符")
            String azureRegion,
            @Size(max = 512, message = "密钥长度不能超过 512 字符")
            String apiKey,
            @Size(max = 128, message = "模型名称长度不能超过 128 字符")
            String model,
            @Size(max = 128, message = "音色名称长度不能超过 128 字符")
            String voice,
            @DecimalMin(value = "0.5", message = "语速不能低于 0.5x")
            @DecimalMax(value = "2.0", message = "语速不能高于 2.0x")
            Double speed
    ) {
    }
}
