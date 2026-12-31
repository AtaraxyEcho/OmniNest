import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/bundled_wallpaper_poster.dart';
import 'package:omninest/core/widgets/mobile_login_brand_mark.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

/// 认证屏（登录 / 服务器连接 / Owner 初始化 / 两步验证）的移动端视觉体系。
///
/// 逐条对齐原型 `index.css` 的 `.login-screen`、`.login-split`、`.login-art`、
/// `.login-card`、`.login-enter`、`.setup-advanced` 与 `mobile/light.css` 的浅态
/// 覆盖。三个页面此前各自拼一套近似样式，浅态下分别发灰、断点也各写各的，
/// 因此收敛到这一份共用件。
///
/// 桌面端（工位皮）不走这里：调用方只在移动态分支接入，桌面分支保持原样。

/// 认证屏的五档视口形态。
enum AuthViewportMode {
  phone,
  shortLandscape,
  tablet,
  tabletLandscape,
  desktop;

  bool get isMobileForm => this != AuthViewportMode.desktop;

  bool get isTablet =>
      this == AuthViewportMode.tablet ||
      this == AuthViewportMode.tabletLandscape;

  bool get isShortLandscape => this == AuthViewportMode.shortLandscape;

  bool get isTabletLandscape => this == AuthViewportMode.tabletLandscape;
}

/// 解析认证屏的视口形态。
///
/// 平板判据统一走 [ResponsiveBreakpoints.layoutSpecFor]（短边 >= 700），
/// 手机矮横屏走 [ResponsiveBreakpoints.shortLandscapeMaxHeight]（高度 <= 480
/// 且横屏）。此前登录页用 900、两步验证面板用 920、两个配置页用 900，同一块
/// 屏幕上三页会落在不同档位。
///
/// [desktopShell] 由调用方给出：桌面壳层下不进入移动形态。
AuthViewportMode resolveAuthViewportMode(
  Size size, {
  required bool desktopShell,
}) {
  if (desktopShell) {
    return AuthViewportMode.desktop;
  }
  if (size.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
      size.width > size.height) {
    return AuthViewportMode.shortLandscape;
  }
  final spec = ResponsiveBreakpoints.layoutSpecFor(size);
  if (spec.tablet && spec.landscape) {
    return AuthViewportMode.tabletLandscape;
  }
  if (spec.tablet) {
    return AuthViewportMode.tablet;
  }
  return AuthViewportMode.phone;
}

/// 原型 `--shade` 角色的环境表同位物。
///
/// `--shade` 在两极性下是不同色族：暗态是深板岩 `rgb(9,13,12)`（`index.css:884`），
/// 浅态被 `mobile/light.css:31` 整体翻成纯白，注释写明「surfaces built on
/// --shade become clean white, not grey」。环境表里没有单一角色同时覆盖这两值，
/// 所以按极性在两个既有角色间取：暗态取 [MobileEnvPalette.stage]，浅态取
/// [MobileEnvPalette.surfaceGlass]（浅态即 86% 纯白，正是 `.login-card`
/// 渐变起点那一档）。此前一律用 `stage`，浅态整屏被压成灰绿纸色。
Color authShadeColor(BuildContext context) {
  final env = context.env;
  return env.brightness == Brightness.light ? env.surfaceGlass : env.stage;
}

/// 认证屏输入域在当前形态下的高度、圆角与字号。
class AuthFieldMetrics {
  const AuthFieldMetrics({
    required this.height,
    required this.radius,
    required this.fontSize,
    required this.contentPadding,
    required this.gap,
  });

  final double height;
  final double radius;
  final double fontSize;
  final EdgeInsets contentPadding;

  /// 相邻两个输入域之间的间距（原型 `.login-card label` 的 `margin-bottom`）。
  final double gap;

  /// 按形态取输入域尺寸（原型 `index.css:496-499, 993-1011`）。
  static AuthFieldMetrics of(AuthViewportMode mode) {
    return switch (mode) {
      AuthViewportMode.shortLandscape => const AuthFieldMetrics(
        height: MobileLayoutTokens.loginShortLandscapeFieldHeight,
        radius: 16,
        fontSize: AppTypography.bodyMedium,
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        gap: 7,
      ),
      AuthViewportMode.tablet ||
      AuthViewportMode.tabletLandscape => const AuthFieldMetrics(
        height: MobileLayoutTokens.loginTabletFieldHeight,
        radius: 18,
        fontSize: AppTypography.loginTabletInput,
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        gap: 12,
      ),
      _ => const AuthFieldMetrics(
        height: MobileLayoutTokens.minimumTarget,
        radius: 16,
        fontSize: AppTypography.bodyMedium,
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        gap: 9,
      ),
    };
  }
}

