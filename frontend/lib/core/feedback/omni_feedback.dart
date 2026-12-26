import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/severity_colors.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:toastification/toastification.dart';

/// 透出挂载 Wrapper 所需的类型，消费方只需导入本门面。
export 'package:toastification/toastification.dart' show ToastificationWrapper;

/// 全局瞬时反馈分级。
enum OmniFeedbackSeverity { info, success, warning, error }

/// 三端统一反馈卡片最大宽度（对齐桌面端 `DesktopToasts` `maxWidth: 420` + 两侧 16dp 安全边距）。
const double _kFeedbackMaxWidth = 420;
const double _kFeedbackItemWidth = 452;

/// 同屏最多同时存留的反馈条数量，超出时移除最旧一条。
const int _kFeedbackLimit = 3;

final ToastificationConfig omniFeedbackToastConfig = ToastificationConfig(
  alignment: AlignmentDirectional.topCenter,
  itemWidth: _kFeedbackItemWidth,
  maxToastLimit: _kFeedbackLimit,
  animationDuration: const Duration(milliseconds: 260),
  maxTitleLines: 3,
  maxDescriptionLines: 2,
  // 顶部锚定，键盘弹出与底部弹窗均不会遮挡或顶走提示条。
  applyMediaQueryViewInsets: false,
);

const Duration _infoAutoClose = Duration(seconds: 2);
const Duration _errorAutoClose = Duration(seconds: 4);
const Duration _actionAutoClose = Duration(seconds: 6);
const Duration _mobileInfoAutoClose = Duration(milliseconds: 3200);
const Duration _mobileErrorAutoClose = Duration(milliseconds: 4800);
const Duration _mobileActionAutoClose = Duration(milliseconds: 5600);
const Duration _mobileDedupWindow = Duration(milliseconds: 1200);

String _lastMobileToastMsg = '';
int _lastMobileToastAtMs = 0;

/// 活动反馈注册表：key = severity|message|actionLabel。
/// 依赖插入顺序维护「最旧」语义，展示前先剔除已自然消失的条目。
final Map<String, ToastificationItem> _activeFeedback = {};

DesktopToastKind _desktopToastKind(OmniFeedbackSeverity severity) =>
    switch (severity) {
      OmniFeedbackSeverity.info => DesktopToastKind.info,
      OmniFeedbackSeverity.success => DesktopToastKind.success,
      OmniFeedbackSeverity.warning => DesktopToastKind.warn,
      OmniFeedbackSeverity.error => DesktopToastKind.error,
    };

Duration _resolveAutoClose(
  OmniFeedbackSeverity severity,
  bool hasAction,
  Duration? override, {
  bool hostedMobile = false,
}) {
  if (override != null) {
    return override;
  }
  if (hostedMobile) {
    if (hasAction) {
      return _mobileActionAutoClose;
    }
    return severity == OmniFeedbackSeverity.error ||
            severity == OmniFeedbackSeverity.warning
        ? _mobileErrorAutoClose
        : _mobileInfoAutoClose;
  }
  if (hasAction) {
    return _actionAutoClose;
  }
  return severity == OmniFeedbackSeverity.error
      ? _errorAutoClose
      : _infoAutoClose;
}

void _pruneStaleFeedback() {
  _activeFeedback.removeWhere(
    (key, item) => toastification.findToastificationItem(item.id) == null,
  );
}

