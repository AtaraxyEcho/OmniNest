import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';

export 'package:omninest/app/desktop/widgets/desktop_phrase_confirm_dialog.dart';

/// 桌面弹层（样例 `.modal` / `.drawer`）：遮罩铺满**整个窗口**。
///
/// 壳层把 Navigator 放在侧栏 232 / 坞 348 之间的内容区，且 Overlay 默认
/// `Clip.hardEdge`；用 `showGeneralDialog` 时无论怎么画 scrim 都盖不住
/// 标题栏、侧栏、坞与播放条。样例用 `Portal` 把 scrim 挂到 `.window`
/// （`inset: 0`），这里等价地插到 `rootOverlay`（壳层 `Overlay.wrap` 创建的
/// 全窗口 Overlay），遮罩与卡片同处一层。
Future<T?> showDesktopDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool dismissible = true,
}) {
  return _insertDesktopModal<T>(
    context,
    align: Alignment.center,
    dismissible: dismissible,
    // 样例 `desktop.css:143`：入场 `translateY(14px) scale(.94)`。
    risePixels: 14,
    builder: builder,
  );
}

/// 通用桌面确认弹窗（样例 `.modal` 确认形态）：blur(4) 全窗遮罩 + 20px 圆角卡。
///
/// 内部通过 `Theme.of(context).extension<DesktopSkin>()` 取色（未登录态由
/// `DesktopThemeScope` 挂载，不依赖登录后才存在的 `DesktopShellHost`），确保
/// 登录页/首启页触发关窗确认也能正常渲染新版桌面弹窗。
Future<bool> showDesktopConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  String? cancelLabel,
  bool destructive = false,
  bool dismissible = true,
  Widget? lead,
  Widget? extraContent,
  double width = 440,
}) async {
  final skin =
      Theme.of(context).extension<DesktopSkin>() ?? DesktopSkin.of(context);
  final l10n = MaterialLocalizations.of(context);
  final resolvedConfirm = confirmLabel ?? l10n.okButtonLabel;
  final resolvedCancel = cancelLabel ?? l10n.cancelButtonLabel;
  final result = await showDesktopDialog<bool>(
    context,
    dismissible: dismissible,
    builder:
        (dialogContext) => DesktopDialog(
          title: title,
          lead: lead,
          width: width,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message,
                style: DesktopType.body(skin.text2).copyWith(height: 1.55),
              ),
              if (extraContent != null) ...[
                const SizedBox(height: 14),
                extraContent,
              ],
            ],
          ),
          actions: [
            DesktopButton(
              label: resolvedCancel,
              variant: DesktopButtonVariant.ghost,
              onPressed: () => closeDesktopModal(dialogContext, false),
            ),
            DesktopButton(
              label: resolvedConfirm,
              variant:
                  destructive
                      ? DesktopButtonVariant.danger
                      : DesktopButtonVariant.primary,
              onPressed: () => closeDesktopModal(dialogContext, true),
            ),
          ],
        ),
  );
  return result == true;
}

/// 弹层卡片本体：标题行 + 内容 + 右侧动作。
class DesktopDialog extends StatelessWidget {
  const DesktopDialog({
    required this.title,
    this.eyebrow,
    this.lead,
    this.content,
    this.actions = const <Widget>[],
    // 样例 `.modal` 默认 `min(460px, 92%)`；`.wide` 档由调用方传 760。
    this.width = 460,
    super.key,
  });

  final String title;
  final String? eyebrow;

  /// 标题左侧的图标舱（样例 `.d-id .fi`）。
  final Widget? lead;
  final Widget? content;
  final List<Widget> actions;
  final double width;

