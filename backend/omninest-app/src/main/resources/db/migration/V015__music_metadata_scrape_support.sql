-- 音乐多源元数据刮削（iTunes Search + MusicBrainz/CAA）与 LRCLIB 同步歌词运行时配置项（热更新）。
INSERT INTO omni.config_entries (
    config_key,
    config_value,
    value_type,
    category,
    refresh_scope,
    description,
    is_sensitive
) VALUES
    ('music.scrape.proxy-url', '', 'STRING', 'music', 'HOT', '音乐刮削出站代理，如 http://127.0.0.1:7897（留空直连，覆盖 iTunes / MusicBrainz / CAA / LRCLIB）', false),
    ('music.itunes.enabled', 'true', 'BOOLEAN', 'music', 'HOT', '是否启用 iTunes Search API 作为主力音乐元数据与高清封面源（零 Key）', false),
    ('music.itunes.url', 'https://itunes.apple.com', 'STRING', 'music', 'HOT', 'iTunes Search API 基础地址', false),
    ('music.itunes.country', 'AUTO', 'STRING', 'music', 'HOT', 'iTunes 曲库地区（AUTO 按语种自动切换 CN/US，也可填 CN/US/JP/HK/TW 等）', false),
    ('music.lrclib.enabled', 'true', 'BOOLEAN', 'music', 'HOT', '是否启用 LRCLIB 免费同步歌词源', false),
    ('music.lrclib.url', 'https://lrclib.net/api', 'STRING', 'music', 'HOT', 'LRCLIB API 基础地址', false),
    ('music.lrclib.auto-fetch', 'true', 'BOOLEAN', 'music', 'HOT', '整库批量刮削时是否自动通过 LRCLIB 补齐缺失的同步歌词', false)
ON CONFLICT (config_key) DO NOTHING;