/// 全局瞬时反馈入口：三端统一采用桌面端磨砂玻璃 Toast 视觉语言（语义圆标 +
/// 高对比文案 + 可选动作胶囊 + 关闭按钮 + 底部 2px 倒计时生命条）。
///
/// - 桌面主壳内检测到 [DesktopToastScope] 时路由至 [showDesktopToast]；
/// - 平板、手机及桌面未入壳页面（登录/引导等）统一悬停在顶部正中安全区下方，
///   避免与底部弹窗、居中对话框、底栏或停靠播放条冲突重叠。
void showOmniFeedback(
  BuildContext context,
  String message, {
  OmniFeedbackSeverity severity = OmniFeedbackSeverity.info,
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
}) {
  if (!context.mounted) {
    return;
  }
  final trimmed = message.trim();
  if (trimmed.isEmpty) {
    return;
  }
  if (DesktopToastScope.maybeOf(context) != null) {
    showDesktopToast(
      context,
      trimmed,
      kind: _desktopToastKind(severity),
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration,
    );
    return;
  }

  final hostedMobile = MobileShellScope.isHosted(context);
  final hasAction = actionLabel != null && actionLabel.isNotEmpty;
  final key = '$severity|$trimmed|$actionLabel';
  if (hostedMobile) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (!hasAction &&
        trimmed == _lastMobileToastMsg &&
        nowMs - _lastMobileToastAtMs < _mobileDedupWindow.inMilliseconds) {
      return;
    }
    _lastMobileToastMsg = trimmed;
    _lastMobileToastAtMs = nowMs;
    // 移动端与平板端保持单槽整洁呈现：新提示到来直接替换前一条，避免顶部堆叠遮挡导航。
    toastification.dismissAll(delayForAnimation: false);
    _activeFeedback.clear();
  } else {
    _pruneStaleFeedback();
    final existing = _activeFeedback.remove(key);
    if (existing != null) {
      toastification.dismiss(existing, showRemoveAnimation: false);
    }
    while (_activeFeedback.length >= _kFeedbackLimit) {
      final oldestKey = _activeFeedback.keys.first;
      final oldest = _activeFeedback.remove(oldestKey);
      if (oldest != null) {
        toastification.dismiss(oldest, showRemoveAnimation: false);
      }
    }
  }

  final autoClose = _resolveAutoClose(
    severity,
    hasAction,
    duration,
    hostedMobile: hostedMobile,
  );
  final popDuration = MotionToken.reduced(context, MotionToken.toastPop);
  // 从调用方 context 捕获真实深浅色与实底/玻璃态：toastification 的 builder ctx
  // 位于外层 Root Overlay，无法继承子树的亮暗主题与 MobileEnvScope。
  final callerEnv = context.env;
  final callerTb = TabletV2Tokens.of(context);
  final callerSolid = LowPerfScope.isSolidSurface(context);
  final callerDisablesBlur = callerSolid || LowPerfScope.disablesBlur(context);
  final isTablet = ResponsiveBreakpoints.isTabletViewport(
    MediaQuery.sizeOf(context),
  );
  // toastification 内部已包含状态栏安全区偏移，仅保留轻量 4dp 呼吸间距，
  // 使提示卡清晰悬浮于居中弹窗与顶栏上方，不骑跨弹窗上边缘。
  final topOffset = isTablet ? 4.0 : 2.0;

  late ToastificationItem toastItem;
  toastItem = toastification.showCustom(
    context: context,
    alignment: Alignment.topCenter,
    autoCloseDuration: autoClose,
    animationDuration: popDuration,
    animationBuilder: (ctx, animation, alignment, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: MotionToken.easeOutMobile,
      );
      return FadeTransition(
        opacity: curved,
        alwaysIncludeSemantics: true,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.28),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        ),
      );
    },
    builder: (ctx, holder) {
      return SizedBox(
        width: double.infinity,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, topOffset, 16, 0),
          child: Center(
            child: _UnifiedOmniToastCard(
              message: trimmed,
              severity: severity,
              life: autoClose,
              env: callerEnv,
              tb: callerTb,
              solidSurface: callerSolid,
              disablesBlur: callerDisablesBlur,
              actionLabel: hasAction ? actionLabel : null,
              onAction:
                  hasAction
                      ? () {
                        toastification.dismiss(toastItem);
                        onAction?.call();
                      }
                      : null,
              onDismiss: () => toastification.dismiss(toastItem),
            ),
          ),
        ),
      );
    },
  );
  _activeFeedback[key] = toastItem;
}