  @override
  Widget build(BuildContext context) {
    final skin =
        Theme.of(context).extension<DesktopSkin>() ?? DesktopSkin.of(context);
    final viewport = MediaQuery.sizeOf(context);
    final clampedWidth =
        width
            .clamp(280.0, (viewport.width - 40).clamp(280.0, width))
            .toDouble();
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: clampedWidth,
          maxHeight: (viewport.height - 96).clamp(240.0, viewport.height),
        ),
        child: Material(
          type: MaterialType.transparency,
          // 样例 `ui.tsx:186`：`role=dialog aria-modal=true`。
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: title,
            child: DesktopSurfaceContext(
              onCardSurface: true,
              child: Container(
                decoration: BoxDecoration(
                  color: skin.panelSolid,
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusDialog,
                  ),
                  border: Border.all(color: skin.line2),
                  boxShadow: skin.shadow,
                ),
                clipBehavior: Clip.antiAlias,
                // 样例 `desktop.css:144-145` 的三段内距：头 22/24/4、主体
                // 14/24/24（有动作时底部让给动作区）、动作区上边距 20。
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 22, 24, 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (lead != null) ...[
                              lead!,
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (eyebrow != null) ...[
                                    Text(
                                      eyebrow!.toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                    const SizedBox(height: 6),
                                  ],
                                  Text(
                                    title,
                                    style: DesktopType.displaySm(skin.text),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            DesktopIconButton(
                              icon: DesktopIcons.close,
                              tooltip:
                                  MaterialLocalizations.of(
                                    context,
                                  ).closeButtonTooltip,
                              onPressed: () => closeDesktopModal(context),
                            ),
                          ],
                        ),
                      ),
                      if (content != null)
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            14,
                            24,
                            actions.isEmpty ? 24 : 0,
                          ),
                          child: content!,
                        ),
                      if (actions.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                          child: Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 10,
                            runSpacing: 10,
                            children: actions,
                          ),
                        ),
                      if (content == null && actions.isEmpty)
                        const SizedBox(height: 18),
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

/// 当前打开的弹层数：抽屉上再叠弹窗时，第二层用浅遮罩且不再模糊
/// （样例 `desktop.css:140` 的 `.window:has(.drawer-scrim) .scrim`）；
/// 同时通过 [desktopModalOpenCountNotifier] 通知背景壁纸层在弹层在场时暂停视频解码。
final ValueNotifier<int> desktopModalOpenCountNotifier = ValueNotifier<int>(0);

int get _openModalCount => desktopModalOpenCountNotifier.value;

set _openModalCount(int value) {
  final next = value < 0 ? 0 : value;
  if (desktopModalOpenCountNotifier.value != next) {
    desktopModalOpenCountNotifier.value = next;
  }
}

/// 弹窗宿主分流：托管桌面壳内用自绘 Overlay（无 `ModalBarrier`，遮罩能盖住
/// 侧栏/坞/播放条），其余形态继续走工位弹窗（移动端自动落底部面板）。
///
/// 弹窗内容只需按 `DesktopSkin` 是否存决定卡片形态即可，宿主差异在这里收口。
Future<T?> showResponsiveDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool dismissible = true,
}) {
  if (DesktopShellScope.isHosted(context) &&
      DesktopSkin.maybeOf(context) != null) {
    return showDesktopDialog<T>(
      context,
      dismissible: dismissible,
      builder: builder,
    );
  }
  return showWorkstationDialog<T>(
    context: context,
    dismissible: dismissible,
    builder: builder,
  );
}

/// 桌面优先确认弹窗：处于桌面壳层时渲染 `showDesktopConfirm`，否则回退旧工位确认窗。
Future<bool> showDesktopOrWorkstationConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
  bool destructive = false,
}) {
  if (DesktopShellScope.isHosted(context) &&
      DesktopSkin.maybeOf(context) != null) {
    return showDesktopConfirm(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      destructive: destructive,
    );
  }
  return showWorkstationConfirmDialog(
    context,
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    destructive: destructive,
  );
}

/// 桌面端破坏性短语输入确认弹窗（对齐原型危险二次确认）。
Future<bool> showDesktopDestructiveConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmPhrase,
  required String confirmLabel,
  String? cancelLabel,
}) async {
  final result = await showDesktopDialog<bool>(
    context,
    builder:
        (_) => _DesktopDestructiveConfirmDialog(
          title: title,
          message: message,
          confirmPhrase: confirmPhrase,
          confirmLabel: confirmLabel,
          cancelLabel: cancelLabel,
        ),
  );
  return result ?? false;
}

