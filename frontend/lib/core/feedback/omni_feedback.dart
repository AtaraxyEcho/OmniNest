import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/scheduler.dart';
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

/// 三端底部避让注册表：记录当前前台路由声明的底部常驻控件高度（如手机底栏/迷你播放器、
/// 批量选择栏、照片查看器底部操作坞等），取当前活跃项最大值驱动根部 Overlay 边距。
class _OmniFeedbackClearanceRegistry {
  final Map<Object, double> _entries = <Object, double>{};
  final ValueNotifier<double> notifier = ValueNotifier<double>(0.0);
  bool _notifyScheduled = false;

  double get currentBottom {
    var maxBottom = 0.0;
    for (final value in _entries.values) {
      if (value > maxBottom) {
        maxBottom = value;
      }
    }
    return maxBottom;
  }

  void set(Object token, double bottom) {
    final normalized = bottom.isFinite && bottom > 0 ? bottom : 0.0;
    if (normalized <= 0) {
      remove(token);
      return;
    }
    if (_entries[token] == normalized) {
      return;
    }
    _entries[token] = normalized;
    _publish();
  }

  void remove(Object token) {
    if (_entries.remove(token) == null) {
      return;
    }
    _publish();
  }

  void resetForTest() {
    _entries.clear();
    _notifyScheduled = false;
    notifier.value = 0.0;
  }

  void _publish() {
    final next = currentBottom;
    if (notifier.value == next) {
      return;
    }
    final phase = SchedulerBinding.instance.schedulerPhase;
    // 构建/布局/绘制阶段延后到帧尾通知 InheritedNotifier，避免触发 build 期间 markNeedsBuild。
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      if (_notifyScheduled) {
        return;
      }
      _notifyScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _notifyScheduled = false;
        final latest = currentBottom;
        if (notifier.value != latest) {
          notifier.value = latest;
        }
      });
      return;
    }
    notifier.value = next;
  }
}

final _OmniFeedbackClearanceRegistry _clearanceRegistry =
    _OmniFeedbackClearanceRegistry();

/// 仅限测试使用：清空全局底部避让注册表，避免跨用例串扰。
@visibleForTesting
void resetOmniFeedbackClearanceForTest() {
  _clearanceRegistry.resetForTest();
}

/// 根部订阅桥：包裹在 `ToastificationWrapper` 外层后，当前台页面底部避让高度
/// 动态变化（如迷你播放器显隐、查看器收起底栏、底部抽屉展开）时，驱动已挂载的
/// 反馈 Overlay 实时刷新底边距。
class OmniFeedbackClearanceHost extends StatelessWidget {
  const OmniFeedbackClearanceHost({required this.child, super.key});

  final Widget child;

  static double bottomOf(BuildContext context) {
    // 订阅 InheritedNotifier，在避让高度变化时驱动 OverlayEntry 重建；
    // 返回值始终直读实时注册表，避免同帧刚下降时读到尚未 post-frame 刷新的旧值。
    context.dependOnInheritedWidgetOfExactType<_OmniFeedbackClearanceScope>();
    return _clearanceRegistry.currentBottom;
  }

  @override
  Widget build(BuildContext context) {
    return _OmniFeedbackClearanceScope(
      notifier: _clearanceRegistry.notifier,
      child: child,
    );
  }
}

class _OmniFeedbackClearanceScope
    extends InheritedNotifier<ValueNotifier<double>> {
  const _OmniFeedbackClearanceScope({
    required super.notifier,
    required super.child,
  });
}

/// 向全局底部反馈条声明当前可见页面的底部避让高度（距离屏幕底边的逻辑像素）。
///
/// 仅在所在路由处于前台（`ModalRoute.of(context)?.isCurrent ?? true`）且
/// [active] 为真时生效：当全屏查看器、居中弹窗或底部抽屉盖在壳层之上时，
/// 后台壳层自动让出避让权，不会把提示条顶到半空。
class OmniFeedbackBottomClearance extends StatefulWidget {
  const OmniFeedbackBottomClearance({
    required this.bottom,
    required this.child,
    this.active = true,
    super.key,
  });

  final double bottom;
  final bool active;
  final Widget child;

  @override
  State<OmniFeedbackBottomClearance> createState() =>
      _OmniFeedbackBottomClearanceState();
}