/// 三端统一磨砂提示卡片（1:1 对齐桌面端 `DesktopToasts` 构造：
/// 26×26 语义圆形图标徽标 + 高对比文案 + 可选动作按钮 + 24×24 关闭按钮 + 2px 底部生命条）。
class _UnifiedOmniToastCard extends StatefulWidget {
  const _UnifiedOmniToastCard({
    required this.message,
    required this.severity,
    required this.life,
    required this.env,
    required this.tb,
    required this.solidSurface,
    required this.disablesBlur,
    required this.onDismiss,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final OmniFeedbackSeverity severity;
  final Duration life;
  final MobileEnvPalette env;
  final TabletV2Tokens tb;
  final bool solidSurface;
  final bool disablesBlur;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onDismiss;

  @override
  State<_UnifiedOmniToastCard> createState() => _UnifiedOmniToastCardState();
}

class _UnifiedOmniToastCardState extends State<_UnifiedOmniToastCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _lifeController = AnimationController(
    vsync: this,
    duration: widget.life,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _lifeController.value = 1.0;
    } else {
      _lifeController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _lifeController.dispose();
    super.dispose();
  }

  (Color tint, IconData icon) _resolveSemantic() {
    final env = widget.env;
    final tb = widget.tb;
    return switch (widget.severity) {
      OmniFeedbackSeverity.success => (SeverityColors.good, Icons.check_rounded),
      OmniFeedbackSeverity.info => (
        tb.accText,
        Icons.info_outline_rounded,
      ),
      OmniFeedbackSeverity.warning => (
        env.statusWarning,
        Icons.warning_amber_rounded,
      ),
      OmniFeedbackSeverity.error => (
        env.statusDanger,
        Icons.error_outline_rounded,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final env = widget.env;
    final tb = widget.tb;
    final solidSurface = widget.solidSurface;
    final disablesBlur = widget.disablesBlur;
    final (tint, icon) = _resolveSemantic();
    final maxWidth = (MediaQuery.sizeOf(context).width - 32).clamp(
      240.0,
      _kFeedbackMaxWidth,
    );
    final minWidth = maxWidth < 260 ? maxWidth : 260.0;

    // 参照桌面端 DesktopSkin.pop 高不透明磨砂底色（浅色白瓷 / 深色墨绿玻璃），
    // 确保无论底层是深色壁纸还是浅色弹窗，图标与文字均保持高对比清晰度。
    final bgColor =
        solidSurface
            ? env.sheetSolid
            : env.sheetSolid.withValues(alpha: tb.isLight ? 0.94 : 0.92);
    final borderColor =
        solidSurface ? env.line13 : (tb.isLight ? tb.line2 : env.line13);
    final inkColor = env.ink;
    final mutedColor = env.inkMuted;

    const radius = BorderRadius.all(Radius.circular(16));
    final content = Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 10, 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: tb.isLight ? 0.16 : 0.20),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 15, color: tint),
              ),
              const SizedBox(width: 11),
              Flexible(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    widget.message,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: inkColor,
                      fontSize: AppTypography.bodySmall,
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
              if (widget.actionLabel != null && widget.onAction != null) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: widget.onAction,
                  style: ButtonStyle(
                    foregroundColor: WidgetStatePropertyAll(tint),
                    backgroundColor: WidgetStatePropertyAll(
                      tint.withValues(alpha: 0.12),
                    ),
                    overlayColor: WidgetStatePropertyAll(
                      tint.withValues(alpha: 0.18),
                    ),
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    ),
                    minimumSize: const WidgetStatePropertyAll(Size.zero),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const WidgetStatePropertyAll(
                      RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(Radius.circular(8)),
                      ),
                    ),
                  ),
                  child: Text(
                    widget.actionLabel!,
                    style: TextStyle(
                      color: tint,
                      fontSize: AppTypography.labelSmall,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Tooltip(
                message: MaterialLocalizations.of(context).closeButtonTooltip,
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: IconButton(
                    onPressed: widget.onDismiss,
                    padding: EdgeInsets.zero,
                    iconSize: 14,
                    constraints: const BoxConstraints.tightFor(
                      width: 26,
                      height: 26,
                    ),
                    style: ButtonStyle(
                      foregroundColor: WidgetStatePropertyAll(mutedColor),
                      overlayColor: WidgetStatePropertyAll(
                        tb.selFill.withValues(alpha: 0.65),
                      ),
                      shape: const WidgetStatePropertyAll(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(7)),
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _lifeController,
              builder: (context, _) {
                final remaining = (1.0 - _lifeController.value).clamp(0.0, 1.0);
                return Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: remaining,
                    child: Container(
                      height: 2,
                      color: tint.withValues(alpha: 0.72),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );

    final surface = Container(
      constraints: BoxConstraints(minWidth: minWidth, maxWidth: maxWidth),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: radius,
        border: Border.all(color: borderColor),
      ),
      child: Material(color: Colors.transparent, child: content),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow:
            solidSurface
                ? null
                : [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: tb.isLight ? 0.12 : 0.34,
                    ),
                    blurRadius: 26,
                    spreadRadius: -6,
                    offset: const Offset(0, 10),
                  ),
                ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child:
            disablesBlur
                ? surface
                : BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                  child: surface,
                ),
      ),
    );
  }
}

/// 异常反馈：走统一错误映射链（错误码本地化 + 后端 message 回退），
/// 以 error 级展示。任何 [Object] 异常均可直接传入。
void showOmniError(BuildContext context, Object error) {
  if (!context.mounted) {
    return;
  }
  final l10n = AppLocalizations.of(context);
  final userFacing = describeUserFacingError(error, l10n: l10n);
  showOmniFeedback(
    context,
    userFacing.message.isEmpty
        ? l10n.errorOperationFailed
        : userFacing.message,
    severity: OmniFeedbackSeverity.error,
  );
}
