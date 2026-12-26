import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

/// 原型 `.m-sheet` / `.m-rows` 的统一动作抽屉（对齐 `kit.tsx:216-234`, `detail.css:25-49`）。
///
/// 支持：
/// - 顶部可选 `.m-hero` 媒体头与 3 列 `.m-quick` 快捷动作瓦片；
/// - `.m-rows` 分组圆角 `r20` 卡片，含 `36×36 r12` 图标芯片、副标题、激活态、禁用态与危险红字；
/// - 手机顶部 `r28` + `40×5` 拖手，平板（宽 ≥ 700 且高 ≥ 540）居中 `r32` 弹窗无拖手 + 关闭 `×`。
@immutable
class MobileActionItem {
  const MobileActionItem({
    required this.label,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.vector,
    this.trailingLabel,
    this.showChevron = false,
    this.destructive = false,
    this.active = false,
    this.enabled = true,
    this.group = 0,
  }) : assert(icon == null || vector == null, '图标二选一：IconData 或 OmniIconsData');

  final String label;
  final String? subtitle;
  final VoidCallback onTap;
  final IconData? icon;
  final OmniIconsData? vector;
  final String? trailingLabel;
  final bool showChevron;

  /// 危险动作：文案与图标芯片取错误色。
  final bool destructive;

  /// 当前激活/选中项（如排序当前项或已收藏）。
  final bool active;

  /// 是否可交互；禁用时压低透明度且不响应点击。
  final bool enabled;

  /// 分组编号：不同编号自动拆成独立 `.m-rows` 圆角 `r20` 卡片。
  final int group;
}

/// 抽屉顶部 3 列 `.m-quick` 快捷瓦片。
@immutable
class MobileActionQuickTile {
  const MobileActionQuickTile({
    required this.label,
    required this.onTap,
    this.icon,
    this.vector,
    this.active = false,
    this.activeColor,
    this.destructive = false,
    this.enabled = true,
  }) : assert(icon == null || vector == null, '图标二选一：IconData 或 OmniIconsData');

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final OmniIconsData? vector;
  final bool active;
  final Color? activeColor;
  final bool destructive;
  final bool enabled;
}