/// 桌面优先破坏性短语确认弹窗：处于桌面壳层时走 `showDesktopDestructiveConfirm`。
Future<bool> showDesktopOrWorkstationDestructiveConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmPhrase,
  required String confirmLabel,
  String? cancelLabel,
}) {
  if (DesktopShellScope.isHosted(context) &&
      DesktopSkin.maybeOf(context) != null) {
    return showDesktopDestructiveConfirm(
      context,
      title: title,
      message: message,
      confirmPhrase: confirmPhrase,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
    );
  }
  return showWorkstationDestructiveConfirm(
    context,
    title: title,
    message: message,
    confirmPhrase: confirmPhrase,
    confirmLabel: confirmLabel,
  );
}

class _DesktopDestructiveConfirmDialog extends StatefulWidget {
  const _DesktopDestructiveConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmPhrase,
    required this.confirmLabel,
    this.cancelLabel,
  });

  final String title;
  final String message;
  final String confirmPhrase;
  final String confirmLabel;
  final String? cancelLabel;

  @override
  State<_DesktopDestructiveConfirmDialog> createState() =>
      _DesktopDestructiveConfirmDialogState();
}

class _DesktopDestructiveConfirmDialogState
    extends State<_DesktopDestructiveConfirmDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final matched = _controller.text.trim() == widget.confirmPhrase;
    return DesktopDialog(
      title: widget.title,
      width: 440,
      actions: [
        DesktopButton(
          label: widget.cancelLabel ?? l10n.coreCancel,
          variant: DesktopButtonVariant.ghost,
          onPressed: () => closeDesktopModal(context, false),
        ),
        DesktopButton(
          label: widget.confirmLabel,
          variant: DesktopButtonVariant.danger,
          onPressed: matched ? () => closeDesktopModal(context, true) : null,
        ),
      ],
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.message,
            style: DesktopType.body(skin.text2).copyWith(height: 1.5),
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            controller: _controller,
            hint: widget.confirmPhrase,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (_controller.text.trim() == widget.confirmPhrase) {
                closeDesktopModal(context, true);
              }
            },
          ),
        ],
      ),
    );
  }
}

/// 右侧抽屉（样例 `ui.tsx:239` 的 `Drawer` + `Portal`）：全窗口 scrim，
/// 面板从右侧滑入、向左滑出（`dr-in .42s` / `dr-out .3s`），左侧两角 22 圆角。
/// 调用方只给内容，宽度由 [width] 控制；内容建议套 [DesktopDrawerFrame]。
Future<T?> showDesktopDrawer<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double width = 440,
  bool dismissible = true,
}) {
  final viewportWidth = MediaQuery.sizeOf(context).width;
  final effectiveWidth =
      width.clamp(280.0, (viewportWidth - 32).clamp(280.0, width)).toDouble();
  return _insertDesktopModal<T>(
    context,
    align: Alignment.centerRight,
    dismissible: dismissible,
    slideWidth: effectiveWidth,
    builder:
        (drawerContext) => Material(
          type: MaterialType.transparency,
          child: SizedBox(
            width: effectiveWidth,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: DesktopSkin.of(context).panelSolid,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(22),
                ),
                border: Border(
                  left: BorderSide(color: DesktopSkin.of(context).line2),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x99000000),
                    blurRadius: 70,
                    spreadRadius: -20,
                    offset: Offset(-30, 0),
                  ),
                ],
              ),
              child: DesktopSurfaceContext(
                onCardSurface: true,
                child: builder(drawerContext),
              ),
            ),
          ),
        ),
  );
}

/// 通用抽屉三段（样例 `ui.tsx:252-256`，间距取 `polish.css:8-10`）：
/// 头部 `22/24/14`、主体 `18/24/24`、底部 `14/24/18`，两处发丝分隔线。
///
/// 底部动作固定不随内容滚动——抽屉里最常见的错误就是把「保存」放进滚动区，
/// 内容一长就找不到了。
class DesktopDrawerFrame extends StatelessWidget {
  const DesktopDrawerFrame({
    required this.title,
    required this.child,
    this.eyebrow,
    this.subtitle,
    this.trailing,
    this.footer,
    super.key,
  });