/// 平板横屏分栏左侧的环境影像（原型 `AuthArt`，`App.tsx:687-692`）。
///
/// 影像本身是照片，浅态按 `light.css` 的约定「photo scrims stay dark so
/// imagery keeps its color」只做同族遮罩，不再叠一层纸色雾。
class AuthArtPane extends StatelessWidget {
  const AuthArtPane({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final photoPalette = MobileEnvPalette.dark;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    // 原型 `.login-art-copy h2` 是 clamp(38px, 4.4vw, 56px)。
    final headlineSize =
        (viewportWidth * 0.044)
            .clamp(
              AppTypography.loginArtTitleMin,
              AppTypography.loginArtTitleMax,
            )
            .toDouble();
    return Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(child: BundledWallpaperPoster()),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              // 影像底图恒用暗色底部压色渐变（上清透、下托字），避免浅色模式叠白雾把画面洗白。
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.45, 1.0],
                colors: [
                  Colors.transparent,
                  photoPalette.stage.withValues(alpha: 0.22),
                  photoPalette.stage.withValues(alpha: 0.78),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(48, 24, 48, 56),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const MobileLoginBrandMark(),
                    const SizedBox(height: 22),
                    Text(
                      l10n.loginTabletArtHeadline,
                      style: TextStyle(
                        color: photoPalette.ink,
                        fontFamily: AppTypography.serifFamily,
                        fontFamilyFallback: AppTypography.serifFamilyFallback,
                        fontSize: headlineSize,
                        fontWeight: FontWeight.w400,
                        height: 1.05,
                        letterSpacing: -0.02 * headlineSize,
                        shadows: [
                          Shadow(
                            color: photoPalette.stage.withValues(alpha: 0.45),
                            blurRadius: 18,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Text(
                        l10n.loginTabletArtDescription,
                        style: TextStyle(
                          color: photoPalette.inkMuted,
                          fontFamily: AppTypography.mobileFontFamily,
                          fontSize: AppTypography.loginArtDescription,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 平板横屏的左影像 / 右表单分栏（原型 `.login-split`，`index.css:1018-1033`）。
///
/// 右栏 `minmax(420px, 540px)`，表单卡 `width: min(420px, 86%)`；卡本身在分栏
/// 下没有底、描边与模糊，所以这里只提供栏位与居中滚动容器。
class AuthSplitLayout extends StatelessWidget {
  const AuthSplitLayout({required this.form, super.key});

  final Widget form;

  @override
  Widget build(BuildContext context) {
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final formWidth =
        (viewportWidth * 0.46)
            .clamp(
              MobileLayoutTokens.loginTabletSplitMinFormWidth,
              MobileLayoutTokens.loginTabletSplitMaxFormWidth,
            )
            .toDouble();
    return Row(
      children: [
        const Expanded(child: AuthArtPane()),
        SizedBox(
          width: formWidth,
          child: ColoredBox(
            color: authShadeColor(context),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 36,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: MobileLayoutTokens.loginTabletSplitMinFormWidth,
                    ),
                    child: form,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 认证屏的非分栏卡片外壳（原型 `.login-card`，`index.css:492, 994-1013`）。
///
/// 底色是 `--shade` 的 160° 渐变（86% → 90%）加 28px 背景模糊；分栏形态下
/// 原型显式把卡片改成无底无描边无模糊，因此只留内边距。
class AuthCardSurface extends StatelessWidget {
  const AuthCardSurface({required this.mode, required this.child, super.key});

  final AuthViewportMode mode;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (mode.isTabletLandscape) {
      return Padding(
        padding: MobileLayoutTokens.loginTabletSplitCardPadding,
        child: child,
      );
    }
    final env = context.env;
    final shade = authShadeColor(context);
    final cardRadius =
        mode.isTablet
            ? MobileLayoutTokens.loginTabletCardRadius
            : MobileLayoutTokens.loginCardRadius;
    final cardPadding =
        mode.isShortLandscape
            ? MobileLayoutTokens.loginShortLandscapeCardPadding
            : mode.isTablet
            ? MobileLayoutTokens.loginTabletCardPadding
            : MobileLayoutTokens.loginPhoneCardPadding;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    if (solidSurface) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: env.surfaceGlass,
          borderRadius: BorderRadius.all(Radius.circular(cardRadius)),
          border: Border.fromBorderSide(BorderSide(color: env.line12)),
        ),
        child: Padding(padding: cardPadding, child: child),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(cardRadius),
      child: MobileEnvBlur(
        sigma: 28,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                shade.withValues(alpha: 0.86),
                shade.withValues(alpha: 0.90),
              ],
            ),
            borderRadius: BorderRadius.all(Radius.circular(cardRadius)),
            border: Border.fromBorderSide(BorderSide(color: env.line13)),
            boxShadow: [
              BoxShadow(
                color: env.elevShadow,
                blurRadius: 70,
                offset: const Offset(0, 30),
              ),
            ],
          ),
          child: Padding(padding: cardPadding, child: child),
        ),
      ),
    );
  }
}

/// 认证屏输入域（原型 `.login-card label` + `input`，`index.css:496-498`）。
///
/// 与通用 Material 输入框的差别只有两处，但都是浅态崩坏点：底色必须跟随
/// `--shade` 家族（浅态是 90% 纯白，暗态是 7.5% 提亮叠加），聚焦态必须是
/// 「容器描边换成强调墨 + 外扩 3px 光环」而不是把裸 input 描边加粗。
class AuthMobileField extends StatefulWidget {
  const AuthMobileField({
    required this.controller,
    required this.metrics,
    this.fieldKey,
    this.focusNode,
    this.hintText,
    this.obscureText = false,
    this.enabled = true,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.enableSuggestions = false,
    this.autocorrect = false,
    this.inputFormatters,
    this.autofillHints,
    this.maxLength,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.suffix,
    super.key,
  });

  final TextEditingController controller;
  final AuthFieldMetrics metrics;
  final Key? fieldKey;
  final FocusNode? focusNode;
  final String? hintText;
  final bool obscureText;
  final bool enabled;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final bool enableSuggestions;
  final bool autocorrect;
  final List<TextInputFormatter>? inputFormatters;
  final List<String>? autofillHints;
  final int? maxLength;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;

  @override
  State<AuthMobileField> createState() => _AuthMobileFieldState();
}

class _AuthMobileFieldState extends State<AuthMobileField> {
  FocusNode? _ownedFocusNode;

  FocusNode get _focusNode =>
      widget.focusNode ?? (_ownedFocusNode ??= FocusNode());

  @override
  void dispose() {
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final radius = BorderRadius.circular(widget.metrics.radius);
    final baseBorder = _AuthHaloInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: env.line10),
    );
    // 浅态输入域是 90% 纯白（`light.css:171`）；暗态沿用 7.5% 提亮叠加。
    final fill =
        isLight ? env.surfaceGlass : env.surfaceTint.withValues(alpha: 0.075);
    // 外环仅以描边形式绘于输入槽外缘，避免 `BoxShadow(spreadRadius)` 穿透半透明内底
    // 且不会把下方的校验提示文字包进聚焦框里。
    final focusHaloAlpha = isLight ? 0.16 : 0.24;
    final errorHaloAlpha = isLight ? 0.16 : 0.22;
    return TextFormField(
      key: widget.fieldKey,
      controller: widget.controller,
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      obscureText: widget.obscureText,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      enableSuggestions: widget.enableSuggestions,
      autocorrect: widget.autocorrect,
      inputFormatters: widget.inputFormatters,
      autofillHints: widget.autofillHints,
      maxLength: widget.maxLength,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      style: TextStyle(
        color: env.ink,
        fontFamily: AppTypography.mobileFontFamily,
        fontSize: widget.metrics.fontSize,
      ),
      decoration: InputDecoration(
        hintText: widget.hintText,
        hintStyle: TextStyle(color: env.white70.withValues(alpha: 0.6)),
        filled: true,
        fillColor: fill,
        isDense: true,
        constraints: BoxConstraints(minHeight: widget.metrics.height),
        contentPadding: widget.metrics.contentPadding,
        enabledBorder: baseBorder,
        border: baseBorder,
        focusedBorder: baseBorder.copyWith(
          borderSide: BorderSide(color: env.accentInk, width: 1.25),
          haloColor: env.accentInk.withValues(alpha: focusHaloAlpha),
          haloWidth: 3,
        ),
        errorBorder: baseBorder.copyWith(
          borderSide: BorderSide(color: env.statusDanger),
        ),
        focusedErrorBorder: baseBorder.copyWith(
          borderSide: BorderSide(color: env.statusDanger, width: 1.25),
          haloColor: env.statusDanger.withValues(alpha: errorHaloAlpha),
          haloWidth: 3,
        ),
        errorStyle: TextStyle(
          color: env.statusDanger,
          fontFamily: AppTypography.mobileFontFamily,
          fontSize: AppTypography.labelSmall,
          height: 1.4,
        ),
        counterText: '',
        suffixIcon: widget.suffix,
        suffixIconConstraints: const BoxConstraints(
          minWidth: 40,
          minHeight: 40,
        ),
      ),
    );
  }
}

/// 仅在输入槽外缘绘制聚焦光环的圆角描边，避免渗透内部半透明底色或误包校验文案。
class _AuthHaloInputBorder extends OutlineInputBorder {
  const _AuthHaloInputBorder({
    super.borderSide = const BorderSide(),
    super.borderRadius = const BorderRadius.all(Radius.circular(4)),
    this.haloColor,
    this.haloWidth = 0,
  });

  final Color? haloColor;
  final double haloWidth;

  @override
  _AuthHaloInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
    Color? haloColor,
    double? haloWidth,
  }) {
    return _AuthHaloInputBorder(
      borderSide: borderSide ?? this.borderSide,
      borderRadius: borderRadius ?? this.borderRadius,
      haloColor: haloColor ?? this.haloColor,
      haloWidth: haloWidth ?? this.haloWidth,
    );
  }

  @override
  _AuthHaloInputBorder scale(double t) {
    return _AuthHaloInputBorder(
      borderSide: borderSide.scale(t),
      borderRadius: borderRadius * t,
      haloColor: haloColor,
      haloWidth: haloWidth * t,
    );
  }

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is _AuthHaloInputBorder) {
      return _AuthHaloInputBorder(
        borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
        borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
        haloColor: Color.lerp(a.haloColor, haloColor, t),
        haloWidth: lerpDouble(a.haloWidth, haloWidth, t) ?? haloWidth,
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) {
    if (b is _AuthHaloInputBorder) {
      return _AuthHaloInputBorder(
        borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
        borderRadius: BorderRadius.lerp(borderRadius, b.borderRadius, t)!,
        haloColor: Color.lerp(haloColor, b.haloColor, t),
        haloWidth: lerpDouble(haloWidth, b.haloWidth, t) ?? haloWidth,
      );
    }
    return super.lerpTo(b, t);
  }

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    if (haloColor != null && haloWidth > 0) {
      final outerRRect = borderRadius
          .resolve(textDirection)
          .toRRect(rect)
          .inflate(haloWidth / 2);
      final haloPaint =
          Paint()
            ..color = haloColor!
            ..style = PaintingStyle.stroke
            ..strokeWidth = haloWidth;
      canvas.drawRRect(outerRRect, haloPaint);
    }
    super.paint(
      canvas,
      rect,
      gapStart: gapStart,
      gapExtent: gapExtent,
      gapPercentage: gapPercentage,
      textDirection: textDirection,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is _AuthHaloInputBorder &&
        super == other &&
        other.haloColor == haloColor &&
        other.haloWidth == haloWidth;
  }

  @override
  int get hashCode => Object.hash(super.hashCode, haloColor, haloWidth);
}

/// 认证屏主行动钮（原型 `.login-enter`，`index.css:499, 991, 999`）。
///
/// 原型的 `arrow` 字形朝左（返回），因此在主按钮里整体水平镜像。
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    required this.label,
    required this.onPressed,
    required this.mode,
    this.icon = OmniIcons.arrow,
    this.busy = false,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final AuthViewportMode mode;
  final OmniIconsData? icon;
  final bool busy;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final height =
        mode.isShortLandscape
            ? MobileLayoutTokens.loginShortLandscapeButtonHeight
            : mode.isTablet
            ? MobileLayoutTokens.loginTabletFieldHeight
            : MobileLayoutTokens.minimumTarget;
    final radius = mode.isTablet ? 18.0 : 16.0;
    final fontSize =
        mode.isTablet
            ? AppTypography.loginTabletButton
            : AppTypography.labelMedium;
    return FilledButton(
      key: buttonKey,
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: env.actionFill,
        foregroundColor: env.actionFillInk,
        disabledBackgroundColor: env.actionFill.withValues(alpha: 0.45),
        disabledForegroundColor: env.actionFillInk,
        minimumSize: Size.fromHeight(height),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
      child:
          busy
              ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: env.actionFillInk,
                ),
              )
              : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 英文或大字号长按钮文案需由 Flexible 承接约束，避免撑破登录/引导卡片横向边界。
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.mobileFontFamily,
                        fontSize: fontSize,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (icon != null) ...[
                    const SizedBox(width: 7),
                    if (icon == OmniIcons.arrow)
                      Transform.scale(
                        scaleX: -1.0,
                        scaleY: 1.0,
                        child: OmniIcon(
                          icon: icon!,
                          size: 16,
                          color: env.actionFillInk,
                        ),
                      )
                    else
                      OmniIcon(icon: icon!, size: 16, color: env.actionFillInk),
                  ],
                ],
              ),
    );
  }
}

