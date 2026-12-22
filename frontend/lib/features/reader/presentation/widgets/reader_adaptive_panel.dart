import 'dart:math' as math;

import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_control_layout.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

/// 阅读器目录、设置和辅助工具共用的面板框架。
///
/// 底部形态（移动壳层）按稿子 `.bottom-sheet` 画，几何全部取自
/// [ReaderSheetSpec]：glass-solid 实底、r28、--line 描边（窄屏底边贴屏不画）、
/// 投影 0 -20 60、38×4 手柄，头部是 9pt 强调色眉标 + 25pt 衬线面板名。
/// 侧栏形态（桌面宽窗）保持工位直角框架。
class ReaderAdaptivePanelFrame extends StatelessWidget {
  const ReaderAdaptivePanelFrame({
    required this.title,
    required this.settings,
    required this.layout,
    required this.onClose,
    required this.child,
    this.headerAction,
    this.eyebrow,
    super.key,
  });

  final String title;
  final ReaderViewSettings settings;
  final ReaderControlLayout layout;
  final VoidCallback onClose;
  final Widget child;
  final Widget? headerAction;

  /// 稿子 `.sheet-header small`：面板上方的上下文眉标（阅读器里是书名）。
  final String? eyebrow;

  @override
  Widget build(BuildContext context) {
    if (!layout.usesSidePanel) {
      return _bottomSheet(context);
    }
    final isHosted = MobileShellScope.isHosted(context);
    final useGlass = isHosted && !LowPerfScope.isSolidSurface(context);
    final panelRadius = BorderRadius.circular(isHosted ? 20 : 8);
    // 对齐原型 reader.css:184 `.mr-aside`：平板侧抽屉恒为暗色毛玻璃，不随纸面变白。
    final darkEnv = MobileEnvPalette.dark;
    final sideSurface =
        useGlass
            ? darkEnv.sheetSolid.withValues(alpha: 0.82)
            : isHosted
            ? darkEnv.sheetSolid
            : settings.controlSurfaceColor;
    final content = ReaderPanelSurfaceScope(
      darkGlass: isHosted,
      child: Material(
        color: sideSurface,
        elevation: 8,
        borderRadius: panelRadius,
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            _headerRow(context, compact: true, darkGlass: isHosted),
            Divider(
              height: 1,
              color:
                  isHosted
                      ? Colors.white.withValues(alpha: 0.10)
                      : settings.onSurfaceColor.withValues(alpha: 0.10),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
    // 托管侧板外层在 Positioned 中已由 MobileEnvBlur 统一施加模糊，此处不再叠加第二层 BackdropFilter。
    if (!useGlass || isHosted) {
      return content;
    }
    return ClipRRect(
      borderRadius: panelRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
        child: content,
      ),
    );
  }

  Widget _bottomSheet(BuildContext context) {
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final sheetRadius = ReaderSheetSpec.borderRadiusFor(viewportWidth);
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final isLight = env.brightness == Brightness.light;
    // 原型 reader.css:44-48：阅读器内弹出的底部抽屉严格跟随应用主题（m-sheet），不吃纸张/夜间读物底色。
    final sheetBg =
        solidSurface
            ? env.sheetSolid
            : (isLight
                ? MobileSurfaceTokens.g3SheetLight
                : MobileSurfaceTokens.g3SheetDark);
    final sheetBody = ReaderPanelSurfaceScope(
      darkGlass: false,
      appSheetTheme: true,
      child: Material(
        color: sheetBg,
        borderRadius: sheetRadius,
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(
                top: ReaderSheetSpec.handleTopPadding,
              ),
              child: Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: env.line25,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
            _headerRow(context, compact: false),
            Expanded(child: child),
          ],
        ),
      ),
    );
    return Container(
      // 描边挂在 Container 上：Border 会把子节点按线宽内缩，
      // 画在 Material 自己那层会被实底内容盖掉。
      decoration: BoxDecoration(
        borderRadius: sheetRadius,
        border: ReaderSheetSpec.borderFor(viewportWidth, env.line13),
        boxShadow: [
          BoxShadow(
            color: env.sheetGlow,
            blurRadius: ReaderSheetSpec.shadowBlurRadius,
            offset: ReaderSheetSpec.shadowOffset,
          ),
        ],
      ),
      child:
          solidSurface || LowPerfScope.disablesBlur(context)
              ? sheetBody
              : ClipRRect(
                borderRadius: sheetRadius,
                child: MobileEnvBlur(
                  sigma: 30,
                  saturation: 1.7,
                  child: sheetBody,
                ),
              ),
    );
  }

