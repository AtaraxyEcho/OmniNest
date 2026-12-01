import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';

/// 移动端紧凑密度开关（单一事实来源：`desktopAppearanceProvider.compact`）。
final mobileCompactModeProvider = Provider<bool>(
  (ref) =>
      ref.watch(desktopAppearanceProvider.select((value) => value.compact)),
);

/// 移动端间距与行高密度令牌。
///
/// 默认标准态（`compact == false`）与历史布局像素完全一致，保证既有黄金图与
/// 单测零漂移；开启紧凑模式后适度收紧卡片内边距、列表行距与区块间距。
@immutable
class MobileDensityMetrics {
  const MobileDensityMetrics({
    required this.compact,
    required this.cardPadding,
    required this.listRowGap,
    required this.sectionGap,
    required this.rowMinHeight,
    required this.rowVerticalPadding,
    required this.rowTitleDetailGap,
    required this.rowHorizontalGap,
  });

  /// 标准密度（`compact == false`，100% 保持原布局像素值）。
  static const MobileDensityMetrics standard = MobileDensityMetrics(
    compact: false,
    cardPadding: 16,
    listRowGap: 12,
    sectionGap: 20,
    rowMinHeight: 69,
    rowVerticalPadding: 6,
    rowTitleDetailGap: 3,
    rowHorizontalGap: 10,
  );

  /// 紧凑密度（`compact == true`）。
  static const MobileDensityMetrics compactMetrics = MobileDensityMetrics(
    compact: true,
    cardPadding: 12,
    listRowGap: 8,
    sectionGap: 14,
    rowMinHeight: 56,
    rowVerticalPadding: 4,
    rowTitleDetailGap: 2,
    rowHorizontalGap: 8,
  );

  final bool compact;

  /// 卡片内边距（16 -> 12）。
  final double cardPadding;

  /// 列表行距 / 控件间距（12 -> 8）。
  final double listRowGap;

  /// 区块间距（20 -> 14）。
  final double sectionGap;

  /// 通用功能列表行最小高度（69 -> 56）。
  final double rowMinHeight;

  /// 通用功能列表行上下内边距（6 -> 4）。
  final double rowVerticalPadding;

  /// 列表行标题与明细间距（3 -> 2）。
  final double rowTitleDetailGap;

  /// 列表行图标与内容水平间距（10 -> 8）。
  final double rowHorizontalGap;

  /// 按紧凑标记解析密度令牌。
  static MobileDensityMetrics resolve({required bool compact}) {
    return compact ? compactMetrics : standard;
  }

  /// 在已有 `WidgetRef` 场景下响应式订阅密度令牌。
  static MobileDensityMetrics watch(WidgetRef ref) {
    return resolve(compact: ref.watch(mobileCompactModeProvider));
  }

  /// 从最近的 [ProviderScope] 读取当前密度令牌；孤立测试未包裹容器时回落标准态。
  static MobileDensityMetrics of(BuildContext context) {
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      return resolve(compact: container.read(mobileCompactModeProvider));
    } on Object {
      return standard;
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MobileDensityMetrics &&
          compact == other.compact &&
          cardPadding == other.cardPadding &&
          listRowGap == other.listRowGap &&
          sectionGap == other.sectionGap &&
          rowMinHeight == other.rowMinHeight &&
          rowVerticalPadding == other.rowVerticalPadding &&
          rowTitleDetailGap == other.rowTitleDetailGap &&
          rowHorizontalGap == other.rowHorizontalGap;

  @override
  int get hashCode => Object.hash(
    compact,
    cardPadding,
    listRowGap,
    sectionGap,
    rowMinHeight,
    rowVerticalPadding,
    rowTitleDetailGap,
    rowHorizontalGap,
  );
}

/// 响应式消费 [MobileDensityMetrics] 的轻量构建器。
///
/// 存在 [ProviderScope] 时自动订阅 [mobileCompactModeProvider] 随设置即时刷新；
/// 孤立单测未包裹 [ProviderScope] 时静默回落 [MobileDensityMetrics.standard]。
class MobileDensityBuilder extends StatelessWidget {
  const MobileDensityBuilder({required this.builder, super.key});

  final Widget Function(BuildContext context, MobileDensityMetrics metrics)
  builder;

  @override
  Widget build(BuildContext context) {
    try {
      ProviderScope.containerOf(context, listen: false);
      return Consumer(
        builder: (context, ref, _) {
          return builder(context, MobileDensityMetrics.watch(ref));
        },
      );
    } on Object {
      return builder(context, MobileDensityMetrics.standard);
    }
  }
}