/// 认证屏次级文字动作（原型 `.setup-advanced`，`index.css:798`）。
///
/// 透明底、弱化墨色、`min-height: 34`，展开/收起箭头随状态旋转。
class AuthTextLinkButton extends StatelessWidget {
  const AuthTextLinkButton({
    required this.label,
    required this.onPressed,
    this.icon = OmniIcons.chevron,
    this.trailingIcon = false,
    this.expanded,
    this.fontSize = AppTypography.labelSmall,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final OmniIconsData? icon;

  /// 图标放在文案之后（展开/收起语义）而不是之前。
  final bool trailingIcon;

  /// 非空时按展开态把图标旋转 90°。
  final bool? expanded;

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final glyph =
        icon == null
            ? null
            : Transform.rotate(
              angle: (expanded ?? false) ? 1.5708 : 0,
              child: OmniIcon(icon: icon!, size: 14, color: env.inkMuted),
            );
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: env.inkMuted,
        backgroundColor: Colors.transparent,
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: TextStyle(
          fontFamily: AppTypography.mobileFontFamily,
          fontSize: fontSize,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!trailingIcon && glyph != null) ...[
            glyph,
            const SizedBox(width: 4),
          ],
          Text(label),
          if (trailingIcon && glyph != null) ...[
            const SizedBox(width: 4),
            glyph,
          ],
        ],
      ),
    );
  }
}

