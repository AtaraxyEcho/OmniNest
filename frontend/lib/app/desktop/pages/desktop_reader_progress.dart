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

/// 统一的「已读完」进度百分比阈值（0..100 口径，与桌面/移动端及后端 90% 约定对齐）。
const double kReaderCompletedPercentThreshold = 90.0;

/// 判断原始进度值是否已达到「已读完」口径。
bool isReaderProgressCompleted(double? raw) {
  return normalizeReaderProgressPercent(raw) >=
      kReaderCompletedPercentThreshold;
}

/// 将阅读进度换算为 `0.0..1.0` 比例，供 `LinearProgressIndicator` 与 `DesktopProgress` 使用。
double normalizeReaderProgressFraction(double? raw) {
  return (normalizeReaderProgressPercent(raw) / 100.0).clamp(0.0, 1.0);
}
