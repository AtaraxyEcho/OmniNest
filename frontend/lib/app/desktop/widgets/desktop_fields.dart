import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart'
    show LengthLimitingTextInputFormatter, TextInputFormatter;

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/window/window_chrome_controller.dart';

/// 输入框表面：面板里用 `raise`，页面（首启向导）里用页面底色。
enum DesktopFieldTone { panel, page }

/// 桌面输入框（样例 `.field` / `.sf`）。
///
/// 不复用 `OmniTextField`：那套的边框、填充与焦点环都取自
/// `AppThemePalette`，放进桌面皮肤会出现另一套底色与 1px 焦点内描边。
/// 这里只保留桌面需要的视觉：常规、聚焦（accent 描边 + 4px / 18% 外环 +
/// raise2 底色）、出错（`#e57a74` 描边 + `.sf-err` 文案），以及样例
/// `.sf` 的装饰族（label 12/500、helper/err 11.5、必填、计数）。
class DesktopTextField extends StatefulWidget {
  const DesktopTextField({
    required this.controller,
    this.label,
    this.hint,
    this.helper,
    this.error,
    this.required = false,
    this.maxLength,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.counterBuilder,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.prefixIcon,
    this.labelIcon,
    this.trailing,
    this.width,
    this.height = 40,
    this.tone = DesktopFieldTone.panel,
    this.maxLines = 1,
    this.enabled = true,
    this.selectAllOnFocus = false,
    this.obscure = false,
    this.focusNode,
    this.keyName,
    this.focusRing = true,
    this.clearable = false,
    this.hasError = false,
    super.key,
  });

  final TextEditingController controller;

  /// 样例 `.sf > label` / `.field > label`：字段上方的 12/500 标签。
  final String? label;

  /// 空值占位（样例 `placeholder`，如 `2024` / `2h 14m` / `8.0`）。
  final String? hint;

  /// 样例 `.sf-hint`：常态辅助行 11.5。
  final String? helper;

  /// 样例 `.sf.bad` + `.sf-err`：出错时描边转 `#e57a74` 并显示该文案。
  final String? error;

  /// 必填标记，跟在 [label] 之后。
  final bool required;

  /// 样例 `maxLength={4}`：只截断输入，不画 Material 字数计数器。
  final int? maxLength;

  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;

  /// 自带计数的自定义文案（样例 `· {n} lines`），入参是当前文本。
  final String Function(String text)? counterBuilder;

  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final IconData? prefixIcon;

  /// 字段标签前的图标（首启表单样例 `.sf > label svg`）。
  final IconData? labelIcon;

  /// 尾部控件（密码可见性开关等），与 [prefixIcon] 互不影响。
  final Widget? trailing;
  final double? width;

  /// 样例 `.field` 默认 40；`.sf`（Setup）是 36，调用方自己传。
  final double height;

  /// 面板里底色抬一档（`raise` / 聚焦 `raise2`）；页面上用 `bg`。
  final DesktopFieldTone tone;

  /// 大于 1 时按多行输入排版：内容顶对齐、占满 [height] 并在内部滚动。
  final int maxLines;

  final bool enabled;

  /// 重命名时选中原名，避免用户先要手动全选。
  final bool selectAllOnFocus;

  /// 密码输入：隐藏字符并禁用自动纠错/联想。
  final bool obscure;

  /// 外部焦点节点：表单需要在校验失败时把焦点送到第一个出错字段。
  final FocusNode? focusNode;

  /// 供测试定位（`find.byKey(ValueKey('...'))`）。
  final String? keyName;

  /// 是否在聚焦时于边框外侧绘制镂空聚焦光环；工具栏紧凑筛选框可传 false。
  final bool focusRing;

  /// 搜索栏在有内容且未传 [trailing] 时自动展示一键清空 `×` 按钮。
  final bool clearable;

  /// 仅标红边框而不额外占行显示错误文案（用于表格/配置行内校验，避免外包双边框）。
  final bool hasError;

  @override
  State<DesktopTextField> createState() => _DesktopTextFieldState();
}

