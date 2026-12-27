import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

/// 平板 v2 悬浮控件顶栏容器（方案 1：同源手机端 `MobileContentTopFade` 线性顶部羽化）：
/// 顶栏自身永久保持透明无框、无硬切边线；滚动内容层在滑入顶栏区域前经由约 38dp 的
/// 柔和线性羽化带自然消隐（无壁纸纯实底模式退化为同色顶缘渐变，零离屏开销），
/// 既保留整屏动态壁纸呼吸感，又确保顶栏大标题与控件永不与下方滚动文字重叠。
class TabletFloatingTopbarViewport extends StatelessWidget {
  const TabletFloatingTopbarViewport({
    required this.topbar,
    required this.child,
    this.pinnedSubheader,
    this.pinnedSubheaderHeight = 0.0,
    this.horizontalPadding = 0.0,
    this.hasSubtitle = true,
    this.scrollResetKey,
    super.key,
  });

  final Widget topbar;
  final Widget child;

  /// 可选常驻于顶栏正下方的悬浮副头（如模块一级胶囊 Tab 栏）。
  /// 由本视口统一托管高度与顶部羽化界线，避免 Sliver 吸顶时冲入顶栏透明羽化区消失或与标题重叠。
  final Widget? pinnedSubheader;
  final double pinnedSubheaderHeight;
  final double horizontalPadding;
  final bool hasSubtitle;

  /// 保留接口兼容调用方传入（羽化按静态几何定位，无需随滚动重建状态）。
  final Object? scrollResetKey;

  @override
  Widget build(BuildContext context) {
    final tb = TabletV2Tokens.of(context);
    final bv = BackdropVisualScope.of(context);
    final topbarHeight = TabletTopbar.estimatedHeight(
      context,
      hasSubtitle: hasSubtitle,
    );
    final effectiveSubHeight =
        pinnedSubheader != null ? pinnedSubheaderHeight : 0.0;
    final totalHeaderHeight = topbarHeight + effectiveSubHeight;
    final fadeStartPx = (totalHeaderHeight - 20.0).clamp(
      12.0,
      totalHeaderHeight,
    );
    final fadeEndPx = totalHeaderHeight + 14.0;
    final flatSolidStage = tb.isSolid && !bv.isCustomBackdrop;

    final Widget contentLayer;
    if (flatSolidStage) {
      final bg = tb.pageBg;
      final startStop = (fadeStartPx / fadeEndPx).clamp(0.0, 0.90);
      contentLayer = Stack(
        fit: StackFit.expand,
        children: [
          child,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: fadeEndPx,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: <double>[0.0, startStop, 1.0],
                    colors: <Color>[bg, bg, bg.withValues(alpha: 0.0)],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    } else {
      contentLayer = ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) {
          final h = bounds.height;
          if (h <= 0) {
            return const LinearGradient(
              colors: <Color>[Colors.black, Colors.black],
            ).createShader(bounds);
          }
          final start = (fadeStartPx / h).clamp(0.0, 0.34);
          final end = (fadeEndPx / h).clamp(start + 0.01, 0.44);
          final mid = start + (end - start) * 0.55;
          return LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: <double>[0.0, start, mid, end],
            colors: <Color>[
              Colors.transparent,
              Colors.transparent,
              Colors.black.withValues(alpha: 0.45),
              Colors.black,
            ],
          ).createShader(bounds);
        },
        child: child,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(child: contentLayer),
        Positioned(
          top: 0,
          left: horizontalPadding,
          right: horizontalPadding,
          child:
              pinnedSubheader == null
                  ? topbar
                  : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      topbar,
                      Container(
                        height: effectiveSubHeight,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: tb.canvasLine),
                          ),
                        ),
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: pinnedSubheader,
                        ),
                      ),
                    ],
                  ),
        ),
      ],
    );
  }
}