/// 认证屏的次级描边按钮（原型 `.ghost-square-btn`，`index.css:512`）。
class AuthGhostButton extends StatelessWidget {
  const AuthGhostButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final OmniIconsData? icon;
  final bool busy;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return SizedBox(
      width: double.infinity,
      child: TextButton(
        key: buttonKey,
        onPressed: busy ? null : onPressed,
        style: TextButton.styleFrom(
          foregroundColor: env.ink,
          backgroundColor: env.surfaceTint.withValues(alpha: 0.07),
          minimumSize: const Size.fromHeight(46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: env.line10),
          ),
          textStyle: const TextStyle(
            fontFamily: AppTypography.mobileFontFamily,
            fontSize: AppTypography.labelSmall,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (busy)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: env.ink,
                ),
              )
            else if (icon != null)
              OmniIcon(icon: icon!, size: 17, color: env.ink),
            const SizedBox(width: 7),
            Text(label),
          ],
        ),
      ),
    );
  }
}

/// 卡片内的分组眉标（原型 `.notif-group-label.card-label`）。
class AuthGroupLabel extends StatelessWidget {
  const AuthGroupLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 2),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: env.groupLabelInk,
          fontFamily: AppTypography.mobileFontFamily,
          fontSize: AppTypography.labelFloor,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.4,
        ),
      ),
    );
  }
}