class _OmniFeedbackBottomClearanceState
    extends State<OmniFeedbackBottomClearance> {
  final Object _token = Object();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncClearance();
  }

  @override
  void didUpdateWidget(covariant OmniFeedbackBottomClearance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bottom != widget.bottom ||
        oldWidget.active != widget.active) {
      _syncClearance();
    }
  }

  @override
  void dispose() {
    _clearanceRegistry.remove(_token);
    super.dispose();
  }

  void _syncClearance() {
    final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
    if (!widget.active || !isCurrentRoute || widget.bottom <= 0) {
      _clearanceRegistry.remove(_token);
      return;
    }
    _clearanceRegistry.set(_token, widget.bottom);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 计算 `toastification` 容器在 `viewPadding.bottom` 之上仍需追加的底边距。
///
/// `toastification` 内部会自动为 Overlay 叠加 `MediaQuery.viewPadding`，因此本函数
/// 先算出目标距屏底高度，再扣减 `viewPaddingBottom`，确保：
/// - 软键盘弹出时紧贴键盘上方 12dp，不把已遮住的底栏或系统手势区重复叠加；
/// - 软键盘收起时严格避让当前活跃底栏/操作坞，且至少保留 `viewPaddingBottom + 基础呼吸距`。
@visibleForTesting
double resolveOmniFeedbackExtraBottomMargin({
  required double viewPaddingBottom,
  required double viewInsetsBottom,
  required double activeClearance,
  required bool isWideViewport,
}) {
  if (viewInsetsBottom > 0) {
    return math.max(0.0, viewInsetsBottom + 12.0 - viewPaddingBottom);
  }
  final baseGap = isWideViewport ? 24.0 : 16.0;
  final targetBottom = math.max(activeClearance, viewPaddingBottom + baseGap);
  return math.max(0.0, targetBottom - viewPaddingBottom);
}

EdgeInsetsGeometry _omniFeedbackMarginBuilder(
  BuildContext context,
  AlignmentGeometry alignment,
) {
  final media = MediaQuery.of(context);
  final activeClearance = OmniFeedbackClearanceHost.bottomOf(context);
  final extraBottom = resolveOmniFeedbackExtraBottomMargin(
    viewPaddingBottom: media.viewPadding.bottom,
    viewInsetsBottom: media.viewInsets.bottom,
    activeClearance: activeClearance,
    isWideViewport: media.size.width >= ResponsiveBreakpoints.stageFrame,
  );
  return EdgeInsets.only(bottom: extraBottom);
}

final ToastificationConfig omniFeedbackToastConfig = ToastificationConfig(
  alignment: AlignmentDirectional.bottomCenter,
  itemWidth: _kFeedbackItemWidth,
  maxToastLimit: _kFeedbackLimit,
  animationDuration: const Duration(milliseconds: 260),
  marginBuilder: _omniFeedbackMarginBuilder,
  maxTitleLines: 3,
  maxDescriptionLines: 2,
  // 软键盘高度已在 `_omniFeedbackMarginBuilder` 中按距屏底精确换算，关闭包内默认叠加，
  // 避免同时叠加 viewInsets、viewPadding 与底栏避让高度导致提示条漂浮过高。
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

/// 全局瞬时反馈入口：三端统一采用底部居中磨砂玻璃 Toast 视觉语言（语义圆标 +
/// 高对比文案 + 可选动作胶囊 + 关闭按钮 + 底部 2px 倒计时生命条）。
///
/// - 桌面主壳内检测到 [DesktopToastScope] 时路由至 [showDesktopToast]（播放条上方居中）；
/// - 平板、手机及桌面未入壳页面（登录/引导等）统一悬停在底部居中，自动避让底栏、
///   迷你播放器、查看器底部操作坞与软键盘，并支持向下轻扫关闭。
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

  late ToastificationItem toastItem;
  toastItem = toastification.showCustom(
    context: context,
    alignment: Alignment.bottomCenter,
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
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.24),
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Center(
            child: Dismissible(
              key: ValueKey<String>('omni-feedback-${holder.id}'),
              direction: DismissDirection.down,
              onDismissed: (_) {
                if (_activeFeedback[key]?.id == holder.id) {
                  _activeFeedback.remove(key);
                }
                toastification.dismiss(toastItem, showRemoveAnimation: false);
              },
              child: _UnifiedOmniToastCard(
                message: trimmed,
                severity: severity,
                life: autoClose,
                env: callerEnv,
                tb: callerTb,
                solidSurface: callerSolid,
                disablesBlur: callerDisablesBlur,
                actionLabel: hasAction ? actionLabel : null,
                onHoverChanged: (hovered) {
                  if (hovered) {
                    holder.pause();
                  } else {
                    holder.start();
                  }
                },
                onAction:
                    hasAction
                        ? () {
                          if (_activeFeedback[key]?.id == holder.id) {
                            _activeFeedback.remove(key);
                          }
                          toastification.dismiss(toastItem);
                          onAction?.call();
                        }
                        : null,
                onDismiss: () {
                  if (_activeFeedback[key]?.id == holder.id) {
                    _activeFeedback.remove(key);
                  }
                  toastification.dismiss(toastItem);
                },
              ),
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
    this.onHoverChanged,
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
  final ValueChanged<bool>? onHoverChanged;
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

  void _setHovered(bool hovered) {
    widget.onHoverChanged?.call(hovered);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return;
    }
    if (hovered) {
      _lifeController.stop();
    } else if (_lifeController.value < 1.0) {
      _lifeController.forward();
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
      OmniFeedbackSeverity.success => (
        SeverityColors.good,
        Icons.check_rounded,
      ),
      OmniFeedbackSeverity.info => (tb.accText, Icons.info_outline_rounded),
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

    return MouseRegion(
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      child: DecoratedBox(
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
    userFacing.message.isEmpty ? l10n.errorOperationFailed : userFacing.message,
    severity: OmniFeedbackSeverity.error,
  );
}