/// 平板 v2 统一单行内页顶栏（对齐原型 `TabletChrome.tsx` + `tablet-v2.css:464-592` `.tb-head`）。
///
/// 布局：可选 40px 返回圆钮 + 衬线大标题（32–40px）与 12px 副题（开放画布自适应墨色）|
/// 224px 内联搜索框含 `⌘K`（`<=900dp` 折叠为 42px 圆钮）+ 42px 圆动作钮 + 42px `TabletNowCapsule`。
class TabletTopbar extends ConsumerStatefulWidget {
  const TabletTopbar({
    required this.title,
    this.subtitle,
    this.onBack,
    this.backTooltip,
    this.searchPlaceholder,
    this.searchValue,
    this.onSearchChanged,
    this.onSearchTap,
    this.actions = const <Widget>[],
    this.capsule,
    this.hideCapsule = false,
    this.padding,
    super.key,
  });

  /// 估算平板顶栏在滚动位置 0 时占用的垂直净空，供滚动画布首部占位使用，
  /// 使静止态内容恰好紧贴顶栏下方、上滑时平滑穿过悬浮控件背后。
  static double estimatedHeight(
    BuildContext context, {
    bool hasSubtitle = true,
  }) {
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final topSafe = MediaQuery.paddingOf(context).top;
    final titleSize = (viewportWidth * 0.034).clamp(32.0, 40.0);
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 1.4);
    final contentHeight =
        hasSubtitle
            ? math.max(42.0, (titleSize + 4.0 + 17.0) * textScale)
            : math.max(42.0, titleSize * textScale);
    return math.max(20.0, topSafe) + contentHeight + 14.0;
  }

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final String? backTooltip;
  final String? searchPlaceholder;
  final String? searchValue;
  final ValueChanged<String>? onSearchChanged;
  final VoidCallback? onSearchTap;
  final List<Widget> actions;
  final Widget? capsule;
  final bool hideCapsule;
  final EdgeInsetsGeometry? padding;

  @override
  ConsumerState<TabletTopbar> createState() => _TabletTopbarState();
}

