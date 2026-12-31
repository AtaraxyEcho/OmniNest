part of 'movie_player_page.dart';

enum _MobileGestureMode { none, brightness, volume, seek }

/// 移动端播放器零依赖触屏手势、软件暗膜亮度、防误触锁屏与选集底部抽屉。
extension _MoviePlayerMobileGestures on _MoviePlayerPageState {
  static const double _maxDimOpacity = 0.80;
  // 留出系统侧滑返回与顶部状态栏下拉的安全边缘，防止手势误触抢占系统导航。
  static const double _edgeGestureExclusion = 32.0;

  /// 应用内软件暗膜亮度覆盖层（0%~80% 暗度，零第三方依赖）。
  Widget _buildBrightnessDimOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: ValueListenableBuilder<double>(
          valueListenable: _brightnessDim,
          builder: (_, dim, _) {
            if (dim <= 0.001) {
              return const SizedBox.shrink();
            }
            return ColoredBox(
              color: Colors.black.withValues(
                alpha: dim.clamp(0.0, _maxDimOpacity),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 触屏手势识别层：仅在既有移动播放器分支挂载纵向亮度/音量、横向拖进度与长按 2x 倍速。
  Widget _buildSurfaceGestureLayer(BuildContext context, PlaybackPlan plan) {
    final enableTouchGestures = _useMobilePlayerChrome(context);
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _handleSurfaceTap,
        onDoubleTapDown:
            (details) => _handleSurfaceDoubleTap(
              details,
              MediaQuery.sizeOf(context).width,
            ),
        onVerticalDragStart:
            enableTouchGestures
                ? (details) => _onVerticalGestureStart(context, details)
                : null,
        onVerticalDragUpdate:
            enableTouchGestures
                ? (details) => _onVerticalGestureUpdate(context, details)
                : null,
        onVerticalDragEnd:
            enableTouchGestures ? (_) => _resetTouchGesture() : null,
        onVerticalDragCancel: enableTouchGestures ? _resetTouchGesture : null,
        onHorizontalDragStart:
            enableTouchGestures
                ? (details) => _onHorizontalGestureStart(context, plan, details)
                : null,
        onHorizontalDragUpdate:
            enableTouchGestures
                ? (details) =>
                    _onHorizontalGestureUpdate(context, plan, details)
                : null,
        onHorizontalDragEnd:
            enableTouchGestures ? (_) => _onHorizontalGestureEnd() : null,
        onHorizontalDragCancel:
            enableTouchGestures ? _onHorizontalGestureCancel : null,
        onLongPressStart:
            enableTouchGestures ? (_) => _onLongPressSpeedStart() : null,
        onLongPressEnd:
            enableTouchGestures ? (_) => _onLongPressSpeedEnd() : null,
        onLongPressCancel: enableTouchGestures ? _onLongPressSpeedEnd : null,
      ),
    );
  }

  bool get _canRunTouchGesture =>
      !_screenLocked &&
      !_controlPanelOpen &&
      !_isInPipMode &&
      _playbackError == null;

  void _onVerticalGestureStart(BuildContext context, DragStartDetails details) {
    if (!_canRunTouchGesture) {
      _gestureMode = _MobileGestureMode.none;
      return;
    }
    final size = MediaQuery.sizeOf(context);
    final pos = details.localPosition;
    if (pos.dx < _edgeGestureExclusion ||
        pos.dx > size.width - _edgeGestureExclusion ||
        pos.dy < _edgeGestureExclusion ||
        pos.dy > size.height - _edgeGestureExclusion) {
      _gestureMode = _MobileGestureMode.none;
      return;
    }
    _gestureStartY = pos.dy;
    if (pos.dx < size.width / 2) {
      _gestureMode = _MobileGestureMode.brightness;
      _gestureStartValue = _brightnessDim.value;
    } else {
      _gestureMode = _MobileGestureMode.volume;
      _gestureStartValue = _volume;
    }
  }

  void _onVerticalGestureUpdate(
    BuildContext context,
    DragUpdateDetails details,
  ) {
    if (!_canRunTouchGesture || _gestureMode == _MobileGestureMode.none) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final height = MediaQuery.sizeOf(context).height.clamp(240.0, 2000.0);
    // 上滑为正变化（提亮/增音量），下滑为负变化（压暗/降音量）。
    final normalizedDelta =
        (_gestureStartY - details.localPosition.dy) / (height * 0.65);

    if (_gestureMode == _MobileGestureMode.brightness) {
      final nextDim = (_gestureStartValue - normalizedDelta * _maxDimOpacity)
          .clamp(0.0, _maxDimOpacity);
      _brightnessDim.value = nextDim;
      final percent = ((1.0 - nextDim) * 100).round().clamp(20, 100);
      _showTopOsd(
        icon:
            percent >= 65
                ? Icons.brightness_high_rounded
                : percent >= 40
                ? Icons.brightness_medium_rounded
                : Icons.brightness_low_rounded,
        label: l10n.videoBrightnessValue(percent),
      );
      return;
    }

    if (_gestureMode == _MobileGestureMode.volume) {
      final nextVolume = (_gestureStartValue + normalizedDelta * 100.0).clamp(
        0.0,
        100.0,
      );
      _volume = nextVolume;
      _isMuted = nextVolume <= 0;
      if (nextVolume > 0) {
        _volumeBeforeMute = nextVolume;
      }
      _volumeListenable.value = nextVolume;
      unawaited(_player.setVolume(nextVolume));
      _showTopOsd(
        icon:
            _isMuted
                ? Icons.volume_off_rounded
                : nextVolume < 50
                ? Icons.volume_down_rounded
                : Icons.volume_up_rounded,
        label: l10n.videoVolumeValue(nextVolume.round()),
      );
    }
  }

  Duration _resolveTotalDuration(PlaybackPlan plan) {
    if (plan.durationSeconds > 0) {
      return Duration(seconds: plan.durationSeconds);
    }
    return _player.state.duration;
  }

  void _onHorizontalGestureStart(
    BuildContext context,
    PlaybackPlan plan,
    DragStartDetails details,
  ) {
    if (!_canRunTouchGesture) {
      _gestureMode = _MobileGestureMode.none;
      return;
    }
    final width = MediaQuery.sizeOf(context).width;
    if (details.localPosition.dx < _edgeGestureExclusion ||
        details.localPosition.dx > width - _edgeGestureExclusion) {
      _gestureMode = _MobileGestureMode.none;
      return;
    }
    final total = _resolveTotalDuration(plan);
    if (total <= Duration.zero) {
      _gestureMode = _MobileGestureMode.none;
      return;
    }
    _gestureMode = _MobileGestureMode.seek;
    _gestureStartX = details.localPosition.dx;
    final current =
        _polledPosition.value > Duration.zero
            ? _polledPosition.value
            : _player.state.position;
    _gestureStartValue = current.inMilliseconds.toDouble();
    _gestureSeekTarget = current;
    _updateState(() => _isSeeking = true);
  }

  void _onHorizontalGestureUpdate(
    BuildContext context,
    PlaybackPlan plan,
    DragUpdateDetails details,
  ) {
    if (!_canRunTouchGesture || _gestureMode != _MobileGestureMode.seek) {
      return;
    }
    final total = _resolveTotalDuration(plan);
    if (total <= Duration.zero) {
      return;
    }
    final width = MediaQuery.sizeOf(context).width.clamp(240.0, 2000.0);
    // 横滑一整屏约对应 90 秒（短片按总时长收缩），兼顾精准与效率。
    final spanMs =
        total.inMilliseconds < 90000
            ? total.inMilliseconds.toDouble()
            : 90000.0;
    final deltaMs =
        ((details.localPosition.dx - _gestureStartX) / width) * spanMs;
    final targetMs =
        (_gestureStartValue + deltaMs)
            .clamp(0.0, total.inMilliseconds.toDouble())
            .round();
    final target = Duration(milliseconds: targetMs);
    _gestureSeekTarget = target;
    _seekListenable.value = (targetMs / total.inMilliseconds).clamp(0.0, 1.0);
    _showTopOsd(
      icon:
          deltaMs >= 0 ? Icons.fast_forward_rounded : Icons.fast_rewind_rounded,
      label:
          '${formatMoviePlayerDuration(target)} / '
          '${formatMoviePlayerDuration(total)}',
    );
  }

  void _onHorizontalGestureEnd() {
    if (_gestureMode != _MobileGestureMode.seek) {
      return;
    }
    final target = _gestureSeekTarget;
    _gestureMode = _MobileGestureMode.none;
    _gestureSeekTarget = null;
    if (target != null) {
      unawaited(_seekToPosition(target));
    } else if (_isSeeking) {
      _updateState(() => _isSeeking = false);
    }
  }

  void _onHorizontalGestureCancel() {
    if (_gestureMode != _MobileGestureMode.seek) {
      return;
    }
    _gestureMode = _MobileGestureMode.none;
    _gestureSeekTarget = null;
    if (_isSeeking) {
      _updateState(() => _isSeeking = false);
    }
  }

  void _resetTouchGesture() {
    if (_gestureMode == _MobileGestureMode.volume) {
      _schedulePersistVolume(_isMuted ? _volumeBeforeMute : _volume, _isMuted);
    }
    _gestureMode = _MobileGestureMode.none;
  }

  void _onLongPressSpeedStart() {
    if (!_canRunTouchGesture ||
        _longPressSpeedActive ||
        !_player.state.playing) {
      return;
    }
    _speedBeforeLongPress = _playbackSpeed;
    _longPressSpeedActive = true;
    unawaited(_player.setRate(2.0));
    _showTopOsd(
      icon: Icons.fast_forward_rounded,
      label: AppLocalizations.of(context).videoGestureLongPressSpeed('2.0'),
      holdFor: const Duration(seconds: 30),
    );
  }

  void _onLongPressSpeedEnd() {
    if (!_longPressSpeedActive) {
      return;
    }
    _longPressSpeedActive = false;
    unawaited(_player.setRate(_speedBeforeLongPress));
    _feedbackTimer?.cancel();
    if (mounted && _feedbackNotifier.value != null) {
      _feedbackNotifier.value = null;
    }
  }

  void _toggleScreenLock() {
    final l10n = AppLocalizations.of(context);
    final nextLocked = !_screenLocked;
    if (nextLocked) {
      _onLongPressSpeedEnd();
    }
    _updateState(() {
      _screenLocked = nextLocked;
      _showControls = !nextLocked;
    });
    if (nextLocked) {
      _hideTimer?.cancel();
      _showTopOsd(icon: Icons.lock_rounded, label: l10n.videoScreenLocked);
    } else {
      _showControlsAndRestartTimer();
      _showTopOsd(
        icon: Icons.lock_open_rounded,
        label: l10n.videoScreenUnlocked,
      );
    }
  }

  /// 移动端左侧浮动防误触锁屏按钮。
  Widget _buildScreenLockOverlay(BuildContext context) {
    if (!_useMobilePlayerChrome(context) ||
        _isInPipMode ||
        _playbackError != null) {
      return const SizedBox.shrink();
    }
    final visible = _showControls;
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final isPortrait = size.height > size.width;
    final lockButton = IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: MotionToken.reduced(context, MotionToken.fast),
        curve: MotionToken.curve,
        alwaysIncludeSemantics: true,
        child: MoviePlayerIconButton(
          icon: _screenLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
          iconSize: 22,
          size: 46,
          filled: true,
          selected: _screenLocked,
          tooltip:
              _screenLocked ? l10n.videoScreenLocked : l10n.videoScreenUnlocked,
          onPressed: _toggleScreenLock,
        ),
      ),
    );
    // 竖屏将锁屏钮放在底部 120dp 控制条之上，避免与进度条/底栏按钮重叠。
    if (isPortrait) {
      return Positioned(
        left: 16,
        bottom: 148 + MediaQuery.paddingOf(context).bottom,
        child: lockButton,
      );
    }
    return Positioned(
      left: 16,
      top: 0,
      bottom: 0,
      child: SafeArea(right: false, child: Center(child: lockButton)),
    );
  }

