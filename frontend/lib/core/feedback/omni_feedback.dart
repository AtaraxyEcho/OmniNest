import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:toastification/toastification.dart';

/// 透出挂载 Wrapper 所需的类型，消费方只需导入本门面。
export 'package:toastification/toastification.dart' show ToastificationWrapper;

/// 全局瞬时反馈分级。
enum OmniFeedbackSeverity { info, success, warning, error }

/// 反馈条固定宽度。holder 为 tightFor 定宽约束，取 352 兼容 360dp 手机，
/// 桌面端观感亦可接受；低于 360dp 的屏幕接受两侧少量裁切。
const double _kFeedbackWidth = 352;

/// 同屏最多同时存留的反馈条数量，超出时移除最旧一条。
const int _kFeedbackLimit = 3;

final ToastificationConfig omniFeedbackToastConfig = ToastificationConfig(
  alignment: AlignmentDirectional.topCenter,
  itemWidth: _kFeedbackWidth,
  maxToastLimit: _kFeedbackLimit,
  animationDuration: const Duration(milliseconds: 300),
  maxTitleLines: 3,
  maxDescriptionLines: 2,
  // 顶部锚定，键盘弹出不应把提示条推走。
  applyMediaQueryViewInsets: false,
);

const Duration _infoAutoClose = Duration(seconds: 2);
const Duration _errorAutoClose = Duration(seconds: 4);
const Duration _actionAutoClose = Duration(seconds: 6);
const Duration _mobileInfoAutoClose = Duration(milliseconds: 2600);
const Duration _mobileErrorAutoClose = Duration(milliseconds: 4200);
const Duration _mobileActionAutoClose = Duration(milliseconds: 5000);
const Duration _mobileDedupWindow = Duration(milliseconds: 1200);

// 移动端 `.m-toast` 在双极性下均采用深烟熏磨砂底色 + 近白前景 + 错误边框（index.css:899 / foundation.css:85）。
const Color _kMobileToastBg = Color(0xF21C2421);
const Color _kMobileToastBorder = Color(0x26FFFFFF);

String _lastMobileToastMsg = '';
int _lastMobileToastAtMs = 0;

/// 活动反馈注册表：key = severity|message|actionLabel。
/// 依赖插入顺序维护「最旧」语义，展示前先剔除已自然消失的条目。
final Map<String, ToastificationItem> _activeFeedback = {};

ToastificationType _toastType(OmniFeedbackSeverity severity) =>
    switch (severity) {
      OmniFeedbackSeverity.info => ToastificationType.info,
      OmniFeedbackSeverity.success => ToastificationType.success,
      OmniFeedbackSeverity.warning => ToastificationType.warning,
      OmniFeedbackSeverity.error => ToastificationType.error,
    };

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
    return severity == OmniFeedbackSeverity.error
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

/// 全局瞬时反馈入口：桌面端自动桥接新版磨砂 [showDesktopToast]，移动端保持
/// 顶部居中 toastification 提示条。
///
/// [actionLabel] 与 [onAction] 成对提供时在文案下方渲染动作按钮（如撤销、
/// 查看通知），并延长停留时间。[duration] 仅在调用方有明确节奏诉求时覆盖
/// 默认分级策略。跨异步边界调用由本入口统一校验 [context.mounted]。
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
  // 桌面端检测到 DesktopToastScope 时统一路由至新版底部磨砂 Toast，
  // 彻底收口共享业务页与管理后台残留的旧版提示条。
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
  if (hostedMobile) {
    // 对齐原型 kit.tsx:83：`1.2s` 内相同无动作提示去重合并。
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (!hasAction &&
        trimmed == _lastMobileToastMsg &&
        nowMs - _lastMobileToastAtMs < _mobileDedupWindow.inMilliseconds) {
      return;
    }
    _lastMobileToastMsg = trimmed;
    _lastMobileToastAtMs = nowMs;
    // 移动端原型为底栏上方单槽悬浮胶囊：新提示到来直接替换前一条。
    toastification.dismissAll(delayForAnimation: false);
    _activeFeedback.clear();
  } else {
    _pruneStaleFeedback();
    final key = '$severity|$trimmed|$actionLabel';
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
  final key = '$severity|$trimmed|$actionLabel';
  final autoClose = _resolveAutoClose(
    severity,
    hasAction,
    duration,
    hostedMobile: hostedMobile,
  );
  if (hostedMobile) {
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final shellInsets = MobileShellScope.overlayInsetsOf(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final bottomOffset =
        shellInsets.bottom > 0 ? shellInsets.bottom + 14.0 : safeBottom + 20.0;
    final isError = severity == OmniFeedbackSeverity.error;
    final popDuration = MotionToken.reduced(context, MotionToken.toastPop);
    late ToastificationItem mobileItem;
    mobileItem = toastification.showCustom(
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
                begin: const Offset(0, 0.22),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          ),
        );
      },
      builder: (ctx, holder) {
        final env = ctx.env;
        final disablesBlur = solidSurface || LowPerfScope.disablesBlur(ctx);
        final toastBg = solidSurface ? env.sheetSolid : _kMobileToastBg;
        final toastInk = solidSurface ? env.ink : MobileEnvPalette.dark.ink;
        final borderColor =
            isError
                ? env.statusDanger.withValues(alpha: 0.5)
                : (solidSurface ? env.line12 : _kMobileToastBorder);
        final body = Container(
          constraints: const BoxConstraints(maxWidth: _kFeedbackWidth),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: toastBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
            boxShadow:
                solidSurface
                    ? null
                    : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.32),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    trimmed,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: toastInk,
                      fontSize: AppTypography.bodySmall,
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
              if (hasAction) ...[
                const SizedBox(width: 12),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: solidSurface ? env.accentInk : env.accent,
                  ),
                  onPressed: () {
                    toastification.dismiss(mobileItem);
                    onAction?.call();
                  },
                  child: Text(
                    actionLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: AppTypography.labelMedium,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
        return IgnorePointer(
          ignoring: !hasAction,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, bottomOffset),
            child: Center(
              widthFactor: 1,
              child:
                  disablesBlur
                      ? body
                      : ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                          child: body,
                        ),
                      ),
            ),
          ),
        );
      },
    );
    _activeFeedback[key] = mobileItem;
    return;
  }

  ToastificationItem? item;
  final foreground = Theme.of(context).colorScheme.primary;
  item = toastification.show(
    context: context,
    alignment: Alignment.topCenter,
    type: _toastType(severity),
    style: ToastificationStyle.flat,
    autoCloseDuration: autoClose,
    title: Semantics(liveRegion: true, child: Text(trimmed)),
    description:
        hasAction
            ? Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: foreground,
                ),
                onPressed: () {
                  final resolved = item;
                  if (resolved != null) {
                    toastification.dismiss(resolved);
                  }
                  onAction?.call();
                },
                child: Text(
                  actionLabel,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: AppTypography.bodyMedium,
                  ),
                ),
              ),
            )
            : null,
    showProgressBar: false,
    // 带动作的提示（撤销/查看）不能整卡点按即关：误触外围会毁掉唯一的补救入口。
    closeOnClick: !hasAction,
    dragToClose: true,
    pauseOnHover: true,
    applyBlurEffect: false,
  );
  _activeFeedback[key] = item;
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
        ? (l10n.errorOperationFailed)
        : userFacing.message,
    severity: OmniFeedbackSeverity.error,
  );
}