class _TabletTopbarState extends ConsumerState<TabletTopbar> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.searchValue ?? '',
  );
  final FocusNode _focusNode = FocusNode();
  bool _searchExpanded = false;

  @override
  void didUpdateWidget(covariant TabletTopbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final incoming = widget.searchValue;
    if (incoming != null && incoming != _controller.text) {
      _controller.value = TextEditingValue(
        text: incoming,
        selection: TextSelection.collapsed(offset: incoming.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _openInlineSearch() {
    setState(() => _searchExpanded = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(context, accent: accent);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final topSafe = MediaQuery.paddingOf(context).top;
    final titleSize = (viewportWidth * 0.034).clamp(32.0, 40.0);
    final collapseSearch = viewportWidth <= 900;
    final hasValue = (widget.searchValue ?? _controller.text).isNotEmpty;
    final inlineExpanded = _searchExpanded || hasValue;
    // 窄平板（<=860dp）展开内联搜索时临时让位播放胶囊，避免左侧大标题被挤压至 2–3 字截断。
    final hideCapsuleForNarrowSearch =
        viewportWidth <= 860 &&
        widget.onSearchChanged != null &&
        inlineExpanded;
    final resolvedCapsule =
        widget.hideCapsule || hideCapsuleForNarrowSearch
            ? null
            : (widget.capsule ??
                MobileShellScope.buildTabletNowCapsule(context));

    final effectivePadding =
        widget.padding ??
        EdgeInsets.fromLTRB(0, math.max(20.0, topSafe), 0, 14);

    return Padding(
      key: const ValueKey<String>('omninest.tablet.topbar'),
      padding: effectivePadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (widget.onBack != null) ...[
            TabletTopbarActionButton(
              tooltip:
                  widget.backTooltip ??
                  MaterialLocalizations.of(context).backButtonTooltip,
              icon: OmniIcons.chevronLeft,
              diameter: 40,
              iconSize: 20,
              onTap: widget.onBack!,
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: IgnorePointer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTypography.serifFamily,
                      fontFamilyFallback: AppTypography.serifFamilyFallback,
                      fontSize: titleSize,
                      height: 1.0,
                      letterSpacing: -0.5,
                      fontWeight: FontWeight.w400,
                      color: tb.canvasInk,
                      shadows: tb.canvasShadows,
                    ),
                  ),
                  if (widget.subtitle != null &&
                      widget.subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      widget.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.bodySmall,
                        color: tb.canvasMuted,
                        shadows: tb.canvasShadows,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onSearchChanged != null) ...[
                if (!collapseSearch || inlineExpanded)
                  _TabletInlineSearchField(
                    controller: _controller,
                    focusNode: _focusNode,
                    width: collapseSearch ? 196.0 : 224.0,
                    placeholder: widget.searchPlaceholder ?? l10n.searchTitle,
                    tokens: tb,
                    onChanged: (value) {
                      setState(() {});
                      widget.onSearchChanged!(value);
                    },
                    onClear: () {
                      _controller.clear();
                      setState(() => _searchExpanded = false);
                      widget.onSearchChanged!('');
                    },
                    onFocusLost: () {
                      if (_controller.text.isEmpty && mounted) {
                        setState(() => _searchExpanded = false);
                      }
                    },
                  )
                else
                  TabletTopbarActionButton(
                    tooltip: widget.searchPlaceholder ?? l10n.searchTitle,
                    icon: OmniIcons.search,
                    onTap: _openInlineSearch,
                  ),
              ] else if (widget.onSearchTap != null) ...[
                if (!collapseSearch)
                  _TabletSearchButtonPill(
                    placeholder: widget.searchPlaceholder ?? l10n.searchTitle,
                    tokens: tb,
                    onTap: widget.onSearchTap!,
                  )
                else
                  TabletTopbarActionButton(
                    tooltip: widget.searchPlaceholder ?? l10n.searchTitle,
                    icon: OmniIcons.search,
                    onTap: widget.onSearchTap!,
                  ),
              ],
              for (final action in widget.actions) ...[
                const SizedBox(width: 10),
                action,
              ],
              if (resolvedCapsule != null) ...[
                const SizedBox(width: 10),
                resolvedCapsule,
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// 平板顶栏 42px 圆形动作按钮（对齐原型 `.tb-act-btn` / `.tb-sbtn`）。
class TabletTopbarActionButton extends ConsumerWidget {
  const TabletTopbarActionButton({
    required this.tooltip,
    required this.onTap,
    this.icon,
    this.materialIcon,
    this.diameter = 42,
    this.iconSize = 18,
    this.active = false,
    this.flat = false,
    super.key,
  }) : assert(icon != null || materialIcon != null);

  final String tooltip;
  final VoidCallback onTap;
  final OmniIconsData? icon;
  final IconData? materialIcon;
  final double diameter;
  final double iconSize;
  final bool active;

  /// 平板 14D 纯色子页顶栏启用平面样式（对齐左侧返回钮：line2 描边 + 无重投影）。
  final bool flat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(context, accent: accent);
    final noBlur = tb.isSolid || LowPerfScope.disablesBlur(context);
    final fg = active ? tb.btnAccentInk : tb.panelInk2;
    final decoration =
        active
            ? BoxDecoration(color: tb.btnAccent, shape: BoxShape.circle)
            : BoxDecoration(
              color: tb.panelColor,
              gradient: tb.panelGradient,
              shape: BoxShape.circle,
              border: Border.all(color: flat ? tb.line2 : tb.panelBorder),
              boxShadow: flat ? const <BoxShadow>[] : tb.panelShadows,
            );
    final glyph =
        icon != null
            ? OmniIcon(icon: icon!, size: iconSize, color: fg)
            : Icon(materialIcon, size: iconSize, color: fg);
    final circle = Container(
      width: diameter,
      height: diameter,
      decoration: decoration,
      alignment: Alignment.center,
      child: glyph,
    );
    return Tooltip(
      message: tooltip,
      child: MobilePressable(
        semanticLabel: tooltip,
        pressedScale: 0.92,
        onTap: onTap,
        child: ClipOval(
          child:
              noBlur || active
                  ? circle
                  : MobileEnvBlur(
                    sigma: tb.blurSigma,
                    saturation: tb.blurSaturation,
                    child: circle,
                  ),
        ),
      ),
    );
  }
}

class _TabletSearchButtonPill extends StatelessWidget {
  const _TabletSearchButtonPill({
    required this.placeholder,
    required this.tokens,
    required this.onTap,
  });

  final String placeholder;
  final TabletV2Tokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final noBlur = tokens.isSolid || LowPerfScope.disablesBlur(context);
    const radius = BorderRadius.all(Radius.circular(21));
    final body = Container(
      width: 224,
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: tokens.panelDecoration(borderRadius: radius),
      child: Row(
        children: [
          OmniIcon(icon: OmniIcons.search, size: 16, color: tokens.panelMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              placeholder,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tokens.panelMuted,
                fontSize: AppTypography.bodySmall,
              ),
            ),
          ),
          if (!isMobilePlatform) ...[
            const SizedBox(width: 6),
            _KbdBadge(tokens: tokens),
          ],
        ],
      ),
    );
    return MobilePressable(
      semanticLabel: placeholder,
      pressedScale: 0.98,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: radius,
        child:
            noBlur
                ? body
                : MobileEnvBlur(
                  sigma: tokens.blurSigma,
                  saturation: tokens.blurSaturation,
                  child: body,
                ),
      ),
    );
  }
}

class _TabletInlineSearchField extends StatelessWidget {
  const _TabletInlineSearchField({
    required this.controller,
    required this.focusNode,
    required this.width,
    required this.placeholder,
    required this.tokens,
    required this.onChanged,
    required this.onClear,
    required this.onFocusLost,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final double width;
  final String placeholder;
  final TabletV2Tokens tokens;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onFocusLost;

  @override
  Widget build(BuildContext context) {
    final noBlur = tokens.isSolid || LowPerfScope.disablesBlur(context);
    const radius = BorderRadius.all(Radius.circular(21));
    final body = Focus(
      onFocusChange: (focused) {
        if (!focused) {
          onFocusLost();
        }
      },
      child: Container(
        width: width,
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: tokens.panelDecoration(borderRadius: radius),
        child: Row(
          children: [
            OmniIcon(
              icon: OmniIcons.search,
              size: 16,
              color: tokens.panelMuted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
                maxLines: 1,
                textInputAction: TextInputAction.search,
                textAlignVertical: TextAlignVertical.center,
                style: TextStyle(
                  color: tokens.panelInk,
                  fontSize: AppTypography.bodySmall,
                  height: 1.2,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  isCollapsed: true,
                  constraints: const BoxConstraints(),
                  filled: false,
                  fillColor: Colors.transparent,
                  hoverColor: Colors.transparent,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  hintText: placeholder,
                  hintMaxLines: 1,
                  hintStyle: TextStyle(
                    color: tokens.panelMuted,
                    fontSize: AppTypography.bodySmall,
                    height: 1.2,
                  ),
                ),
              ),
            ),
            if (controller.text.isNotEmpty) ...[
              const SizedBox(width: 6),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClear,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: tokens.line,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: OmniIcon(
                    icon: OmniIcons.close,
                    size: 12,
                    color: tokens.panelInk,
                  ),
                ),
              ),
            ] else if (!isMobilePlatform) ...[
              const SizedBox(width: 6),
              _KbdBadge(tokens: tokens),
            ],
          ],
        ),
      ),
    );
    return ClipRRect(
      borderRadius: radius,
      child:
          noBlur
              ? body
              : MobileEnvBlur(
                sigma: tokens.blurSigma,
                saturation: tokens.blurSaturation,
                child: body,
              ),
    );
  }
}

class _KbdBadge extends StatelessWidget {
  const _KbdBadge({required this.tokens});

  final TabletV2Tokens tokens;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: tokens.line2),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Text(
          '⌘K',
          style: TextStyle(
            color: tokens.panelMuted,
            fontSize: AppTypography.labelMicro,
            fontWeight: FontWeight.w500,
            height: 1.0,
          ),
        ),
      ),
    );
  }
}
