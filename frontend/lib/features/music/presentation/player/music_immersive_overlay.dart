import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/utils/fullscreen_helper.dart' as fs;
import 'package:omninest/core/window/window_chrome_controller.dart';
import 'package:omninest/core/widgets/app_fullscreen_control.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';
import 'package:omninest/features/music/presentation/player/music_mobile_now_playing.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_player.dart';
import 'package:omninest/features/music/application/music_sleep_timer_controller.dart';
import 'package:omninest/features/music/application/music_immersive_controller.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_style.dart';
import 'package:omninest/app/theme/feature/music_chrome_colors.dart';

/// Music Deck 使用的全平台沉浸播放覆盖层。
class MusicImmersiveOverlay extends ConsumerStatefulWidget {
  const MusicImmersiveOverlay({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  ConsumerState<MusicImmersiveOverlay> createState() =>
      _MusicImmersiveOverlayState();
}

class _MusicImmersiveOverlayState extends ConsumerState<MusicImmersiveOverlay> {
  bool _topBarHovered = false;
  bool _webFullscreen = false;
  late final MusicImmersiveController _immersiveController;
  late final WindowChromeController _windowChromeController;

  @override
  void initState() {
    super.initState();
    _windowChromeController = ref.read(windowChromeControllerProvider.notifier);
    // 壳层顶栏据此把门户沉浸按钮切换为「退出沉浸播放」（D-006）。
    // 帧尾激活/微任务注销避开 Riverpod 构建期修改断言；控制器自带
    // ref.mounted 守卫，注销晚于容器销毁时仅清理处理器。
    _immersiveController = ref.read(musicImmersiveControllerProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _immersiveController.activate(widget.onClose);
      }
    });
    if (kIsWeb) {
      _webFullscreen = fs.isFullscreen;
      fs.addFullscreenChangeListener(_handleWebFullscreenChange);
    }
  }

  void _handleWebFullscreenChange(bool active) {
    if (mounted) {
      setState(() => _webFullscreen = active);
    } else {
      _webFullscreen = active;
    }
  }

  @override
  void dispose() {
    Future.microtask(_immersiveController.deactivate);
    if (kIsWeb) {
      fs.removeFullscreenChangeListener(_handleWebFullscreenChange);
      if (fs.isFullscreen) {
        fs.toggleFullscreen();
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    // 移动端托管壳层（含宽屏平板/移动 Web）始终走分页式 MusicMobileNowPlaying，
    // 确保封面页与歌词页严格分离、绝不回退到桌面端单页并排视图。
    final fullVisual =
        !MobileShellScope.isHosted(context) &&
        (isDesktopPlatform || kIsWeb) &&
        width >= 900;
    final safeTop = MediaQuery.paddingOf(context).top;
    final windowChrome = ref.watch(windowChromeControllerProvider);
    final hosted = MobileShellScope.isHosted(context);
    final overlayBody = Material(
      type: MaterialType.transparency,
      // F11 由 app.dart 全局按键处理器分发，本层不得再绑 F11
      //（硬件层与焦点树双重派发）；全屏走手动全屏，不设页面租约。
      child: Focus(
        autofocus: true,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            widget.onClose();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        // 移动端 MusicMobileNowPlaying 自带 100% 不透明基底，不得切全局壁纸策略；
        // 桌面端由应用背景宿主提供沉浸壁纸，保留 AppBackdropSceneScope。
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (fullVisual)
              MusicImmersivePlayer(reservedTopInset: safeTop + 58)
            else
              MusicMobileNowPlaying(onClose: widget.onClose),
            if (fullVisual)
              Positioned(
                top: safeTop + 14,
                left: 12,
                right: 12,
                child: _buildDesktopTopBar(
                  context,
                  isFullscreen:
                      kIsWeb ? _webFullscreen : windowChrome.isFullscreen,
                ),
              ),
          ],
        ),
      ),
    );
    if (hosted) {
      // 移动端播放页是非不透明上滑模态路由且自带不透明背景：若再向全局宿主注册
      // musicImmersive（opacity 1.0 / blur 0，与首页同档），进出滑移期间会把下层
      // 媒体库/文件/阅读页的背景短暂切换成高亮首页壁纸造成闪烁。
      return overlayBody;
    }
    return AppBackdropSceneScope(
      owner: 'music.immersive',
      policy: AppBackdropPolicy.musicImmersive,
      pathPrefix: '/music',
      child: overlayBody,
    );
  }