  Widget _headerRow(
    BuildContext context, {
    required bool compact,
    bool darkGlass = false,
  }) {
    final eyebrowText = eyebrow;
    final env = context.env;
    final darkEnv = MobileEnvPalette.dark;
    final useAppSheetTheme = !compact && !darkGlass;
    final titleColor =
        darkGlass
            ? darkEnv.ink
            : (useAppSheetTheme ? env.ink : settings.onSurfaceColor);
    final accentColor =
        darkGlass
            ? darkEnv.accent
            : (useAppSheetTheme ? env.accentInk : settings.accentColor);
    final closeChip = _CloseChip(
      onClose: onClose,
      settings: settings,
      darkGlass: darkGlass,
      useAppSheetTheme: useAppSheetTheme,
    );
    final header = Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!compact && eyebrowText != null && eyebrowText.isNotEmpty)
                Text(
                  eyebrowText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: AppTypography.labelNano,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.08,
                  ),
                ),
              Padding(
                padding: EdgeInsets.only(
                  top: compact ? 0 : ReaderSheetSpec.headerTitleGap,
                ),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: compact ? null : AppTypography.serifFamily,
                    fontFamilyFallback:
                        compact ? null : AppTypography.serifFamilyFallback,
                    color: titleColor,
                    fontSize:
                        compact
                            ? AppTypography.titleMedium
                            : ReaderSheetSpec.headerTitleFontSize,
                    fontWeight: compact ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (headerAction != null) headerAction!,
        closeChip,
      ],
    );
    if (compact) {
      return SizedBox(
        height: 56,
        child: Padding(
          padding: const EdgeInsets.only(left: 20, right: 8),
          child: header,
        ),
      );
    }
    return Padding(padding: ReaderSheetSpec.headerPadding, child: header);
  }
}

/// 稿子 `.icon-button`：44×44 圆形、`--page-elevated` 72% 底、1px --line 描边、
/// 投影 0 5 18。本项目把关闭这类逃生控件的触控下限定在 48dp，所以取
/// [ReaderSheetSpec.closeTargetSize]；描边和底色照稿子。
class _CloseChip extends StatelessWidget {
  const _CloseChip({
    required this.onClose,
    required this.settings,
    this.darkGlass = false,
    this.useAppSheetTheme = false,
  });

  final VoidCallback onClose;
  final ReaderViewSettings settings;
  final bool darkGlass;
  final bool useAppSheetTheme;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final darkEnv = MobileEnvPalette.dark;
    return SizedBox(
      width: ReaderSheetSpec.closeTargetSize,
      height: ReaderSheetSpec.closeTargetSize,
      child: IconButton(
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        onPressed: onClose,
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          backgroundColor:
              darkGlass
                  ? darkEnv.surfaceTint
                  : useAppSheetTheme
                  ? env.surfaceTint
                  : settings.elevatedColor.withValues(alpha: 0.72),
          shape: CircleBorder(
            side: BorderSide(
              color:
                  darkGlass
                      ? darkEnv.line12
                      : useAppSheetTheme
                      ? env.line12
                      : settings.lineColor,
            ),
          ),
        ),
        iconSize: ReaderSheetSpec.closeIconSize,
        color:
            darkGlass
                ? darkEnv.ink
                : useAppSheetTheme
                ? env.ink
                : settings.onSurfaceColor,
        icon: const Icon(Icons.close_rounded),
      ),
    );
  }
}

