import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_video_session.dart';
import 'package:omninest/core/log/dev_log.dart';

/// IO 平台(桌面/移动)的背景视频视图,基于 media_kit 播放会话。
/// source 可以是本机文件路径(内置壁纸)或服务端签名 URL;
/// 播放失败时切换到 [fallbackSource](内置壁纸)后重试,仍失败则收敛为空视图。
/// [onSourceStale] 在主源打开失败时回调,供上层刷新签名 URL。
class AppBackdropVideoView extends ConsumerStatefulWidget {
  const AppBackdropVideoView({
    required this.source,
    required this.fit,
    required this.playing,
    required this.muted,
    this.assetId,
    this.fallbackSource,
    this.onSourceStale,
    this.codecUnsupported = false,
    super.key,
  });

  final String source;
  final BoxFit fit;
  final bool playing;
  final bool muted;

  /// 素材稳定标识，用于区分同一视频的远端→本地缓存升级与切换到另一段本地缓存视频。
  final String? assetId;

  /// 主源播放失败时的备用地址(通常为内置壁纸本机文件)。
  final String? fallbackSource;

  /// 主源打开失败时通知上层签名 URL 可能过期。
  final VoidCallback? onSourceStale;

  /// 浏览器解码能力标记，仅 Web 实现使用；media_kit 不受该判定影响。
  final bool codecUnsupported;

  @override
  ConsumerState<AppBackdropVideoView> createState() =>
      _AppBackdropVideoViewState();
}