  Widget _buildDesktopTopBar(
    BuildContext context, {
    required bool isFullscreen,
  }) {
    final visible = !isFullscreen || _topBarHovered;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      // 沉浸播放覆盖层会遮住壳层标题栏，顶栏空白区域必须继续承担
      // 无边框窗口的拖拽入口；按钮自身仍优先响应点击。
      onPanStart:
          isDesktopPlatform
              ? (_) => _windowChromeController.startDragging()
              : null,
      onDoubleTap:
          isDesktopPlatform ? _windowChromeController.toggleMaximize : null,
      child: SizedBox(
        height: 58,
        child: MouseRegion(
          onEnter: (_) => _setTopBarHovered(true),
          onExit: (_) => _setTopBarHovered(false),
          child: IgnorePointer(
            ignoring: !visible,
            child: AnimatedSlide(
              offset: visible ? Offset.zero : const Offset(0, -0.78),
              duration: MusicImmersiveMotion.duration(
                context,
                const Duration(milliseconds: 220),
              ),
              curve: Curves.easeOutCubic,
              child: AnimatedOpacity(
                opacity: visible ? 1 : 0,
                duration: MusicImmersiveMotion.duration(
                  context,
                  const Duration(milliseconds: 180),
                ),
                curve: Curves.easeOutCubic,
                // 全屏下顶栏淡出时保留语义子树：透明度归零会整棵移除顶栏语义，
                // 鼠标移入再整棵加回，会让 Windows 辅助功能桥反复重建 AXTree。
                // 交互本身由外层 IgnorePointer 屏蔽，读屏仍能读到顶栏按钮。
                alwaysIncludeSemantics: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildBackButton(context),
                    const SleepTimerBadge(),
                    const Spacer(),
                    AppFullscreenButton(
                      isFullscreen: isFullscreen,
                      foregroundColor: MusicImmersivePalette.digital.text,
                      accentColor: MusicImmersivePalette.digital.accent,
                      onPressed: _toggleFullscreen,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBackButton(BuildContext context) {
    return IconButton(
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: widget.onClose,
      style: IconButton.styleFrom(
        backgroundColor: MusicChromeColors.immersiveOverlayBg,
        foregroundColor: Colors.white,
        side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
      ),
      icon: const Icon(Icons.arrow_back_rounded, size: 21),
    );
  }

  void _toggleFullscreen() {
    if (kIsWeb) {
      fs.toggleFullscreen();
      return;
    }
    // 手动全屏统一入口：无沉浸租约时切换全屏，有则先退出沉浸页。
    unawaited(_windowChromeController.toggleFullscreen());
  }

  void _setTopBarHovered(bool hovered) {
    if (_topBarHovered == hovered) {
      return;
    }
    setState(() => _topBarHovered = hovered);
  }
}

/// 定时关闭倒计时徽标：未开启时不占位。
class SleepTimerBadge extends ConsumerWidget {
  const SleepTimerBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(musicSleepTimerControllerProvider);
    final remaining = timer.remaining;
    if (remaining == null) {
      return const SizedBox.shrink();
    }
    final minutes = remaining.inMinutes;
    final seconds = remaining.inSeconds % 60;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.nightlight_round, size: 14, color: Colors.white70),
            const SizedBox(width: 5),
            Text(
              '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
              style: TextStyle(
                color: Colors.white70,
                fontSize: AppTypography.bodySmall,
                fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