  /// 播放器内选集底部抽屉（始终锁定深色播放器主题，避免浅色模式下白底穿透黑屏播放器）。
  void _showEpisodesPanel(MovieVideoItem currentItem) {
    final seriesId = currentItem.seriesId;
    final seasonNumber = currentItem.seasonNumber;
    if (seriesId == null || seasonNumber == null) {
      return;
    }
    _onPanelOpening();
    final userAccent = ref.read(desktopAppearanceProvider).accent;
    final darkEnv = MobileEnvPalette.resolveFor(
      brightness: Brightness.dark,
      accent: userAccent,
      solidSurface: LowPerfScope.isSolidSurface(context),
    );
    final playerTheme = OmniNestTheme.dark().withEnvPalette(darkEnv);
    showMobileModalSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      presentation: MobileSheetPresentation.sideDrawer,
      sheetSize: MobileSheetSize.standard,
      backgroundColor: Colors.transparent,
      barrierColor: darkEnv.modalScrim,
      builder:
          (sheetContext) => Theme(
            data: playerTheme,
            child: MobileSheetSemantics(
              child: _PlayerEpisodesSheet(
                seriesId: seriesId,
                seasonNumber: seasonNumber,
                currentEpisodeId: widget.videoItemId,
                onSelect: (episode) {
                  Navigator.of(sheetContext).pop();
                  if (episode.id != widget.videoItemId) {
                    unawaited(_playEpisode(episode));
                  }
                },
              ),
            ),
          ),
    ).whenComplete(_onPanelClosed);
  }
}