class _AppBackdropVideoViewState extends ConsumerState<AppBackdropVideoView>
    with WidgetsBindingObserver {
  final Object _viewOwner = Object();
  bool? _lastLayoutUsable;
  String? _lastSessionSignature;
  bool _usingFallback = false;
  bool _sourceStaleNotified = false;
  AppBackdropVideoSessionNotifier? _sessionNotifier;

  String get _effectiveSource {
    if (_usingFallback && widget.fallbackSource != null) {
      return widget.fallbackSource!;
    }
    return widget.source;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 提前抓住 notifier：dispose 之后再经 ref.read 取会抛
    // 「Cannot use ref after the widget was disposed」。
    _sessionNotifier = ref.read(appBackdropVideoSessionProvider.notifier);
  }

  @override
  void didUpdateWidget(AppBackdropVideoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final identityChanged =
        AppBackdropVideoSession.sourceIdentityOf(oldWidget.source) !=
        AppBackdropVideoSession.sourceIdentityOf(widget.source);
    if (identityChanged) {
      _usingFallback = false;
      _sourceStaleNotified = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ref
        .read(appBackdropVideoSessionProvider.notifier)
        .updateLifecycleState(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // 视图卸载（例如从 /portal 切到 /files、/photos）不等于壁纸失效：
    // 会话里的 libmpv 仍按 active 继续解码 4K。这里显式交还布局可用性，
    // 让会话暂停并清掉重试计时器；重新挂载时 postFrame 的 setLayoutUsable
    // 会把播放接回去。必须走微任务：dispose 期间直接改 Provider 状态会被
    // Riverpod 的构建期守卫拒绝。
    final notifier = _sessionNotifier;
    _sessionNotifier = null;
    if (notifier != null) {
      scheduleMicrotask(
        () => notifier.setLayoutUsable(false, owner: _viewOwner),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appBackdropVideoSessionProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final hasUsableLayout =
            constraints.maxWidth.isFinite &&
            constraints.maxHeight.isFinite &&
            constraints.maxWidth > 1 &&
            constraints.maxHeight > 1;
        // 主源打开失败且有备用源时切换;会话以路径变化驱动重新打开。
        if (session.openError != null &&
            !_usingFallback &&
            widget.fallbackSource != null &&
            widget.fallbackSource != widget.source) {
          _usingFallback = true;
          _lastSessionSignature = null;
          logFallbackOnce();
          _notifySourceStaleOnce();
        } else if (session.openError != null &&
            !_usingFallback &&
            widget.source.startsWith('http')) {
          _notifySourceStaleOnce();
        }
        final source = _effectiveSource;
        _syncSession(
          source: source,
          muted: widget.muted,
          active: widget.playing && hasUsableLayout,
          layoutUsable: hasUsableLayout,
        );
        // 视频层保持挂载:仅用透明度门控。拆卸 Video 会在 Android 后台
        // 纹理回收后重新创建纹理,表现为恢复瞬间黑屏再“重启”。
        // 全屏/尺寸切换时若短暂 !renderable,仍保持已有 controller
        // 的透明度 1,避免露出垫底层造成默认壁纸/黑屏闪帧。
        final hasController = session.controller != null;
        final visible = hasController && session.ready && session.renderable;
        final keepMountedOpacity = visible || (hasController && session.ready);
        if (!hasController) {
          return const SizedBox.shrink();
        }
        return RepaintBoundary(
          child: AnimatedOpacity(
            opacity: keepMountedOpacity ? 1 : 0,
            duration: MotionToken.reduced(
              context,
              const Duration(milliseconds: 80),
            ),
            curve: Curves.easeOut,
            alwaysIncludeSemantics: true,
            child: Video(
              key: ValueKey(session.controller),
              controller: session.controller!,
              fill: Colors.transparent,
              fit: widget.fit,
              controls: NoVideoControls,
              wakelock: false,
              pauseUponEnteringBackgroundMode: true,
              // 恢复播放统一由 AppBackdropVideoSession 按作用域与可见性裁决，
              // 避免停留在非壁纸页面时切回前台把背景视频误唤醒。
              resumeUponEnteringForegroundMode: false,
            ),
          ),
        );
      },
    );
  }

  bool _fallbackLogged = false;

  void logFallbackOnce() {
    if (_fallbackLogged) {
      return;
    }
    _fallbackLogged = true;
    devLog('背景视频主源打开失败,回退内置壁纸');
  }

  void _notifySourceStaleOnce() {
    if (_sourceStaleNotified) {
      return;
    }
    _sourceStaleNotified = true;
    widget.onSourceStale?.call();
  }

  void _syncSession({
    required String source,
    required bool muted,
    required bool active,
    required bool layoutUsable,
  }) {
    final sourceIdentity = AppBackdropVideoSession.sourceIdentityOf(source);
    final signature =
        '${widget.assetId}:$sourceIdentity:$muted:$active:$layoutUsable';
    if (_lastSessionSignature == signature &&
        _lastLayoutUsable == layoutUsable) {
      return;
    }
    _lastSessionSignature = signature;
    _lastLayoutUsable = layoutUsable;
    final assetId = widget.assetId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final notifier = ref.read(appBackdropVideoSessionProvider.notifier);
      notifier.setLayoutUsable(layoutUsable, owner: _viewOwner);
      notifier.configure(
        path: source,
        muted: muted,
        active: active,
        owner: _viewOwner,
        assetId: assetId,
      );
    });
  }
}

/// 纯只读视频纹理镜像：供桌面顶边羽化带复用同一份已解码 GPU 纹理，
/// 不创建第二套 Video/Player，也不干预播放会话生命周期。
class AppBackdropVideoMirror extends ConsumerWidget {
  const AppBackdropVideoMirror({
    required this.fit,
    required this.alignment,
    super.key,
  });

  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(appBackdropVideoSessionProvider);
    final controller = session.controller;
    if (controller == null || !session.ready) {
      return const SizedBox.shrink();
    }
    return ValueListenableBuilder<int?>(
      valueListenable: controller.id,
      builder: (context, textureId, _) {
        if (textureId == null) {
          return const SizedBox.shrink();
        }
        return ValueListenableBuilder<Rect?>(
          valueListenable: controller.rect,
          builder: (context, rect, _) {
            final width = rect?.width ?? 0;
            final height = rect?.height ?? 0;
            if (width <= 0 || height <= 0) {
              return const SizedBox.shrink();
            }
            return ClipRect(
              child: FittedBox(
                fit: fit,
                alignment: alignment,
                child: SizedBox(
                  width: width,
                  height: height,
                  child: Texture(
                    textureId: textureId,
                    filterQuality: FilterQuality.low,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