  final String title;

  /// 主体内容；[child] 自己不需要滚动，框架已包一层。
  final Widget child;

  /// 标题上方的 11px 眉标（`BOOK DETAILS` 之类）。
  final String? eyebrow;

  /// 标题下方的辅助行，例如 `@username`。
  final String? subtitle;

  /// 头部右侧、关闭钮之前的附加动作。
  final Widget? trailing;

  /// 底部固定动作区，按行尾右对齐。
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final head = Padding(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) ...[
                  Text(
                    eyebrow!.toUpperCase(),
                    style: DesktopType.eyebrow(skin.text3),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.displaySm(skin.text),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.caption(skin.text3),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
          DesktopIconButton(
            icon: DesktopIcons.close,
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: () => closeDesktopModal(context),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        head,
        Divider(height: 1, color: skin.line),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
            child: child,
          ),
        ),
        if (footer != null) ...[
          Divider(height: 1, color: skin.line),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 18),
            // Align 给 footer 一个有界最大宽度：footer 常用 Row + Spacer
            // 把取消/保存推到右端，套在无界 Row 里会触发
            // "non-zero flex but unbounded width" 断言。
            child: Align(alignment: Alignment.centerRight, child: footer!),
          ),
        ],
      ],
    );
  }
}

/// 当前是否存在正在展示的桌面弹层/抽屉，供全局键盘拦截器让出 Esc 与快捷键。
bool get hasOpenDesktopModal => _openModalCount > 0;

OverlayState _resolveDesktopOverlay(BuildContext context) {
  final scoped = _DesktopModalOverlayInherited.maybeOverlayOf(context);
  if (scoped != null && scoped.mounted) {
    return scoped;
  }
  final ancestor = Overlay.maybeOf(context, rootOverlay: true);
  if (ancestor != null) {
    return ancestor;
  }
  if (context is StatefulElement) {
    final state = context.state;
    if (state is OverlayState) {
      return state;
    }
    if (state is NavigatorState && state.overlay != null) {
      return state.overlay!;
    }
  }
  return Overlay.of(context, rootOverlay: true);
}

Future<T?> _insertDesktopModal<T>(
  BuildContext context, {
  required Alignment align,
  required bool dismissible,
  required WidgetBuilder builder,
  double risePixels = 0,
  double slideWidth = 0,
}) {
  final overlay = _resolveDesktopOverlay(context);
  final completer = Completer<T?>();
  final surfaceKey = GlobalKey<_DesktopModalSurfaceState>();
  late final OverlayEntry entry;
  var removed = false;

  void remove([Object? value]) {
    if (removed) return;
    removed = true;
    if (entry.mounted) entry.remove();
    if (!completer.isCompleted) {
      completer.complete(value is T ? value : null);
    }
  }

  /// 抽屉先播退场再拆；其余弹层（以及抽屉状态还没挂上时）直接拆。
  void close([Object? value]) {
    if (removed) return;
    final surface = surfaceKey.currentState;
    if (surface == null) {
      remove(value);
      return;
    }
    surface.playExit(() => remove(value));
  }

  entry = OverlayEntry(
    builder:
        (overlayContext) => DesktopModalResultScope(
          complete: close,
          child: _DesktopModalSurface(
            key: surfaceKey,
            align: align,
            dismissible: dismissible,
            onDismiss: () => close(null),
            risePixels: risePixels,
            slideWidth: slideWidth,
            builder: builder,
          ),
        ),
  );
  overlay.insert(entry);
  return completer.future;
}

/// scrim 与内容同层铺满整个窗口；卡片/面板各自做入场位移，遮罩不跟着动，
/// 否则窗口边缘会露出一条没有模糊/压暗的区域。
///
/// 焦点行为对齐样例 `ui.tsx:164-175` 的 `useDialogFocus`：打开时把焦点送进
/// 弹层（优先第一个 input/textarea/select），关闭时还给触发它的元素；弹层
/// 自带 `FocusScopeNode`（默认 `TraversalEdgeBehavior.closedLoop`），Tab 在
/// 首尾之间循环，不会漏到背后的页面上。
class _DesktopModalSurface extends StatefulWidget {
  const _DesktopModalSurface({
    required this.align,
    required this.dismissible,
    required this.onDismiss,
    required this.builder,
    this.risePixels = 0,
    this.slideWidth = 0,
    super.key,
  });