/// 认证屏的分段选择器（原型 `.segmented` 在 `.login-card` 内的变体）。
///
/// 底是 `--shade` 72% 加 22px 模糊，选中段是强调色实底配深墨字。
class AuthSegmented extends StatelessWidget {
  const AuthSegmented({
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    super.key,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 7),
      child: Align(
        alignment: Alignment.centerLeft,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: env.segmentBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: env.segmentBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var index = 0; index < labels.length; index++)
                  Padding(
                    padding: EdgeInsets.only(left: index == 0 ? 0 : 4),
                    child: _AuthSegmentButton(
                      label: labels[index],
                      selected: index == selectedIndex,
                      onTap: () => onChanged(index),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthSegmentButton extends StatelessWidget {
  const _AuthSegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 66, minHeight: 40),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? env.segmentActiveBg : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              boxShadow:
                  selected
                      ? <BoxShadow>[
                        BoxShadow(
                          color: env.pillGlow,
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                      : const <BoxShadow>[],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? env.segmentActiveInk : env.inkMuted,
                    fontFamily: AppTypography.mobileFontFamily,
                    fontSize: AppTypography.labelMedium,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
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

/// 认证屏的勾选行，替代原生 `CheckboxListTile`。
class AuthCheckRow extends StatelessWidget {
  const AuthCheckRow({
    required this.value,
    required this.label,
    required this.onChanged,
    this.rowKey,
    super.key,
  });

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;
  final Key? rowKey;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Semantics(
      key: rowKey,
      checked: value,
      button: true,
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 20,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color:
                          value
                              ? env.actionFill
                              : env.surfaceTint.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: value ? env.actionFill : env.line25,
                      ),
                    ),
                    child:
                        value
                            ? OmniIcon(
                              icon: OmniIcons.check,
                              size: 14,
                              color: env.actionFillInk,
                            )
                            : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: env.ink,
                      fontFamily: AppTypography.mobileFontFamily,
                      fontSize: AppTypography.bodyMedium,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 认证屏的提示条（连接失败、地址非法等），沿用环境表的危险/警示角色。
class AuthNoticeBanner extends StatelessWidget {
  const AuthNoticeBanner({
    required this.message,
    this.warning = false,
    super.key,
  });

  final String message;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final color = warning ? env.statusWarning : env.statusDanger;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OmniIcon(icon: OmniIcons.key, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: color,
                  fontFamily: AppTypography.mobileFontFamily,
                  fontSize: AppTypography.bodySmall,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 卡片标题（原型 `.login-card h1`：Instrument Serif 400，字号随形态）。
class AuthCardTitle extends StatelessWidget {
  const AuthCardTitle({required this.label, required this.mode, super.key});

  final String label;
  final AuthViewportMode mode;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final fontSize = switch (mode) {
      AuthViewportMode.shortLandscape => AppTypography.loginCompactTitle,
      AuthViewportMode.tablet => AppTypography.loginTabletTitle,
      AuthViewportMode.tabletLandscape =>
        AppTypography.loginTabletLandscapeTitle,
      _ => AppTypography.headlineLarge,
    };
    return Text(
      label,
      textAlign: mode.isTabletLandscape ? TextAlign.start : TextAlign.center,
      style: TextStyle(
        color: env.ink,
        fontFamily: AppTypography.serifFamily,
        fontFamilyFallback: AppTypography.serifFamilyFallback,
        fontSize: fontSize,
        fontWeight: FontWeight.w400,
        height: 1.05,
      ),
    );
  }
}

/// 卡片副标题（原型 `.login-card > p`）。
class AuthCardDescription extends StatelessWidget {
  const AuthCardDescription({
    required this.label,
    required this.mode,
    super.key,
  });

  final String label;
  final AuthViewportMode mode;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    // 登录页遵循原型自身的墨色透明度；通用 inkMuted 在暗态刻意加深，不能直接复用。
    final mutedInk =
        env.brightness == Brightness.dark
            ? env.ink.withValues(alpha: 0.62)
            : env.inkMuted;
    return Text(
      label,
      textAlign: mode.isTabletLandscape ? TextAlign.start : TextAlign.center,
      style: TextStyle(
        color: mutedInk,
        fontFamily: AppTypography.mobileFontFamily,
        fontSize:
            mode.isTablet ? AppTypography.bodyLarge : AppTypography.labelSmall,
        height: 1.5,
      ),
    );
  }
}

/// 卡片底部小字（原型 `.login-card > small`）。
class AuthCardFootnote extends StatelessWidget {
  const AuthCardFootnote({required this.label, required this.mode, super.key});

  final String label;
  final AuthViewportMode mode;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Text(
      label,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: env.ink.withValues(alpha: 0.38),
        fontFamily: AppTypography.mobileFontFamily,
        fontSize:
            mode.isTablet
                ? AppTypography.labelMedium
                : AppTypography.labelSmall,
        letterSpacing: 0.6,
      ),
    );
  }
}
