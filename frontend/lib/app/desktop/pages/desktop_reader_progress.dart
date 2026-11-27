/// 桌面阅读模块统一的进度归一化工具。
///
/// 领域模型与后端 API 约定 `progressPercent` 取值为 `0.0..1.0`；
/// 此处统一换算为 `0.0..100.0` 百分比供筛选、展示与进度条消费，
/// 若遇到大于 `1.0` 的旧测试桩或历史数值则直接钳制在 `0..100`。
double normalizeReaderProgressPercent(double? raw) {
  if (raw == null || raw.isNaN || raw <= 0) {
    return 0;
  }
  final percent = raw <= 1.0 ? raw * 100.0 : raw;
  return percent.clamp(0.0, 100.0).toDouble();
}

/// 将阅读进度换算为 `0.0..1.0` 比例，供 `LinearProgressIndicator` 与 `DesktopProgress` 使用。
double normalizeReaderProgressFraction(double? raw) {
  return (normalizeReaderProgressPercent(raw) / 100.0).clamp(0.0, 1.0);
}