/// 弹出统一动作抽屉（对齐原型 `ActionSheet` `.sheet-head` + `.m-hero` + `.m-quick` + `.m-rows`）。
/// 返回被点列表项的索引（从 0 开始），取消或点击快捷瓦片返回 null。
Future<int?> showMobileActionSheet(
  BuildContext context, {
  String? title,
  String? subtitle,
  String? eyebrow,
  Widget? hero,
  List<MobileActionQuickTile> quickTiles = const [],
  required List<MobileActionItem> actions,
}) async {
  if (actions.isEmpty && quickTiles.isEmpty) return null;
  final ambience = MobileSheetAmbience.capture(context);
  final env = context.env;
  final solidSurface = LowPerfScope.isSolidSurface(context);
  final sheetBg =
      solidSurface
          ? env.sheetSolid
          : (env.brightness == Brightness.light
              ? MobileSurfaceTokens.g3SheetLight
              : MobileSurfaceTokens.g3SheetDark);
  return showMobileModalSheet<int>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final isTablet = isMobileTabletModal(sheetContext);
      final sheetRadius = mobileSheetBorderRadius(sheetContext);
      // 始终使用宿主捕获的 env（避免 rootNavigator 未包 ambience 前读回暗色基准导致浅色变灰板）。
      final cardBg = solidSurface ? env.surfaceRaised : env.surfaceTint;

      // 按 group 拆分动作分组；危险项若未显式分组且存在普通项则自动独立成底组，贴合原型视觉节奏。
      final grouped = <List<({int index, MobileActionItem item})>>[];
      if (actions.isNotEmpty) {
        final hasExplicitGroups = actions.any((a) => a.group != 0);
        if (hasExplicitGroups) {
          final map = <int, List<({int index, MobileActionItem item})>>{};
          for (var i = 0; i < actions.length; i++) {
            map.putIfAbsent(actions[i].group, () => []).add((
              index: i,
              item: actions[i],
            ));
          }
          grouped.addAll(map.values);
        } else {
          final normal = <({int index, MobileActionItem item})>[];
          final danger = <({int index, MobileActionItem item})>[];
          for (var i = 0; i < actions.length; i++) {
            if (actions[i].destructive) {
              danger.add((index: i, item: actions[i]));
            } else {
              normal.add((index: i, item: actions[i]));
            }
          }
          if (normal.isNotEmpty) grouped.add(normal);
          if (danger.isNotEmpty) grouped.add(danger);
        }
      }

      return MobileSheetSemantics(
        child: ambience.wrap(
          ClipRRect(
            borderRadius: sheetRadius,
            child: MobileEnvBlur(
              sigma: solidSurface ? 0 : 28,
              saturation: 1.45,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: sheetBg,
                  borderRadius: sheetRadius,
                  border:
                      isTablet
                          ? Border.all(color: env.line13)
                          : Border(top: BorderSide(color: env.line13)),
                ),
                child: SafeArea(
                  top: false,
                  bottom: !isTablet,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(16, isTablet ? 14 : 0, 16, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const MobileSheetDragHandle(),
                        if (title != null || eyebrow != null)
                          MobileSheetTitleBar(
                            title: title ?? '',
                            eyebrow: eyebrow,
                            subtitle: hero == null ? subtitle : null,
                            padding: EdgeInsets.fromLTRB(
                              4,
                              isTablet ? 0 : 4,
                              0,
                              12,
                            ),
                            onClose: () => Navigator.of(sheetContext).pop(),
                          )
                        else if (hero != null)
                          Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: MobileGlassIconButton(
                                tooltip:
                                    MaterialLocalizations.of(
                                      sheetContext,
                                    ).closeButtonTooltip,
                                vector: OmniIcons.close,
                                iconSize: 18,
                                onPressed:
                                    () => Navigator.of(sheetContext).pop(),
                              ),
                            ),
                          ),
                        if (hero != null) ...[hero, const SizedBox(height: 14)],
                        if (quickTiles.isNotEmpty) ...[
                          Row(
                            children: [
                              for (var i = 0; i < quickTiles.length; i++) ...[
                                if (i > 0) const SizedBox(width: 8),
                                Expanded(
                                  child: _ActionQuickTileButton(
                                    tile: quickTiles[i],
                                    cardBg: cardBg,
                                    onPressed: () {
                                      Navigator.of(sheetContext).pop();
                                      quickTiles[i].onTap();
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                        for (var g = 0; g < grouped.length; g++) ...[
                          if (g > 0) const SizedBox(height: 10),
                          Container(
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: env.line09),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var r = 0; r < grouped[g].length; r++) ...[
                                  if (r > 0)
                                    Divider(
                                      height: 1,
                                      indent: 64,
                                      endIndent: 0,
                                      color: env.line09,
                                    ),
                                  _ActionSheetRow(
                                    action: grouped[g][r].item,
                                    onTap: () {
                                      Navigator.of(
                                        sheetContext,
                                      ).pop(grouped[g][r].index);
                                      grouped[g][r].item.onTap();
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _ActionQuickTileButton extends StatelessWidget {
  const _ActionQuickTileButton({
    required this.tile,
    required this.cardBg,
    required this.onPressed,
  });

  final MobileActionQuickTile tile;
  final Color cardBg;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final accent = tile.activeColor ?? env.accent;
    final fg =
        tile.destructive
            ? env.statusDanger
            : tile.active
            ? (tile.activeColor ?? env.accentInk)
            : env.ink;
    final bg =
        tile.active
            ? accent.withValues(alpha: 0.14)
            : tile.destructive
            ? env.statusDanger.withValues(alpha: 0.10)
            : cardBg;
    return Opacity(
      opacity: tile.enabled ? 1.0 : 0.45,
      alwaysIncludeSemantics: true,
      child: MobilePressable(
        semanticLabel: tile.label,
        onTap: tile.enabled ? onPressed : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color:
                  tile.active ? accent.withValues(alpha: 0.34) : env.line07,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (tile.vector != null)
                OmniIcon(
                  icon: tile.vector!,
                  size: 20,
                  filled: tile.active,
                  color: fg,
                )
              else if (tile.icon != null)
                Icon(tile.icon, size: 20, color: fg),
              const SizedBox(height: 6),
              Text(
                tile.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionSheetRow extends StatelessWidget {
  const _ActionSheetRow({required this.action, required this.onTap});

  final MobileActionItem action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final fg =
        action.destructive
            ? env.statusDanger
            : action.active
            ? env.accentInk
            : env.ink;
    final chipBg =
        action.destructive
            ? env.statusDanger.withValues(alpha: 0.14)
            : action.active
            ? env.accent.withValues(alpha: 0.22)
            : env.line09;
    return Opacity(
      opacity: action.enabled ? 1.0 : 0.42,
      alwaysIncludeSemantics: true,
      child: MobilePressable(
        semanticLabel: action.label,
        pressedScale: 0.992,
        onTap: action.enabled ? onTap : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              if (action.vector != null || action.icon != null) ...[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: chipBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child:
                      action.vector != null
                          ? OmniIcon(icon: action.vector!, size: 18, color: fg)
                          : Icon(action.icon, size: 18, color: fg),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      action.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (action.subtitle != null &&
                        action.subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        action.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: env.inkMuted,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (action.trailingLabel != null &&
                  action.trailingLabel!.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  action.trailingLabel!,
                  style: TextStyle(
                    color: action.active ? env.accentInk : env.inkMuted,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              if (action.active) ...[
                const SizedBox(width: 6),
                OmniIcon(icon: OmniIcons.check, size: 16, color: env.accentInk),
              ] else if (action.showChevron) ...[
                const SizedBox(width: 6),
                OmniIcon(
                  icon: OmniIcons.chevron,
                  size: 16,
                  color: env.inkMuted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
