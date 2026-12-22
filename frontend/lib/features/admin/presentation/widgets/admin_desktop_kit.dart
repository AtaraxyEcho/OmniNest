import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_pager.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';

/// 管理台桌面分区的共用骨架（样例 `desktop.css` 的 `.card` / `.adm-stats` /
/// `.pager`）。各分区只写内容，卡片内距、标题阶梯与翻页条几何都在这里，
/// 避免十个分区各画一层容器后逐渐走样。
class AdminCard extends ConsumerWidget {
  const AdminCard({
    required this.title,
    required this.child,
    this.count,
    this.subtitle,
    this.action,
    this.childGap = 12,
    super.key,
  });

  final String title;

  /// 标题后的计数（样例 `Users · 12` 的灰色小字）。
  final int? count;

  /// 标题下的说明文字，样例用 `.muted` 段落。
  final String? subtitle;

  final Widget? action;
  final Widget child;

  /// 标题区与内容之间的间距；表格类内容用 14，纯文本用 12。
  final double childGap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final compact = ref.watch(
      desktopAppearanceProvider.select((appearance) => appearance.compact),
    );
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final radius = BorderRadius.circular(DesktopMetrics.radiusCard);
    final card = Container(
      decoration: skin.cardDecorationFor(
        solid: solidSurface,
        backdropActive: backdropActive,
        borderRadius: radius,
      ),
      child: DesktopSurfaceContext(
        onCardSurface: true,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Padding(
            // 样例 `.card { padding: 22px 24px }`；紧凑密度同步收紧。
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 18 : 24,
              vertical: compact ? 16 : 22,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: title,
                          style: DesktopType.cardTitle(skin.text),
                          children: [
                            if (count != null)
                              TextSpan(
                                text: ' · $count',
                                style: DesktopType.caption(skin.text3),
                              ),
                          ],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (action != null) ...[const SizedBox(width: 12), action!],
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(subtitle!, style: DesktopType.body(skin.text2)),
                ],
                SizedBox(height: childGap),
                child,
              ],
            ),
          ),
        ),
      ),
    );
    return backdropActive && !solidSurface
        ? DesktopGlassSurface(
          borderRadius: radius,
          blur: 22,
          saturation: skin.isDark ? 1.3 : 1.36,
          child: card,
        )
        : card;
  }
}

/// 指标卡：眉标 + 衬线数值 + 提示（样例 `.adm-stats .card`）。
class AdminStatCard extends ConsumerWidget {
  const AdminStatCard({
    required this.label,
    required this.value,
    required this.hint,
    this.valueColor,
    this.footer,
    super.key,
  });

  final String label;
  final String value;
  final String hint;
  final Color? valueColor;
  final Widget? footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final compact = ref.watch(
      desktopAppearanceProvider.select((appearance) => appearance.compact),
    );
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final radius = BorderRadius.circular(DesktopMetrics.radiusCard);
    final card = Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 16 : 20,
        compact ? 14 : 18,
        compact ? 16 : 20,
        compact ? 14 : 18,
      ),
      decoration: skin.cardDecorationFor(
        solid: solidSurface,
        backdropActive: backdropActive,
        borderRadius: radius,
      ),
      child: DesktopSurfaceContext(
        onCardSurface: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: DesktopType.eyebrow(skin.isDark ? skin.text3 : skin.text2),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: DesktopType.adminStatValue(valueColor ?? skin.text),
            ),
            const SizedBox(height: 2),
            Text(
              hint,
              style: DesktopType.secondary(skin.text3),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (footer != null) ...[const SizedBox(height: 8), footer!],
          ],
        ),
      ),
    );
    return backdropActive && !solidSurface
        ? DesktopGlassSurface(
          borderRadius: radius,
          blur: 22,
          saturation: skin.isDark ? 1.3 : 1.36,
          child: card,
        )
        : card;
  }
}

/// 翻页条：左侧计数、右侧首/前/页码/后/末（样例 `.pager` + `.pg-b`）。
/// 结构在共享控件 [DesktopPager] 里，管理台只负责套上分隔线与间距。
class AdminPager extends StatelessWidget {
  const AdminPager({
    required this.page,
    required this.totalPages,
    required this.summary,
    required this.onPageChanged,
    this.totalItems,
    this.pageSize = 20,
    this.pageSizeOptions,
    this.onPageSizeChanged,
    super.key,
  });

  /// 从 0 开始的页码，与各控制器的 `state.page` 一致。
  final int page;
  final int totalPages;
  final String summary;
  final ValueChanged<int> onPageChanged;
  final int? totalItems;
  final int pageSize;
  final List<int>? pageSizeOptions;
  final ValueChanged<int>? onPageSizeChanged;

  @override
  Widget build(BuildContext context) {
    // 顶部发丝线、上边距与换行都在 DesktopPager 里（样例 `.pager`）。
    final resolvedSize = pageSize > 0 ? pageSize : 20;
    final resolvedTotal =
        totalItems ?? (totalPages < 1 ? 0 : totalPages * resolvedSize);
    return DesktopPager(
      page: page,
      pageSize: resolvedSize,
      totalItems: resolvedTotal,
      pageSizeOptions: pageSizeOptions ?? const [20, 50, 100],
      onPageChanged: onPageChanged,
      onPageSizeChanged: onPageSizeChanged,
    );
  }
}
