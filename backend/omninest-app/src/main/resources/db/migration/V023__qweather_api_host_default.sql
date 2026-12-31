-- 和风天气已下线公共域名 devapi.qweather.com，改由控制台分配专属 API Host。
-- 清空仍停留在历史默认值的配置项并更新说明，保留管理员已填写的自定义 API Host。
UPDATE omni.config_entries
SET config_value = '',
    description = '和风天气专属 API Host（在和风天气控制台查看，例如 https://xxxx.qweatherapi.com）',
    updated_at = NOW()
WHERE config_key = 'weather.qweather.url'
  AND config_value = 'https://devapi.qweather.com';

UPDATE omni.config_entries
SET description = '和风天气专属 API Host（在和风天气控制台查看，例如 https://xxxx.qweatherapi.com）',
    updated_at = NOW()
WHERE config_key = 'weather.qweather.url'
  AND config_value <> 'https://devapi.qweather.com';