class _PlayerEpisodesSheet extends ConsumerWidget {
  const _PlayerEpisodesSheet({
    required this.seriesId,
    required this.seasonNumber,
    required this.currentEpisodeId,
    required this.onSelect,
  });

  final String seriesId;
  final int seasonNumber;
  final String currentEpisodeId;
  final ValueChanged<MovieVideoItem> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final seasonAsync = ref.watch(
      movieSeasonDetailProvider(
        SeasonKey(seriesId: seriesId, seasonNumber: seasonNumber),
      ),
    );
    final maxHeight = MediaQuery.sizeOf(context).height * 0.65;

    final tabletModal = isMobileTabletModal(context);
    final sideDrawer = isMobileSideDrawer(context);
    final shell = MobileModalGlassShell(
      forceDark: true,
      child: SafeArea(
        top: false,
        bottom: !tabletModal,
        child: Column(
          mainAxisSize: sideDrawer ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (tabletModal)
              const SizedBox(height: 16)
            else
              const MobileSheetDragHandle(topMargin: 10, bottomMargin: 10),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
              child: Text(
                l10n.videoEpisodeList,
                style: TextStyle(
                  fontFamily: AppTypography.serifFamily,
                  fontFamilyFallback: AppTypography.serifFamilyFallback,
                  fontSize: AppTypography.titleLarge,
                  color: env.ink,
                ),
              ),
            ),
            Divider(height: 1, color: env.line09),
            Flexible(
              child: seasonAsync.when(
                loading:
                    () => const Padding(
                      padding: EdgeInsets.all(24),
                      child: AppLoading(),
                    ),
                error:
                    (error, _) => Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        failureToast(l10n, l10n.videoEpisodeList, error),
                        style: TextStyle(
                          fontSize: AppTypography.bodyMedium,
                          color: env.inkMuted,
                        ),
                      ),
                    ),
                data: (season) {
                  final episodes = season.episodes;
                  if (episodes.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.videoNoMediaItems,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: AppTypography.bodyMedium,
                          color: env.inkMuted,
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                    itemCount: episodes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final ep = episodes[index];
                      final active = ep.id == currentEpisodeId;
                      final epNum = ep.episodeNumber ?? (index + 1);
                      final title =
                          ep.cleanEpisodeTitle?.trim().isNotEmpty == true
                              ? ep.cleanEpisodeTitle!.trim()
                              : ep.title;
                      return Material(
                        color:
                            active
                                ? env.accentInk.withValues(alpha: 0.14)
                                : env.surfaceGlass,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => onSelect(ep),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color:
                                    active
                                        ? env.accentInk.withValues(alpha: 0.45)
                                        : env.line10,
                              ),
                            ),
                            child: Row(
                              children: [
                                Text(
                                  'E${epNum.toString().padLeft(2, '0')}',
                                  style: TextStyle(
                                    fontFamily: AppTypography.monoFamily,
                                    fontFamilyFallback:
                                        AppTypography.monoFamilyFallback,
                                    fontSize: AppTypography.bodySmall,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        active ? env.accentInk : env.inkMuted,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: AppTypography.bodyMedium,
                                      fontWeight:
                                          active
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                      color: active ? env.accentInk : env.ink,
                                    ),
                                  ),
                                ),
                                if (active)
                                  Icon(
                                    Icons.equalizer_rounded,
                                    size: 18,
                                    color: env.accentInk,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (sideDrawer) {
      return shell;
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: 620),
      child: shell,
    );
  }
}
