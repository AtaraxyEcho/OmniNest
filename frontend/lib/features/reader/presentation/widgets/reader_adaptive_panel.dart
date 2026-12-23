import 'dart:math' as math;

import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/platform_helper.dart';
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
    this.shrinkWrapHeight = false,
    this.forcedPalette,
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

  /// 底部形态是否按内容高度自适应包裹（设置类面板开启，避免底部大面积留白）。
  final bool shrinkWrapHeight;

  /// 强制覆盖抽屉色板（漫画阅读器锁定暗色影院主题，不被文字阅读器浅色/护眼主题污染）。
  final ReaderReadingPalette? forcedPalette;

  @override
  Widget build(BuildContext context) {
    if (!layout.usesSidePanel) {
      return _bottomSheet(context);
    }
    final isHosted = MobileShellScope.isHosted(context);
    final useGlass = isHosted && !LowPerfScope.isSolidSurface(context);
    final panelRadius = BorderRadius.circular(isHosted ? 20 : 8);
    // 若显式传入 forcedPalette（如漫画阅读器浅色纸底 / 深色影院画布），
    // 平板侧抽屉严格跟随该画布色板，并在实底模式下保持 100% 不透明。
    if (forcedPalette != null) {
      final palette = forcedPalette!;
      final solidSurface = LowPerfScope.isSolidSurface(context);
      final sideSurface =
          solidSurface
              ? palette.glassSolid
              : palette.surface.withValues(alpha: 0.92);
      return ReaderPanelSurfaceScope(
        darkGlass: false,
        appSheetTheme: false,
        child: Material(
          color: sideSurface,
          elevation: 8,
          borderRadius: panelRadius,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _headerRow(context, compact: true, paletteOverride: palette),
              Divider(height: 1, color: palette.line),
              Expanded(child: child),
            ],
          ),
        ),
      );
    }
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
    final isWide = ReaderSheetSpec.isWide(viewportWidth);
    final sheetRadius = ReaderSheetSpec.borderRadiusFor(viewportWidth);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    // 阅读器内底部抽屉随当前阅读主题（浅色/护眼/深色）平滑联动；
    // 若传入 forcedPalette（例如漫画影院暗色抽屉）则严格锁定该色板。
    final palette = forcedPalette ?? settings.palette;
    final sheetBg = solidSurface ? palette.glassSolid : palette.glass;
    final sheetBody = ReaderPanelSurfaceScope(
      darkGlass: false,
      appSheetTheme: false,
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.fast),
          curve: MotionToken.curve,
          color: sheetBg,
          child: Column(
            mainAxisSize:
                shrinkWrapHeight ? MainAxisSize.min : MainAxisSize.max,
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
                      color: palette.onSurface.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
              _headerRow(context, compact: false, paletteOverride: palette),
              if (shrinkWrapHeight)
                Flexible(fit: FlexFit.loose, child: child)
              else
                Expanded(child: child),
            ],
          ),
        ),
      ),
    );
    final clippedBody = ClipRRect(
      borderRadius: sheetRadius,
      child:
          solidSurface || LowPerfScope.disablesBlur(context)
              ? sheetBody
              : MobileEnvBlur(sigma: 30, saturation: 1.4, child: sheetBody),
    );
    return Container(
      // 窄屏贴满屏幕左右与底边：不挂非均匀左/右/顶 Border（消除两侧 1px 缝隙与非均匀描边断言），
      // 仅以 -1px 顶沿发丝投影配合主阴影勾勒顶部圆弧边界；≥720 居中浮卡再画四边描边。
      decoration: BoxDecoration(
        borderRadius: sheetRadius,
        border:
            isWide
                ? ReaderSheetSpec.borderFor(viewportWidth, palette.line)
                : null,
        boxShadow: [
          if (!isWide)
            BoxShadow(color: palette.line, offset: const Offset(0, -1)),
          BoxShadow(
            color: palette.shadow,
            blurRadius: ReaderSheetSpec.shadowBlurRadius,
            offset: ReaderSheetSpec.shadowOffset,
          ),
        ],
      ),
      child: clippedBody,
    );
  }

  Widget _headerRow(
    BuildContext context, {
    required bool compact,
    bool darkGlass = false,
    ReaderReadingPalette? paletteOverride,
  }) {
    final eyebrowText = eyebrow;
    final darkEnv = MobileEnvPalette.dark;
    final palette = paletteOverride ?? forcedPalette ?? settings.palette;
    final titleColor = darkGlass ? darkEnv.ink : palette.onSurface;
    final accentColor = darkGlass ? darkEnv.accent : palette.accent;
    final closeChip = _CloseChip(
      onClose: onClose,
      palette: palette,
      darkGlass: darkGlass,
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
    required this.palette,
    this.darkGlass = false,
  });

  final VoidCallback onClose;
  final ReaderReadingPalette palette;
  final bool darkGlass;

  @override
  Widget build(BuildContext context) {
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
                  : palette.onSurface.withValues(alpha: 0.08),
          shape: CircleBorder(
            side: BorderSide(color: darkGlass ? darkEnv.line12 : palette.line),
          ),
        ),
        iconSize: ReaderSheetSpec.closeIconSize,
        color: darkGlass ? darkEnv.ink : palette.onSurface,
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
    this.shrinkWrapHeight = false,
    this.forcedPalette,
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

  /// 见 [ReaderAdaptivePanelFrame.shrinkWrapHeight]。
  final bool shrinkWrapHeight;

  /// 见 [ReaderAdaptivePanelFrame.forcedPalette]。
  final ReaderReadingPalette? forcedPalette;

  @override
  Widget build(BuildContext context) {
    final panel = ReaderAdaptivePanelFrame(
      title: title,
      settings: settings,
      layout: layout,
      onClose: onClose,
      headerAction: headerAction,
      eyebrow: eyebrow,
      shrinkWrapHeight: shrinkWrapHeight,
      forcedPalette: forcedPalette,
      child: child,
    );
    final duration =
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : ReaderSheetSpec.entranceDuration;
    // 抽屉后方的背景遮罩模糊仅在低性能模式降级，实底模式仍保留轻度景深虚化以突出抽屉主体。
    final disableScrimBlur = LowPerfScope.isLowPerf(context);
    final scrimLayer =
        disableScrimBlur
            ? const ColoredBox(color: ReaderSheetSpec.scrimColor)
            : BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: const ColoredBox(color: ReaderSheetSpec.scrimColor),
            );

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
        final sheetWidth = math.min(
          ReaderSheetSpec.maxWidth,
          constraints.maxWidth,
        );
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: scrimLayer,
              ),
            ),
            if (layout.usesSidePanel)
              Builder(
                builder: (context) {
                  // 全屏推入的漫画/阅读器子路由虽脱离 MobileShellScope，
                  // 在移动/平板平台上仍使用悬浮圆角侧抽屉并避让状态栏安全区。
                  final isMobileAside =
                      MobileShellScope.isHosted(context) || isMobilePlatform;
                  final mediaPad = MediaQuery.paddingOf(context);
                  return Positioned(
                    top: isMobileAside ? 10 + mediaPad.top : 72,
                    right: isMobileAside ? 10 + mediaPad.right : 24,
                    bottom: isMobileAside ? 10 + mediaPad.bottom : 24,
                    width:
                        isMobileAside
                            ? math.min(360.0, constraints.maxWidth * 0.44)
                            : layout.panelWidth,
                    child: _ReaderPanelEntrance(
                      horizontal: true,
                      duration: duration,
                      child:
                          isMobileAside
                              ? ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: MobileEnvBlur(
                                  sigma: 26,
                                  saturation: 1.4,
                                  child: MediaQuery.removePadding(
                                    context: context,
                                    removeBottom: true,
                                    child: panel,
                                  ),
                                ),
                              )
                              : panel,
                    ),
                  );
                },
              )
            else
              Positioned(
                left: 0,
                right: 0,
                bottom: sheetBottomMargin,
                height: shrinkWrapHeight ? null : panelHeight,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  // `.bottom-sheet` 的 width: min(100%, 680px) + margin: 0 auto。
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: sheetWidth,
                      maxWidth: sheetWidth,
                      maxHeight: panelHeight,
                    ),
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
