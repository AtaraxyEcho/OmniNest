import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_control_layout.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_panel_coordinator.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_desktop_top_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/platform/platform_capabilities.dart';

/// 顶栏溢出菜单动作：紧凑/中等档收纳低频操作（对齐漫画阅读器顶栏先例）；
/// 样例皮肤的 more 菜单在此基础上额外承载书签/章内搜索/书架。
enum _ReaderTopBarOverflowAction {
  tts,
  annotations,
  shortcuts,
  immersive,
  bookmark,
  search,
  bookshelf,
}

/// 阅读器顶部上下文栏，按可用宽度收起低频操作。
///
/// [sampleChrome] 为样例 ReaderFocus 皮肤（移动壳层）：透明底 + 顶部
/// 轻渐隐、玻璃圆钮返回、居中「书名 + 章节行」、右端 more 玻璃圆钮
/// 承载全部低频操作；默认 false 维持工位实底皮肤。
class ReaderViewTopBar extends StatelessWidget {
  const ReaderViewTopBar({
    required this.settings,
    required this.bookTitle,
    required this.chapterTitle,
    required this.onBack,
    required this.onSearch,
    required this.onShowShortcuts,
    required this.onAddBookmark,
    this.onToggleBookshelf,
    this.onToggleTts,
    this.onShowAnnotations,
    this.onToggleImmersive,
    this.onShowContents,
    this.onShowSettings,
    this.onSettingsChanged,
    this.isBookmarked = false,
    this.isInBookshelf = false,
    this.sampleChrome = false,
    this.desktopPrototypeChrome = false,
    this.pageModeEnabled = true,
    this.activePanel,
    this.annotationBadgeCount = 0,
    super.key,
  });

  final ReaderViewSettings settings;
  final String bookTitle;
  final String chapterTitle;
  final VoidCallback onBack;
  final VoidCallback onSearch;
  final VoidCallback onShowShortcuts;
  final VoidCallback? onAddBookmark;
  final VoidCallback? onToggleBookshelf;
  final VoidCallback? onToggleTts;
  final VoidCallback? onShowAnnotations;
  final VoidCallback? onToggleImmersive;
  final VoidCallback? onShowContents;
  final VoidCallback? onShowSettings;
  final ValueChanged<ReaderViewSettings>? onSettingsChanged;
  final bool isBookmarked;
  final bool isInBookshelf;

  /// 样例 ReaderFocus 皮肤（移动壳层玻璃 chrome）。
  final bool sampleChrome;
  final bool desktopPrototypeChrome;
  final bool pageModeEnabled;
  final ReaderPanelType? activePanel;
  final int annotationBadgeCount;

  /// 快捷键说明只对物理键盘客户端有意义；触屏客户端不提供该入口。
  bool get hasPhysicalKeyboard =>
      PlatformCapabilities.current().supportsPhysicalKeyboard;

