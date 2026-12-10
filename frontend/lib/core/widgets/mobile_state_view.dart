import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

/// 移动端统一空态 / 错误态展示（对齐原型 `StateView` / `.m-state`）。
class MobileStateView extends StatelessWidget {
  const MobileStateView({
    required this.title,
    this.icon = OmniIcons.list,
    this.body,
    this.actionLabel,
    this.onAction,
    this.isError = false,
    super.key,
  });

  final OmniIconsData icon;
  final String title;
  final String? body;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Semantics(
      liveRegion: isError,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Opacity(
                opacity: isError ? 1.0 : 0.7,
                alwaysIncludeSemantics: true,
                child: OmniIcon(
                  icon: icon,
                  size: 30,
                  color: isError ? env.statusDanger : env.inkMuted,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: env.ink,
                  fontSize: AppTypography.titleSmall,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (body != null && body!.isNotEmpty) ...[
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 312),
                  child: Text(
                    body!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: env.inkMuted,
                      fontSize: AppTypography.bodySmall,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 14),
                MobilePressable(
                  semanticLabel: actionLabel,
                  onTap: onAction,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: env.surfaceTint,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: env.line10),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 11,
                      ),
                      child: Text(
                        actionLabel!,
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodySmall,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 移动端统一错误重试态（对齐原型 `ErrorState`）。
class MobileErrorState extends StatelessWidget {
  const MobileErrorState({
    required this.title,
    this.body,
    this.retryLabel,
    this.onRetry,
    super.key,
  });

  final String title;
  final String? body;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return MobileStateView(
      icon: OmniIcons.close,
      title: title,
      body: body,
      actionLabel: onRetry != null ? retryLabel : null,
      onAction: onRetry,
      isError: true,
    );
  }
}

/// 移动端带忙碌态转圈的按钮包装（对齐原型 `useBusy` / `[aria-busy="true"]`）。
class MobileBusyButton extends StatelessWidget {
  const MobileBusyButton({
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.primary = false,
    this.destructive = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool primary;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final disabled = busy || onPressed == null;
    final bg =
        destructive
            ? env.statusDanger
            : primary
            ? env.actionFill
            : env.surfaceTint;
    final fg =
        destructive
            ? env.stage
            : primary
            ? env.actionFillInk
            : env.ink;
    return Semantics(
      button: true,
      enabled: !disabled,
      label: label,
      child: Opacity(
        opacity: disabled && !busy ? 0.45 : 1.0,
        alwaysIncludeSemantics: true,
        child: MobilePressable(
          onTap: disabled ? null : onPressed,
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(14),
              border:
                  primary || destructive ? null : Border.all(color: env.line10),
            ),
            child:
                busy
                    ? SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: primary ? fg : env.accentInk,
                      ),
                    )
                    : Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: AppTypography.bodySmall,
                        fontWeight:
                            primary || destructive
                                ? FontWeight.w700
                                : FontWeight.w600,
                      ),
                    ),
          ),
        ),
      ),
    );
  }
}

/// 列表首屏错峰入场包装（对齐原型 `foundation.css:55-61`）。
///
/// 仅对前 8 项（`index < 8`）播放轻量上浮入场动画，第 9 项起零动画直出，
/// 防止长列表滚动时整屏反复重播。
class MobileStaggeredItem extends StatefulWidget {
  const MobileStaggeredItem({
    required this.index,
    required this.child,
    super.key,
  });

  final int index;
  final Widget child;

  @override
  State<MobileStaggeredItem> createState() => _MobileStaggeredItemState();
}

class _MobileStaggeredItemState extends State<MobileStaggeredItem>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.index < 8 && !MotionToken.prefersReducedOnPlatform()) {
      final controller = AnimationController(
        vsync: this,
        duration: MotionToken.listRise,
      );
      _controller = controller;
      final delayMs = (widget.index * 30).clamp(0, 150);
      if (delayMs == 0) {
        controller.forward();
      } else {
        Future<void>.delayed(Duration(milliseconds: delayMs), () {
          if (mounted) {
            controller.forward();
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null || MotionToken.prefersReduced(context)) {
      return widget.child;
    }
    final curved = CurvedAnimation(
      parent: controller,
      curve: MotionToken.easeOutMobile,
    );
    return FadeTransition(
      opacity: curved,
      alwaysIncludeSemantics: true,
      child: AnimatedBuilder(
        animation: curved,
        child: widget.child,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, 10 * (1 - curved.value)),
            child: child,
          );
        },
      ),
    );
  }
}

/// 隐形 44dp 最小触控热区包装（不改变视觉尺寸，对齐原型 `foundation.css:32-40`）。
class MobileHitTarget extends StatelessWidget {
  const MobileHitTarget({
    required this.child,
    this.minWidth = 44,
    this.minHeight = 44,
    this.onTap,
    this.semanticLabel,
    super.key,
  });

  final Widget child;
  final double minWidth;
  final double minHeight;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final target = ConstrainedBox(
      constraints: BoxConstraints(minWidth: minWidth, minHeight: minHeight),
      child: Center(widthFactor: 1, heightFactor: 1, child: child),
    );
    if (onTap == null) {
      return target;
    }
    return MobilePressable(
      semanticLabel: semanticLabel,
      onTap: onTap,
      child: target,
    );
  }
}
