-- 阅读器 TTS 渠道独立开关（允许同时开放本地 AI 侧车、微软 Azure、OpenAI 兼容接口，由读者在阅读器内按需选用）。
INSERT INTO omni.config_entries (config_key, config_value, value_type, category, description, is_sensitive, updated_at)
VALUES
    ('reader.tts.sidecar.enabled',
     CASE
         WHEN EXISTS (
             SELECT 1 FROM omni.config_entries
             WHERE config_key = 'reader.tts.provider'
               AND LOWER(TRIM(config_value)) = 'sidecar'
         ) THEN 'true'
         ELSE 'false'
     END,
     'BOOLEAN', 'reader',
     '是否开放本地 AI 侧车（离线 Matcha / Kokoro）语音朗读渠道', false, NOW()),
    ('reader.tts.azure.enabled',
     CASE
         WHEN EXISTS (
             SELECT 1 FROM omni.config_entries
             WHERE config_key = 'reader.tts.provider'
               AND LOWER(TRIM(config_value)) = 'azure'
         ) THEN 'true'
         ELSE 'false'
     END,
     'BOOLEAN', 'reader',
     '是否开放微软 Azure Speech 神经语音朗读渠道（官方 F0 免费层每月 50 万字符免费）', false, NOW())
ON CONFLICT (config_key) DO NOTHING;