  final Alignment align;
  final bool dismissible;
  final VoidCallback onDismiss;
  final WidgetBuilder builder;
  final double risePixels;
  final double slideWidth;

  @override
  State<_DesktopModalSurface> createState() => _DesktopModalSurfaceState();
}

class _DesktopModalSurfaceState extends State<_DesktopModalSurface>
    with SingleTickerProviderStateMixin {
  /// 固定内容子树身份：进退场动画在稳态卸掉 Transform/Opacity 包装时会改变树深度，
  /// 不挂 GlobalKey 会导致弹层内容在动画尾帧被销毁重建，进而重复触发 initState 与首屏接口。
  final GlobalKey _panelKey = GlobalKey();
  final FocusScopeNode _scope = FocusScopeNode(debugLabel: 'desktop modal');
  FocusNode? _previousFocus;

  /// 退场进度 0→1：抽屉靠它滑出窗口，其余弹层直接跳过。
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: DesktopMotion.drawerOut,
  );
  VoidCallback? _pendingExit;
  bool _closing = false;

  /// 打开时是否已有别的弹层：有则本层用浅遮罩、不做背景模糊。
  bool _nested = false;

  /// 抽屉退场：关闭前先释放弹层焦点，播完（或被销毁）再交给外层拆 Overlay。
  void playExit(VoidCallback onDone) {
    if (_closing) {
      return;
    }
    _closing = true;
    if (_scope.hasFocus) {
      _scope.unfocus();
    }
    _pendingExit = onDone;
    final run = DesktopMotion.of(
      context,
      widget.slideWidth > 0
          ? DesktopMotion.drawerOut
          : DesktopMotion.presenceOut,
    );
    setState(() {
      _exit.duration = run;
    });
    if (run == Duration.zero) {
      _finishExit();
      return;
    }
    _exit.forward().then((_) => _finishExit());
  }

  void _finishExit() {
    if (_scope.hasFocus) {
      _scope.unfocus();
    }
    final done = _pendingExit;
    _pendingExit = null;
    done?.call();
  }

  @override
  void initState() {
    super.initState();
    _nested = _openModalCount > 0;
    _openModalCount++;
    // `FocusScope(autofocus: true)` 先把焦点收进弹层，避免入场动画那一帧
    // 按键漏到背后；真正的首个输入框要等子树建完（post frame）才找得到。
    _previousFocus = FocusManager.instance.primaryFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final target = _firstEditableFocusNode();
      if (target != null) {
        target.requestFocus();
      } else {
        _scope.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    final previous = _previousFocus;
    _previousFocus = null;
    if (previous != null) {
      // 弹层拆除时子树已经卸载，等这一帧结束再把焦点还给触发元素。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (previous.context != null && previous.canRequestFocus) {
          previous.requestFocus();
        }
      });
    }
    // 退场动画被打断（外层提前拆）也要把拆 Overlay 的收尾跑掉，否则 entry
    // 永远留在树上。
    final pending = _pendingExit;
    _pendingExit = null;
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => pending());
    }
    if (_scope.hasFocus) {
      _scope.unfocus();
    }
    _exit.dispose();
    _scope.dispose();
    if (_openModalCount > 0) {
      _openModalCount--;
    }
    super.dispose();
  }

  /// 样例 `el.querySelector("input, textarea, select")`：第一个可编辑控件，
  /// 没有则退回弹层自身（`?? el`）。
  FocusNode? _firstEditableFocusNode() {
    FocusNode? found;
    void visit(Element element) {
      if (found != null) {
        return;
      }
      final child = element.widget;
      if (child is EditableText) {
        if (child.focusNode.canRequestFocus) {
          found = child.focusNode;
        }
        return;
      }
      element.visitChildElements(visit);
    }

    context.visitChildElements(visit);
    return found;
  }

  Widget _scrim() {
    if (_nested) {
      // 叠在抽屉/弹窗上：只压暗，不再叠一层模糊（否则背景糊成一片）。
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.dismissible ? widget.onDismiss : null,
        child: const ColoredBox(color: DesktopPalette.scrimNested),
      );
    }
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final skin = DesktopSkin.of(context);
    if (solidSurface) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.dismissible ? widget.onDismiss : null,
        child: ColoredBox(
          color:
              skin.isDark
                  ? DesktopPalette.solidScrimDark
                  : DesktopPalette.solidScrimLight,
        ),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.dismissible ? widget.onDismiss : null,
      // 必须使用独立的 BackdropFilter 而非 BackdropFilter.grouped：
      // DesktopModalOverlayScope 位于壳层 BackdropGroup 内，使用 grouped 会直接复用
      // 底层仅含壁纸的共享采样快照，导致打开编辑抽屉或灯箱时整个页面内容被壁纸覆盖消失。
      // 外包 ClipRect + TileMode.clamp 防止 Windows 150% DPI 4K 下模糊边界外扩离屏纹理。
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: 6,
            sigmaY: 6,
            tileMode: TileMode.clamp,
          ),
          child: const ColoredBox(color: DesktopPalette.scrim),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final drawer = widget.slideWidth > 0;
    // 用 RepaintBoundary 隔离弹层卡片与全窗模糊遮罩，防止弹窗内局部重绘（光标/悬停）
    // 连带触发全屏 BackdropFilter 重算；稳态停驻时跳过 Opacity/Transform 离屏层。
    final panel = RepaintBoundary(
      key: _panelKey,
      child:
          drawer
              ? widget.builder(context)
              : Align(alignment: widget.align, child: widget.builder(context)),
    );
    final animated =
        drawer
            ? TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 1, end: 0),
              duration: DesktopMotion.of(context, DesktopMotion.drawer),
              curve: DesktopMotion.drawerCurve,
              builder: (context, dx, child) {
                if (dx <= 0.001) {
                  return child!;
                }
                return Transform.translate(
                  offset: Offset(widget.slideWidth * dx, 0),
                  child: child,
                );
              },
              child: panel,
            )
            : TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 1, end: 0),
              duration: DesktopMotion.of(context, DesktopMotion.modal),
              curve: DesktopMotion.spring,
              builder: (context, dy, child) {
                if (dy.abs() <= 0.001) {
                  return child!;
                }
                return Opacity(
                  // 对齐原型 desktop.css:143 modalin：首帧 0→1 渐显 + 14px 上浮 + 0.94→1 弹入。
                  opacity: (1 - dy).clamp(0.0, 1.0),
                  alwaysIncludeSemantics: true,
                  child: Transform.translate(
                    offset: Offset(0, widget.risePixels * dy),
                    child: Transform.scale(scale: 1 - 0.06 * dy, child: child),
                  ),
                );
              },
              child: panel,
            );
    // 抽屉退场使用加速退场曲线 exitCurve；弹窗退场 220ms ease + -6px 上浮 + 0.95 缩放。
    final withExit =
        drawer
            ? AnimatedBuilder(
              animation: _exit,
              builder: (context, child) {
                if (!_closing && _exit.value <= 0.001) {
                  return child!;
                }
                final t = DesktopMotion.exitCurve.transform(_exit.value);
                return IgnorePointer(
                  ignoring: _closing,
                  child: Transform.translate(
                    offset: Offset(widget.slideWidth * t, 0),
                    child: child,
                  ),
                );
              },
              child: animated,
            )
            : AnimatedBuilder(
              animation: _exit,
              builder: (context, child) {
                if (!_closing && _exit.value <= 0.001) {
                  return child!;
                }
                final t = DesktopMotion.ease.transform(_exit.value);
                return IgnorePointer(
                  ignoring: _closing,
                  child: Opacity(
                    opacity: (1 - t).clamp(0.0, 1.0),
                    alwaysIncludeSemantics: true,
                    child: Transform.translate(
                      offset: Offset(0, -6 * t),
                      child: Transform.scale(scale: 1 - 0.05 * t, child: child),
                    ),
                  ),
                );
              },
              child: animated,
            );
    // 遮罩入场：`.scrim` 用 `fade .25s`，抽屉的 `.drawer-scrim` 用 `dr-fade .32s`
    // （`desktop.css:137` / `polish.css:4`）。稳态停驻时不再包裹 Opacity，避免
    // Windows Impeller 在 BackdropFilter 外长期挂载 Opacity 离屏合成层。
    final scrimLayer = RepaintBoundary(child: _scrim());
    final scrimIn = TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: DesktopMotion.of(
        context,
        drawer ? DesktopMotion.drawerScrim : DesktopMotion.scrim,
      ),
      curve: DesktopMotion.ease,
      builder: (context, t, child) {
        if (t >= 0.999) {
          return child!;
        }
        return Opacity(opacity: t, alwaysIncludeSemantics: true, child: child);
      },
      child: scrimLayer,
    );
    final scrim = AnimatedBuilder(
      animation: _exit,
      builder: (context, child) {
        if (!_closing && _exit.value <= 0.001) {
          return child!;
        }
        final t = DesktopMotion.ease.transform(_exit.value);
        return Opacity(
          opacity: (1 - t).clamp(0.0, 1.0),
          alwaysIncludeSemantics: true,
          child: IgnorePointer(ignoring: _closing, child: child),
        );
      },
      child: scrimIn,
    );
    final stack = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: scrim),
        if (drawer)
          Positioned(top: 0, right: 0, bottom: 0, child: withExit)
        else
          Positioned.fill(child: withExit),
      ],
    );
    // 弹层不再走 route，必须自己接管 Escape；同步校验 widget.dismissible，
    // 避免不可关闭弹层被键盘误关。CallbackShortcuts 放在 FocusScope 之外，
    // 焦点停在弹层自身时也能收到 Escape。
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (widget.dismissible) {
            widget.onDismiss();
          }
        },
      },
      child: FocusScope(node: _scope, autofocus: true, child: stack),
    );
  }
}