class _DesktopTextFieldState extends State<DesktopTextField>
    with WidgetsBindingObserver {
  FocusNode? _internalFocus;
  bool _lifecycleFocused = true;
  bool _windowFocused = true;

  FocusNode get _focus => widget.focusNode ?? (_internalFocus ??= FocusNode());

  bool get _effectiveWindowFocused =>
      _lifecycleFocused && desktopWindowFocusedNotifier.value;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    desktopWindowFocusedNotifier.addListener(_onNativeFocusChanged);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _lifecycleFocused =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _windowFocused = _effectiveWindowFocused;
    _focus.addListener(_onFocusChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Windows 窗口失焦（点击外界或切去其他程序）时暂停光标闪烁定时器，
    // 防止后台窗体每 500ms 持续向全窗 BackdropFilter 提交重绘帧诱发黑闪。
    _lifecycleFocused = state == AppLifecycleState.resumed;
    _syncWindowFocused();
  }

  void _onNativeFocusChanged() {
    _syncWindowFocused();
  }

  void _syncWindowFocused() {
    final focused = _effectiveWindowFocused;
    if (focused != _windowFocused && mounted) {
      setState(() => _windowFocused = focused);
    }
  }

  @override
  void didUpdateWidget(DesktopTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _internalFocus)?.removeListener(_onFocusChanged);
      _focus.addListener(_onFocusChanged);
      setState(() {});
    }
  }

  void _onFocusChanged() {
    if (_focus.hasFocus && widget.selectAllOnFocus) {
      widget.controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.controller.text.length,
      );
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    desktopWindowFocusedNotifier.removeListener(_onNativeFocusChanged);
    (widget.focusNode ?? _internalFocus)?.removeListener(_onFocusChanged);
    _internalFocus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final decorated = _decorate(skin, _field(skin));
    if (widget.width == null) {
      return decorated;
    }
    return SizedBox(width: widget.width, child: decorated);
  }

  Widget _field(DesktopSkin skin) {
    final focused = _focus.hasFocus;
    final multiline = widget.maxLines > 1;
    final page = widget.tone == DesktopFieldTone.page;
    final radius = BorderRadius.circular(
      page ? DesktopMetrics.radiusIconButton : DesktopMetrics.radiusButton,
    );
    final controlStyle = DesktopControlSurfaceStyle.resolve(context);
    final onCard = DesktopSurfaceContext.isOnCardSurface(context);
    final fill =
        controlStyle.onWallpaper
            ? controlStyle.fill
            : (page
                ? skin.bg
                : (onCard && !skin.isDark ? controlStyle.fill : skin.raise));
    final fillFocused =
        controlStyle.onWallpaper
            ? controlStyle.focusFill
            : (page
                ? skin.bg2
                : (onCard && !skin.isDark
                    ? controlStyle.focusFill
                    : skin.raise2));
    final textColor = controlStyle.onWallpaper ? controlStyle.text : skin.text;
    final hintColor =
        controlStyle.onWallpaper ? controlStyle.textMuted : skin.text3;
    final accentColor = controlStyle.accent;
    final bad = widget.hasError || widget.error != null;
    final idleLine =
        controlStyle.onWallpaper ? controlStyle.border : skin.line2;
    final lineColor = bad ? skin.bad : idleLine;
    final borderColor =
        !widget.enabled
            ? (controlStyle.onWallpaper
                ? controlStyle.border.withValues(alpha: 0.5)
                : skin.line)
            : (focused && !bad ? accentColor : lineColor);
    final motionDuration = MotionToken.reduced(
      context,
      const Duration(milliseconds: 200),
    );
    // 将圆角底色、1px 边框与外侧镂空聚焦光环统一绘制在同一个外层容器上，
    // 内部 TextField 透明无边框并在单行时垂直居中撑满容器，彻底消除底部断层，
    // 1:1 对齐样例 desktop.css:105-106。
    final Widget innerContainer = AnimatedContainer(
      duration: motionDuration,
      curve: Curves.easeOut,
      height: widget.height,
      alignment: multiline ? Alignment.topLeft : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: focused ? fillFocused : fill,
        borderRadius: radius,
        border: Border.all(color: borderColor, width: 1),
        boxShadow: controlStyle.surfaceShadows,
      ),
      child:
          multiline
              ? TextField(
                key:
                    widget.keyName == null
                        ? null
                        : ValueKey<String>(widget.keyName!),
                controller: widget.controller,
                focusNode: _focus,
                enabled: widget.enabled,
                autofocus: widget.autofocus,
                showCursor: _windowFocused,
                obscureText: widget.obscure,
                autocorrect: !widget.obscure,
                enableSuggestions: !widget.obscure,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                style: DesktopType.field(textColor),
                cursorColor: accentColor,
                maxLines: null,
                minLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                maxLength: widget.maxLength,
                keyboardType: widget.keyboardType,
                textInputAction: widget.textInputAction,
                buildCounter:
                    (
                      _, {
                      required int currentLength,
                      required bool isFocused,
                      required int? maxLength,
                    }) => null,
                inputFormatters: [
                  ...?widget.inputFormatters,
                  if (widget.maxLength != null)
                    LengthLimitingTextInputFormatter(widget.maxLength),
                ],
                decoration: InputDecoration(
                  isDense: true,
                  visualDensity: VisualDensity.standard,
                  constraints: const BoxConstraints(),
                  filled: false,
                  fillColor: Colors.transparent,
                  hintText: widget.hint,
                  hintStyle: DesktopType.field(hintColor),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                ),
              )
              : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (widget.prefixIcon != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 11, right: 7),
                      child: Icon(
                        widget.prefixIcon,
                        size: 15,
                        color: hintColor,
                      ),
                    )
                  else
                    const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      key:
                          widget.keyName == null
                              ? null
                              : ValueKey<String>(widget.keyName!),
                      controller: widget.controller,
                      focusNode: _focus,
                      enabled: widget.enabled,
                      autofocus: widget.autofocus,
                      showCursor: _windowFocused,
                      obscureText: widget.obscure,
                      autocorrect: !widget.obscure,
                      enableSuggestions: !widget.obscure,
                      onChanged: widget.onChanged,
                      onSubmitted: widget.onSubmitted,
                      style: DesktopType.field(textColor).copyWith(
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                      strutStyle: StrutStyle.fromTextStyle(
                        DesktopType.field(textColor),
                        forceStrutHeight: true,
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                      cursorColor: accentColor,
                      maxLines: 1,
                      minLines: 1,
                      textAlignVertical: TextAlignVertical.center,
                      maxLength: widget.maxLength,
                      keyboardType: widget.keyboardType,
                      textInputAction: widget.textInputAction,
                      buildCounter:
                          (
                            _, {
                            required int currentLength,
                            required bool isFocused,
                            required int? maxLength,
                          }) => null,
                      inputFormatters: [
                        ...?widget.inputFormatters,
                        if (widget.maxLength != null)
                          LengthLimitingTextInputFormatter(widget.maxLength),
                      ],
                      // 必须显式重置 constraints，防止继承全局 InputDecorationTheme 的
                      // minHeight（36/44）导致 isCollapsed 输入框被撑高且文本贴顶。
                      decoration: InputDecoration(
                        isCollapsed: true,
                        isDense: true,
                        visualDensity: VisualDensity.standard,
                        constraints: const BoxConstraints(),
                        filled: false,
                        fillColor: Colors.transparent,
                        hintText: widget.hint,
                        hintStyle: DesktopType.field(hintColor).copyWith(
                          leadingDistribution: TextLeadingDistribution.even,
                        ),
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  if (widget.trailing != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 4, right: 6),
                      child: widget.trailing,
                    )
                  else if (widget.clearable && widget.enabled)
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: widget.controller,
                      builder: (context, value, _) {
                        if (value.text.isEmpty) {
                          return const SizedBox(width: 12);
                        }
                        return MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              widget.controller.clear();
                              widget.onChanged?.call('');
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 6,
                              ),
                              child: Icon(
                                DesktopIcons.close,
                                size: 13,
                                color: hintColor,
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  else
                    const SizedBox(width: 12),
                ],
              ),
    );
    final Widget surfaceChild =
        controlStyle.useGlassBlur
            ? DesktopGlassSurface(
              borderRadius: radius,
              blur: controlStyle.blur,
              saturation: controlStyle.saturation,
              child: innerContainer,
            )
            : innerContainer;
    final field = TweenAnimationBuilder<double>(
      tween: Tween<double>(end: (widget.focusRing && focused) ? 1.0 : 0.0),
      duration: motionDuration,
      curve: Curves.easeOut,
      builder: (context, t, child) {
        final shadows =
            t <= 0.001
                ? const <BoxShadow>[]
                : [
                  BoxShadow(
                    color:
                        bad
                            ? skin.bad.withValues(alpha: 0.18 * t)
                            : skin.accent.withValues(alpha: 0.18 * t),
                    blurRadius: 0,
                    spreadRadius: 4,
                  ),
                ];
        return DesktopOutsetShadow(
          borderRadius: radius,
          shadows: shadows,
          child: child!,
        );
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: widget.enabled ? () => _focus.requestFocus() : null,
        child: surfaceChild,
      ),
    );
    return field;
  }

  /// 样例 `.field` / `.sf` 的竖排装饰：label（含必填/计数）+ 输入 + 辅助行。
  /// 三个槽都为空时保持原有单框布局，工具栏里的紧凑输入不受影响。
  Widget _decorate(DesktopSkin skin, Widget field) {
    final counter = widget.counterBuilder;
    final message = widget.error ?? widget.helper;
    final hasLabelRow = widget.label != null || counter != null;
    if (!hasLabelRow && message == null) {
      return field;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasLabelRow) ...[
          Row(
            children: [
              Expanded(
                child:
                    widget.label == null
                        ? const SizedBox.shrink()
                        : Row(
                          children: [
                            if (widget.labelIcon != null) ...[
                              Icon(
                                widget.labelIcon,
                                size: 14,
                                color: skin.text2,
                              ),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                widget.label!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.fieldLabel(skin.text2),
                              ),
                            ),
                            if (widget.required) ...[
                              const SizedBox(width: 2),
                              Text(
                                '*',
                                style: DesktopType.fieldLabel(skin.bad),
                              ),
                            ],
                          ],
                        ),
              ),
              if (counter != null)
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: widget.controller,
                  builder:
                      (context, value, _) => Text(
                        counter(value.text),
                        style: DesktopType.fieldHint(skin.text3),
                      ),
                ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        field,
        if (message != null) ...[
          const SizedBox(height: 5),
          Text(
            message,
            style: DesktopType.fieldHint(
              widget.error != null ? skin.bad : skin.text3,
            ),
          ),
        ],
      ],
    );
  }
}
