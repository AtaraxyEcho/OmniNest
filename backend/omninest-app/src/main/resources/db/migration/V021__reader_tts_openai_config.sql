-- 阅读器 OpenAI 兼容神经语音（TTS）代理运行时配置项（默认关闭，未配置时客户端自动回退系统 TTS）。
INSERT INTO omni.config_entries (
    config_key,
    config_value,
    value_type,
    category,
    refresh_scope,
    description,
    is_sensitive
) VALUES
    ('reader.tts.openai.enabled', 'false', 'BOOLEAN', 'reader', 'HOT', '是否启用 OpenAI 兼容神经语音 TTS 代理（支持自托管 Kokoro/Edge-TTS/CosyVoice 容器或云端 API）', false),
    ('reader.tts.openai.base-url', '', 'STRING', 'reader', 'HOT', 'OpenAI 兼容 TTS 服务基础地址（例如 http://127.0.0.1:8880 或 https://api.openai.com）', false),
    ('reader.tts.openai.api-key', '', 'STRING', 'reader', 'HOT', 'OpenAI 兼容 TTS 鉴权密钥（可选，自托管无鉴权容器可留空）', true),
    ('reader.tts.openai.model', 'tts-1', 'STRING', 'reader', 'HOT', '语音合成模型名称（例如 kokoro、tts-1、gpt-4o-mini-tts）', false),
    ('reader.tts.openai.voice', 'zh-CN-XiaoxiaoNeural', 'STRING', 'reader', 'HOT', '默认发音人音色名称（例如 zf_xiaoxiao、zh-CN-XiaoxiaoNeural、alloy）', false)
ON CONFLICT (config_key) DO NOTHING;