/// 当前桌面弹层的「关闭并返回值」入口。
///
/// 弹层挂在壳层最外层的全窗口 Overlay，而不是 Navigator 的 route；卡片里
/// 没有 Navigator 祖先，所以调用点统一用 [closeDesktopModal] 收口，不能用
/// `Navigator.pop`。弹层外部（例如直接把 DesktopDialog 摆在页面里）则回退到
/// Navigator，保持既有调用方式可用。
class DesktopModalResultScope extends InheritedWidget {
  const DesktopModalResultScope({
    required this.complete,
    required super.child,
    super.key,
  });

  final void Function([Object? value]) complete;

  static DesktopModalResultScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopModalResultScope>();

  @override
  bool updateShouldNotify(DesktopModalResultScope oldWidget) => false;
}

/// 关闭当前桌面弹层并回传值；不在弹层内时退回 Navigator。
void closeDesktopModal(BuildContext context, [Object? value]) {
  final scope = DesktopModalResultScope.maybeOf(context);
  if (scope != null) {
    scope.complete(value);
    return;
  }
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.pop(value);
    return;
  }
  unawaited(navigator.maybePop(value));
}

/// 标记桌面弹层专用的内部 `Overlay` 作用域，使弹窗/抽屉始终位于单例 `DesktopToasts` 之下。
class DesktopModalOverlayScope extends StatelessWidget {
  const DesktopModalOverlayScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final overlay = Overlay.maybeOf(context, rootOverlay: false);
    return _DesktopModalOverlayInherited(overlay: overlay, child: child);
  }
}

class _DesktopModalOverlayInherited extends InheritedWidget {
  const _DesktopModalOverlayInherited({
    required this.overlay,
    required super.child,
  });

  final OverlayState? overlay;

  static OverlayState? maybeOverlayOf(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<_DesktopModalOverlayInherited>()
        ?.overlay;
  }

  @override
  bool updateShouldNotify(_DesktopModalOverlayInherited oldWidget) =>
      oldWidget.overlay != overlay;
}
