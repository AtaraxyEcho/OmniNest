part of 'app_backdrop_video_session.dart';

/// 应用背景视频会话可观察状态。
class AppBackdropVideoState {
  const AppBackdropVideoState({
    this.controller,
    this.renderable = true,
    this.openError,
    this.opening = false,
    this.generation = 0,
    this.sourceIdentity = '',
    this.diagnostics,
  });

  final VideoController? controller;
  final bool renderable;
  final Object? openError;
  final bool opening;
  final int generation;
  final String sourceIdentity;
  final AppBackdropVideoDiagnostics? diagnostics;

  bool get ready => controller != null;

  AppBackdropVideoState copyWith({
    VideoController? controller,
    bool? renderable,
    Object? openError,
    bool? opening,
    int? generation,
    String? sourceIdentity,
    AppBackdropVideoDiagnostics? diagnostics,
  }) {
    return AppBackdropVideoState(
      controller: controller ?? this.controller,
      renderable: renderable ?? this.renderable,
      openError: openError ?? this.openError,
      opening: opening ?? this.opening,
      generation: generation ?? this.generation,
      sourceIdentity: sourceIdentity ?? this.sourceIdentity,
      diagnostics: diagnostics ?? this.diagnostics,
    );
  }
}

/// 应用背景视频会话的只读诊断快照。
class AppBackdropVideoDiagnostics {
  const AppBackdropVideoDiagnostics({
    required this.activePath,
    required this.successfulOpenCount,
    required this.retryCount,
    required this.textureCount,
    required this.active,
    this.disposeFailureCount = 0,
  });

  final String? activePath;
  final int successfulOpenCount;
  final int retryCount;
  final int textureCount;
  final bool active;

  /// 累计的原生播放器释放失败次数；非 0 时应查显存是否残留解码器。
  final int disposeFailureCount;
}

class AppBackdropVideoSessionNotifier extends Notifier<AppBackdropVideoState> {
  AppBackdropVideoSessionNotifier() : _session = AppBackdropVideoSession._();

  final AppBackdropVideoSession _session;

  @override
  AppBackdropVideoState build() {
    ref.onDispose(_session.dispose);
    _session._onStateChanged = () => state = _session._snapshot();
    return _session._snapshot();
  }

  void configure({
    required String? path,
    required bool muted,
    required bool active,
  }) {
    _session.configure(path: path, muted: muted, active: active);
  }

  void setLayoutUsable(bool usable) => _session.setLayoutUsable(usable);

  void setWindowMinimized(bool minimized) =>
      _session.setWindowMinimized(minimized);

  void updateLifecycleState(AppLifecycleState lifecycleState) {
    _session.updateLifecycleState(lifecycleState);
  }

  void retry() => _session.retry();

  static void retryPath(String path) => AppBackdropVideoSession.retryPath(path);

  static String sourceIdentityOf(String path) =>
      AppBackdropVideoSession.sourceIdentityOf(path);
}

class _DetachedVideoSession {
  const _DetachedVideoSession({required this.player, this.positionSub});

  final Player player;
  final StreamSubscription<Duration>? positionSub;
}