  @override
  Widget build(BuildContext context) {
    if (sampleChrome) {
      return _ReaderSampleTopBar(bar: this);
    }
    if (desktopPrototypeChrome) {
      return ReaderDesktopTopBar(
        settings: settings,
        bookTitle: bookTitle,
        chapterTitle: chapterTitle,
        onBack: onBack,
        onSearch: onSearch,
        onShowContents: onShowContents,
        onAddBookmark: onAddBookmark,
        onToggleTts: onToggleTts,
        onShowAnnotations: onShowAnnotations,
        onShowSettings: onShowSettings,
        onSettingsChanged: onSettingsChanged,
        isBookmarked: isBookmarked,
        pageModeEnabled: pageModeEnabled,
        activePanel: activePanel,
        annotationBadgeCount: annotationBadgeCount,
      );
    }
    return ColoredBox(
      color: settings.controlSurfaceColor.withValues(alpha: 0.97),
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(1);
            final layout = ReaderControlLayout.resolve(
              viewport: Size(
                constraints.maxWidth,
                MediaQuery.sizeOf(context).height,
              ),
              fontSize: settings.fontSize,
              textScale: textScale,
            );
            final barHeight =
                (56 + ((textScale - 1) * 16).clamp(0, 16)).toDouble();
            return SizedBox(
              height: barHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: AppLocalizations.of(context).coreBack,
                      onPressed: onBack,
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        size: 21,
                        color: settings.onSurfaceColor,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(child: _buildTitle()),
                    _TopBarButton(
                      icon:
                          isBookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                      onTap: onAddBookmark,
                      settings: settings,
                      selected: isBookmarked,
                      tooltip:
                          isBookmarked
                              ? AppLocalizations.of(
                                context,
                              ).readerRemoveBookmark
                              : AppLocalizations.of(context).readerAddBookmark,
                    ),
                    _TopBarButton(
                      icon: Icons.search_rounded,
                      onTap: onSearch,
                      settings: settings,
                      tooltip: AppLocalizations.of(context).readerSearchInBook,
                    ),
                    if (layout.density == ReaderControlDensity.expanded) ...[
                      if (onToggleTts != null)
                        _TopBarButton(
                          icon: Icons.graphic_eq_rounded,
                          onTap: onToggleTts,
                          settings: settings,
                          tooltip: AppLocalizations.of(context).readerReadAloud,
                        ),
                      if (onShowAnnotations != null)
                        _TopBarButton(
                          icon: Icons.edit_note_rounded,
                          onTap: onShowAnnotations,
                          settings: settings,
                          tooltip:
                              AppLocalizations.of(context).readerAnnotations,
                        ),
                    ],
                    if (onToggleBookshelf != null)
                      _TopBarButton(
                        icon:
                            isInBookshelf
                                ? Icons.library_add_check_outlined
                                : Icons.library_add_outlined,
                        onTap: onToggleBookshelf,
                        settings: settings,
                        selected: isInBookshelf,
                        tooltip:
                            isInBookshelf
                                ? AppLocalizations.of(
                                  context,
                                ).readerRemoveFromBookshelf
                                : AppLocalizations.of(
                                  context,
                                ).readerAddToBookshelf,
                      ),
                    if (layout.density == ReaderControlDensity.expanded) ...[
                      if (hasPhysicalKeyboard)
                        _TopBarButton(
                          icon: Icons.keyboard_rounded,
                          onTap: onShowShortcuts,
                          settings: settings,
                          tooltip:
                              AppLocalizations.of(context).readerShortcutsTitle,
                        ),
                    ] else
                      PopupMenuButton<_ReaderTopBarOverflowAction>(
                        tooltip:
                            MaterialLocalizations.of(context).moreButtonTooltip,
                        color: settings.controlSurfaceColor,
                        icon: Icon(
                          Icons.more_vert_rounded,
                          color: settings.onSurfaceVariantColor,
                        ),
                        onSelected: (action) {
                          switch (action) {
                            case _ReaderTopBarOverflowAction.tts:
                              onToggleTts?.call();
                            case _ReaderTopBarOverflowAction.annotations:
                              onShowAnnotations?.call();
                            case _ReaderTopBarOverflowAction.shortcuts:
                              onShowShortcuts();
                            case _ReaderTopBarOverflowAction.immersive:
                              onToggleImmersive?.call();
                            // 样例皮肤独有条目：工位菜单不提供，理论不可达，
                            // 仅为 switch 穷尽性兜底。
                            case _ReaderTopBarOverflowAction.bookmark:
                              onAddBookmark?.call();
                            case _ReaderTopBarOverflowAction.search:
                              onSearch();
                            case _ReaderTopBarOverflowAction.bookshelf:
                              onToggleBookshelf?.call();
                          }
                        },
                        itemBuilder:
                            (context) => [
                              if (onToggleTts != null)
                                _menuItem(
                                  _ReaderTopBarOverflowAction.tts,
                                  Icons.graphic_eq_rounded,
                                  AppLocalizations.of(context).readerReadAloud,
                                ),
                              if (onShowAnnotations != null)
                                _menuItem(
                                  _ReaderTopBarOverflowAction.annotations,
                                  Icons.edit_note_rounded,
                                  AppLocalizations.of(
                                    context,
                                  ).readerAnnotations,
                                ),
                              if (hasPhysicalKeyboard)
                                _menuItem(
                                  _ReaderTopBarOverflowAction.shortcuts,
                                  Icons.keyboard_rounded,
                                  AppLocalizations.of(
                                    context,
                                  ).readerShortcutsTitle,
                                ),
                              if (onToggleImmersive != null)
                                _menuItem(
                                  _ReaderTopBarOverflowAction.immersive,
                                  Icons.fullscreen_rounded,
                                  AppLocalizations.of(
                                    context,
                                  ).readerImmersiveMode,
                                ),
                            ],
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 溢出菜单条目：图标与直显按钮同款，版式对齐漫画阅读器顶栏。
  PopupMenuItem<_ReaderTopBarOverflowAction> _menuItem(
    _ReaderTopBarOverflowAction value,
    IconData icon,
    String label,
  ) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20, color: settings.onSurfaceVariantColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: settings.onSurfaceColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTitle() {
    // 固定栏只显示本章章节名；书名为空时再退回书名。
    final primary = chapterTitle.isNotEmpty ? chapterTitle : bookTitle;
    return Text(
      primary,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: settings.onSurfaceColor,
        fontSize: AppTypography.titleMedium,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _TopBarButton extends StatelessWidget {
  const _TopBarButton({
    required this.icon,
    required this.onTap,
    required this.settings,
    required this.tooltip,
    this.selected = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final ReaderViewSettings settings;
  final String tooltip;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      style: IconButton.styleFrom(
        foregroundColor:
            selected ? settings.accentColor : settings.onSurfaceVariantColor,
        backgroundColor:
            selected
                ? settings.accentColor.withValues(alpha: 0.12)
                : Colors.transparent,
        shape: const CircleBorder(),
      ),
      icon: Icon(icon, size: 21),
    );
  }
}

/// 样例 `.reader-topbar`：66 高（安全区另计）+ 顶部实底到 58% 再渐隐 +
/// 玻璃圆钮 + 居中的双行书名/章节（稿子 `48px minmax(0,1fr) 48px` 三列网格）。
class _ReaderSampleTopBar extends StatelessWidget {
  const _ReaderSampleTopBar({required this.bar});

  final ReaderViewTopBar bar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewport = MediaQuery.sizeOf(context);
    final shortLandscape =
        viewport.height <= 480 && viewport.width > viewport.height;
    final deskMode = bar.settings.usesBookDeskFor(viewport);
    final barBg =
        deskMode
            ? Colors.black.withValues(alpha: 0.48)
            : bar.settings.surfaceColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        // 渐隐覆盖状态栏与圆钮整行，底部柔和过渡到纸面，避免悬浮圆钮与正文首行直接打架；
        // 仿真书桌模式保持暗色透明渐隐，不向深色桌面涂浅纸色渐变（对齐 Reader.tsx:409）。
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            barBg,
            barBg.withValues(alpha: deskMode ? 0.42 : 0.90),
            barBg.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.74, 1.0],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: SizedBox(
            height: shortLandscape ? 52 : 66,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  // 稿子是 `grid-template-columns: 48px minmax(0,1fr) 48px`：
                  // 两条等宽侧轨，中列才真正落在屏幕中线上。返回/溢出各自占满
                  // 一条 48 轨（返回是逃生控件，48 下限优先于稿子里 44 的钮）。
                  SizedBox(
                    width: 48,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _ReaderGlassCircleButton(
                        icon: OmniIcons.arrow,
                        tooltip: l10n.coreBack,
                        settings: bar.settings,
                        deskMode: deskMode,
                        onTap: bar.onBack,
                      ),
                    ),
                  ),
                  // 样例（`Reader.tsx:300-306`）：顶栏只放返回 + 三个圆钮
                  // （目录 / 笔记 / 排版），书名、章节与百分比全部下放到
                  // 底栏，彻底规避刘海与灵动岛遮挡。
                  const Spacer(),
                  _ReaderGlassCircleButton(
                    icon: OmniIcons.search,
                    tooltip: l10n.readerSearchInBook,
                    settings: bar.settings,
                    deskMode: deskMode,
                    compact: true,
                    active: bar.activePanel == ReaderPanelType.search,
                    onTap: bar.onSearch,
                  ),
                  const SizedBox(width: 6),
                  _ReaderGlassCircleButton(
                    icon: OmniIcons.list,
                    tooltip: l10n.readerTableOfContents,
                    settings: bar.settings,
                    deskMode: deskMode,
                    compact: true,
                    active: bar.activePanel == ReaderPanelType.contents,
                    onTap: bar.onShowContents,
                  ),
                  if (bar.onShowAnnotations != null) ...[
                    const SizedBox(width: 6),
                    _ReaderGlassCircleButton(
                      icon: OmniIcons.bookmark,
                      tooltip: l10n.readerAnnotations,
                      settings: bar.settings,
                      deskMode: deskMode,
                      compact: true,
                      active: bar.activePanel == ReaderPanelType.annotations,
                      badgeCount: bar.annotationBadgeCount,
                      onTap: bar.onShowAnnotations!,
                    ),
                  ],
                  if (bar.onToggleTts != null) ...[
                    const SizedBox(width: 6),
                    _ReaderGlassCircleButton(
                      icon: OmniIcons.audio,
                      tooltip: l10n.readerReadAloud,
                      settings: bar.settings,
                      deskMode: deskMode,
                      compact: true,
                      onTap: bar.onToggleTts!,
                    ),
                  ],
                  if (bar.onShowSettings != null) ...[
                    const SizedBox(width: 6),
                    _ReaderGlassCircleButton(
                      icon: OmniIcons.settings,
                      labelText: 'Aa',
                      tooltip: l10n.readerSettingsTitle,
                      settings: bar.settings,
                      deskMode: deskMode,
                      compact: true,
                      active: bar.activePanel == ReaderPanelType.settings,
                      onTap: bar.onShowSettings!,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 样例 `.icon-button`：圆形玻璃钮（elevated 72% 底 + `--line` 描边 + blur 22
/// + 投影 0 5 18），舱体留在 48 以满足返回/工具类控件的触控下限。
class _ReaderGlassCircleButton extends StatelessWidget {
  const _ReaderGlassCircleButton({
    required this.icon,
    required this.tooltip,
    required this.settings,
    required this.onTap,
    this.labelText,
    this.active = false,
    this.badgeCount = 0,
    this.deskMode = false,
    this.compact = false,
  });

  final OmniIconsData icon;
  final String? labelText;
  final String tooltip;
  final ReaderViewSettings settings;
  final VoidCallback? onTap;

  /// 该钮对应的面板当前是否打开：打开时徽标与描边取强调色。
  final bool active;
  final int badgeCount;

  /// 仿真书桌暗色背景模式：顶栏按钮同步切为暗透玻璃与高对比浅字。
  final bool deskMode;

  /// 移动端工具组紧凑尺寸（42dp 视觉圆钮），保证 360dp 手机宽度下 5 钮不溢出。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final resolvedAccent =
        deskMode ? ReaderReadingPalette.dark.accent : settings.accentColor;
    final resolvedInk =
        deskMode ? settings.bookDeskTextColor : settings.onSurfaceColor;
    final resolvedBg =
        active
            ? resolvedAccent.withValues(alpha: 0.18)
            : (deskMode
                ? Colors.white.withValues(alpha: 0.12)
                : settings.elevatedColor.withValues(alpha: 0.72));
    final resolvedBorder =
        active
            ? resolvedAccent
            : (deskMode
                ? Colors.white.withValues(alpha: 0.22)
                : settings.lineColor);
    final badgeFg =
        deskMode ? ReaderReadingPalette.onAccentInk : settings.elevatedColor;
    final diameter = compact ? 42.0 : 48.0;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              // 样例 `.icon-button` 的投影 0 5 18，着色取 --shadow 再打 48%。
              // 阴影画在舱体之外，所以挂在外层：ClipOval 会把子节点的投影剪掉。
              boxShadow: [
                BoxShadow(
                  color: settings.shadowColor.withValues(
                    alpha: settings.shadowColor.a * 0.48,
                  ),
                  blurRadius: 18,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: ClipOval(
              child: MobileEnvBlur(
                sigma: 22,
                child: Container(
                  width: diameter,
                  height: diameter,
                  decoration: BoxDecoration(
                    // 稿子是 44 舱 + color-mix(--page-elevated 72%) + --line 描边；
                    // 舱体留在 48：返回与更多都是逃生/工具控件，触控下限不许压到 44。
                    color: resolvedBg,
                    shape: BoxShape.circle,
                    border: Border.all(color: resolvedBorder),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (labelText != null)
                        Text(
                          labelText!,
                          style: TextStyle(
                            color: active ? resolvedAccent : resolvedInk,
                            fontFamily: AppTypography.serifFamily,
                            fontFamilyFallback:
                                AppTypography.serifFamilyFallback,
                            fontSize: AppTypography.titleSmall,
                            fontWeight: FontWeight.w600,
                            height: 1.0,
                          ),
                        )
                      else
                        OmniIcon(
                          icon: icon,
                          size: 22,
                          color: active ? resolvedAccent : resolvedInk,
                        ),
                      if (badgeCount > 0)
                        Positioned(
                          top: 12,
                          right: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: resolvedAccent,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              badgeCount > 99 ? '99+' : '$badgeCount',
                              style: TextStyle(
                                color: badgeFg,
                                fontSize: AppTypography.labelNano,
                                fontWeight: FontWeight.w700,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
