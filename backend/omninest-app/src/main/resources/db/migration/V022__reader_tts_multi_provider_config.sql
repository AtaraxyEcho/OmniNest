-- 阅读器多提供方神经语音配置（支持系统语音 / 本地 AI 侧车离线 Kokoro / 微软 Azure Speech / 自定义 OpenAI 兼容）。
INSERT INTO omni.config_entries (config_key, config_value, value_type, category, description, is_sensitive, updated_at)
VALUES
    ('reader.tts.provider', 'system', 'STRING', 'reader',
     '阅读器语音朗读提供方（system=设备系统语音, sidecar=本地AI侧车离线Kokoro, azure=微软Azure Speech, openai=自定义OpenAI兼容接口）',
     false, NOW()),
    ('reader.tts.sidecar.voice', 'zf_xiaoxiao', 'STRING', 'reader',
     '本地 AI 侧车（Kokoro-int8）默认发音人音色', false, NOW()),
    ('reader.tts.azure.region', 'eastasia', 'STRING', 'reader',
     '微软 Azure Speech 服务区域编码（例如 eastasia、southeastasia、eastus）', false, NOW()),
    ('reader.tts.azure.api-key', '', 'STRING', 'reader',
     '微软 Azure Speech 订阅密钥（免费层 F0 每月 50 万字符免费）', true, NOW()),
    ('reader.tts.azure.voice', 'zh-CN-XiaoxiaoNeural', 'STRING', 'reader',
     '微软 Azure Speech 默认发音人音色（例如 zh-CN-XiaoxiaoNeural、zh-CN-YunxiNeural）', false, NOW())
ON CONFLICT (config_key) DO NOTHING;