/// 阅读器共享的模态遮罩与响应式面板定位。
class ReaderAdaptivePanelOverlay extends StatelessWidget {
  const ReaderAdaptivePanelOverlay({
    required this.title,
    required this.settings,
    required this.layout,
    required this.onClose,
    required this.child,
    this.headerAction,
    this.eyebrow,
    super.key,
  });

  final String title;
  final ReaderViewSettings settings;
  final ReaderControlLayout layout;
  final VoidCallback onClose;
  final Widget child;
  final Widget? headerAction;

  /// 见 [ReaderAdaptivePanelFrame.eyebrow]。
  final String? eyebrow;

  @override
  Widget build(BuildContext context) {
    final panel = ReaderAdaptivePanelFrame(
      title: title,
      settings: settings,
      layout: layout,
      onClose: onClose,
      headerAction: headerAction,
      eyebrow: eyebrow,
      child: child,
    );
    final duration =
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : ReaderSheetSpec.entranceDuration;

    return LayoutBuilder(
      builder: (context, constraints) {
        // 稿子 `@media (min-width:720px)` 让抽屉离屏幕底边抬起 18px 并补上
        // 底边描边；键盘弹出后 Scaffold body 变矮，面板高度按实际可用高收敛，
        // 并保留一条遮罩带供点外关闭，否则标题与关闭钮会被 Stack 裁到可视区外。
        final sheetBottomMargin =
            layout.usesSidePanel ||
                    !ReaderSheetSpec.isWide(constraints.maxWidth)
                ? 0.0
                : ReaderSheetSpec.wideBottomMargin;
        final availableHeight = math.max(
          0.0,
          constraints.maxHeight - 24 - sheetBottomMargin,
        );
        final panelHeight = math.min(layout.panelMaxHeight, availableHeight);
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: const ColoredBox(color: ReaderSheetSpec.scrimColor),
              ),
            ),
            if (layout.usesSidePanel)
              Positioned(
                top: MobileShellScope.isHosted(context) ? 10 : 72,
                right: MobileShellScope.isHosted(context) ? 10 : 24,
                bottom: MobileShellScope.isHosted(context) ? 10 : 24,
                width:
                    MobileShellScope.isHosted(context)
                        ? math.min(360.0, constraints.maxWidth * 0.44)
                        : layout.panelWidth,
                child: _ReaderPanelEntrance(
                  horizontal: true,
                  duration: duration,
                  child:
                      MobileShellScope.isHosted(context)
                          ? ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: MobileEnvBlur(
                              sigma: 26,
                              saturation: 1.4,
                              child: panel,
                            ),
                          )
                          : panel,
                ),
              )
            else
              Positioned(
                left: 0,
                right: 0,
                bottom: sheetBottomMargin,
                height: panelHeight,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  // `.bottom-sheet` 的 width: min(100%, 680px) + margin: 0 auto。
                  child: SizedBox(
                    width: math.min(
                      ReaderSheetSpec.maxWidth,
                      constraints.maxWidth,
                    ),
                    height: panelHeight,
                    child: _ReaderPanelEntrance(
                      horizontal: false,
                      duration: duration,
                      child: panel,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ReaderPanelEntrance extends StatelessWidget {
  const _ReaderPanelEntrance({
    required this.horizontal,
    required this.duration,
    required this.child,
  });

  final bool horizontal;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: ReaderSheetSpec.entranceCurve,
      builder:
          (context, value, child) => Transform.translate(
            offset:
                horizontal
                    ? Offset((1 - value) * 36, 0)
                    : Offset(0, (1 - value) * 36),
            child: Opacity(
              opacity: value,
              alwaysIncludeSemantics: true,
              child: child,
            ),
          ),
      child: child,
    );
  }
}
