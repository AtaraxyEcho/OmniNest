part of 'movie_player_page.dart';

/// Web fMP4 流 seek 后的探测上限：与旧的固定盲等同值，
/// 只是不再无条件等满。
const Duration _seekSettleTimeout = Duration(milliseconds: 800);

/// 集中处理播放器键盘、手势、面板和剧集导航交互。
extension _MoviePlayerPageInteractions on _MoviePlayerPageState {
  KeyEventResult _handleKey(
    KeyEvent event,
    PlaybackPlan plan, {
    required bool isFullscreen,
    MovieVideoItem? previousEpisode,
    MovieVideoItem? nextEpisode,
  }) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_controlPanelOpen || _isTextInputFocused()) {
      return KeyEventResult.ignored;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final action = resolveMoviePlayerKeyboardAction(
      event.logicalKey,
      shiftPressed: HardwareKeyboard.instance.isShiftPressed,
      isWeb: isWebPlatform,
    );
    if (action == null) {
      return KeyEventResult.ignored;
    }
    if (event is KeyRepeatEvent && !isRepeatableMoviePlayerAction(action)) {
      return KeyEventResult.handled;
    }
    switch (action) {
      case MoviePlayerKeyboardAction.playPause:
        unawaited(_requestPlayPause());
        break;
      case MoviePlayerKeyboardAction.seekBackward5:
        _seekWithFeedback(-5);
        break;
      case MoviePlayerKeyboardAction.seekForward5:
        _seekWithFeedback(5);
        break;
      case MoviePlayerKeyboardAction.seekBackward10:
        _seekWithFeedback(-10);
        break;
      case MoviePlayerKeyboardAction.seekForward10:
        _seekWithFeedback(10);
        break;
      case MoviePlayerKeyboardAction.volumeUp:
        _changeVolume(5);
        break;
      case MoviePlayerKeyboardAction.volumeDown:
        _changeVolume(-5);
        break;
      case MoviePlayerKeyboardAction.toggleMute:
        _toggleMute();
        break;
      case MoviePlayerKeyboardAction.toggleSubtitle:
        _toggleSubtitle(plan);
        break;
      case MoviePlayerKeyboardAction.toggleFullscreen:
        // 键盘只走 F；F11 由 app.dart 全局 handler 处理，避免双重切换。
        _toggleFullscreen();
        break;
      case MoviePlayerKeyboardAction.speedDown:
        _changePlaybackSpeed(-0.25);
        break;
      case MoviePlayerKeyboardAction.speedUp:
        _changePlaybackSpeed(0.25);
        break;
      case MoviePlayerKeyboardAction.cycleAspectRatio:
        _cycleAspectRatio();
        break;
      case MoviePlayerKeyboardAction.previousEpisode:
        if (previousEpisode != null) {
          unawaited(_playEpisode(previousEpisode));
        }
        break;
      case MoviePlayerKeyboardAction.nextEpisode:
        if (nextEpisode != null) {
          unawaited(_playEpisode(nextEpisode));
        }
        break;
      case MoviePlayerKeyboardAction.escape:
        if (isFullscreen) {
          _toggleFullscreen();
        } else {
          unawaited(_exitPlayer());
        }
        break;
    }
    _showControlsAndRestartTimer();
    return KeyEventResult.handled;
  }

  bool _isTextInputFocused() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    return focusContext?.widget is EditableText ||
        focusContext?.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  Future<void> _requestPlayPause() async {
    if (_playPausePending || _isBuffering) {
      return;
    }
    if (!_playPauseGate.accept(DateTime.now())) {
      return;
    }
    _playPausePending = true;
    final wasPlaying = _player.state.playing;
    // 样例 `Movies.tsx:144` 的 `doFlash(p ? "pause" : "play")`：切换瞬间
    // 画面正中闪一枚动作图标，和 `.v-flash` 的 .7s 淡出同步。
    _showCenterFlash(
      wasPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
    );
    try {
      if (wasPlaying) {
        await _player.pause();
      } else {
        await _player.play();
      }
      _wasPlayingBeforeBuffering = false;
      _showControlsAndRestartTimer();
    } finally {
      _playPausePending = false;
    }
  }

  void _handleSurfaceTap() {
    if (_controlPanelOpen) {
      return;
    }
    if (_useMobilePlayerChrome(context)) {
      _toggleControlsVisibility();
      return;
    }
    // 桌面与 Web 的既有习惯：点击画面切换播放/暂停（有无控制栏均生效）。
    unawaited(_requestPlayPause());
    _showControlsAndRestartTimer();
  }

  void _handleSurfaceDoubleTap(TapDownDetails details, double width) {
    if (_screenLocked) {
      return;
    }
    if (!_useMobilePlayerChrome(context)) {
      _toggleFullscreen();
      return;
    }
    // 样例 .mxp 三段双击手势区：左侧 35% 快退 10s，中间 30% 播放/暂停，右侧 35% 快进 10s。
    final fraction = width > 0 ? details.localPosition.dx / width : 0.5;
    if (fraction < 0.35) {
      _seekWithFeedback(-10);
    } else if (fraction > 0.65) {
      _seekWithFeedback(10);
    } else {
      unawaited(_requestPlayPause());
    }
  }

  void _seekWithFeedback(int seconds) {
    _seekRelative(seconds);
    final l10n = AppLocalizations.of(context);
    _showActionFeedback(
      icon: seconds < 0 ? Icons.replay_10_rounded : Icons.forward_10_rounded,
      label:
          seconds < 0
              ? l10n.videoSeekBackwardSeconds(seconds.abs())
              : l10n.videoSeekForwardSeconds(seconds),
      placement:
          seconds < 0
              ? MoviePlayerFeedbackPlacement.left
              : MoviePlayerFeedbackPlacement.right,
    );
  }

  /// 等待播放器报出与 seek 前不同的位置；到上限仍没报出就带着当前状态去判定。
  ///
  /// `orElse` 是必需的：`_player.dispose()` 后这条流会关闭，firstWhere 在没有
  /// 匹配元素时默认抛 StateError，而退场路径正会撞上它。
  Future<void> _awaitSeekProgress(Duration positionBeforeSeek) async {
    await _player.stream.position
        .firstWhere(
          (position) => position != positionBeforeSeek,
          orElse: () => positionBeforeSeek,
        )
        .timeout(_seekSettleTimeout, onTimeout: () => _player.state.position);
  }

  void _showActionFeedback({
    required IconData icon,
    required String label,
    required MoviePlayerFeedbackPlacement placement,
    Duration holdFor = const Duration(milliseconds: 650),
  }) {
    _feedbackTimer?.cancel();
    final sequence = (_feedbackNotifier.value?.sequence ?? 0) + 1;
    // 通过独立 ValueNotifier 刷新 OSD，避免亮度/音量/进度滑动 60-120Hz 触发整页重建。
    _feedbackNotifier.value = _PlayerFeedback(
      icon: icon,
      label: label,
      placement: placement,
      sequence: sequence,
    );
    _feedbackTimer = Timer(holdFor, () {
      if (mounted) {
        _feedbackNotifier.value = null;
      }
    });
  }

  /// 顶部中央毛玻璃 OSD（样例 `.v-osd`）：全端音量、亮度、倍速、拖进度、锁屏与音轨/字幕变化反馈。
  void _showTopOsd({
    required IconData icon,
    required String label,
    Duration holdFor = const Duration(milliseconds: 1200),
  }) {
    _showActionFeedback(
      icon: icon,
      label: label,
      placement: MoviePlayerFeedbackPlacement.top,
      holdFor: holdFor,
    );
  }

  Future<void> _loadPersistedSubtitleScale() async {
    try {
      final scale = await ref.read(videoSubtitleScaleProvider.future);
      if (mounted && scale != _subtitleScale) {
        _updateState(() => _subtitleScale = scale);
      }
    } on Object {
      // 测试或本地存储不可用时静默保留默认 1.0 倍率。
    }
  }

  /// 画面上的短时反馈层：中央动作闪现 + 快进/快退文字条。
  /// 构建逻辑放 part 里，避免继续给已登记行数基线的主文件加行。
  List<Widget> _actionOverlays() {
    final flash = _flash;
    return <Widget>[
      ValueListenableBuilder<_PlayerFeedback?>(
        valueListenable: _feedbackNotifier,
        builder: (context, feedback, _) {
          if (feedback == null) {
            return const SizedBox.shrink();
          }
          // 顶部 OSD 在持续拖拽期间保持稳定 Key，复用单层 BackdropFilter 不重建。
          final Key feedbackKey =
              feedback.placement == MoviePlayerFeedbackPlacement.top
                  ? const ValueKey<String>('player-top-osd')
                  : ValueKey<int>(feedback.sequence);
          return MoviePlayerActionFeedback(
            key: feedbackKey,
            icon: feedback.icon,
            label: feedback.label,
            placement: feedback.placement,
          );
        },
      ),
      if (flash != null)
        MoviePlayerCenterFlash(
          key: ValueKey('player-flash-${flash.sequence}'),
          icon: flash.icon,
        ),
    ];
  }

  void _showCenterFlash(IconData icon) {
    _flashTimer?.cancel();
    final sequence = (_flash?.sequence ?? 0) + 1;
    _updateState(() {
      _flash = _FlashCue(icon: icon, sequence: sequence);
    });
    // 与动画同长：动画跑完就把整层摘掉，空闲时不留 Overlay 成本。
    _flashTimer = Timer(MotionToken.playerFlash, () {
      if (mounted) {
        _updateState(() => _flash = null);
      }
    });
  }

  void _changeVolume(double delta) {
    _updateState(() {
      _volume = (_volume + delta).clamp(0.0, 100.0);
      _isMuted = _volume <= 0;
    });
    _volumeListenable.value = _volume;
    unawaited(_player.setVolume(_volume));
    _showTopOsd(
      icon:
          _isMuted
              ? Icons.volume_off_rounded
              : _volume < 50
              ? Icons.volume_down_rounded
              : Icons.volume_up_rounded,
      label: '${_volume.round()}%',
    );
  }

  void _changePlaybackSpeed(double delta) {
    final speed = ((_playbackSpeed + delta).clamp(0.5, 2.0) * 4).round() / 4;
    if (speed == _playbackSpeed) {
      return;
    }
    _updateState(() => _playbackSpeed = speed);
    unawaited(_player.setRate(speed));
    _showTopOsd(
      icon: Icons.speed_rounded,
      label:
          '${speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 2)}x',
    );
  }

  void _showAudioPanel(PlaybackPlan plan) {
    if (!mounted) return;
    _onPanelOpening();
    showAudioSheet(
      context: context,
      audioMode: _audioMode,
      audioCodec: plan.audioCodec,
      showStreamModes: isWebPlatform && plan.hasAudioCache,
      audioTracks: _availableAudioTracks,
      activeAudioTrackId: _activeAudioTrackId,
      onSwitch: _switchAudioMode,
      onSelectTrack: _selectAudioTrack,
      onClosed: _onPanelClosed,
    );
  }

  void _showSubtitlePanel(PlaybackPlan plan) {
    if (!mounted) return;
    _onPanelOpening();
    showSubtitleSheet(
      context: context,
      plan: plan,
      activeSubtitleId: _activeSubtitleId,
      embeddedSubtitles: _embeddedSubtitlesFor(plan),
      importedSubtitle: _importedSubtitle,
      onSelect: _selectSubtitle,
      onSelectEmbedded: _selectEmbeddedSubtitle,
      onImport: _importSubtitle,
      onDisable: _disableSubtitle,
      onClosed: _onPanelClosed,
      subtitleScale: _subtitleScale,
      onSubtitleScaleChanged: (scale) {
        _updateState(() => _subtitleScale = scale);
        unawaited(
          ref.read(videoSubtitleScaleProvider.notifier).setScale(scale),
        );
      },
    );
  }

  void _showSpeedPanel() {
    if (!mounted) return;
    _onPanelOpening();
    showSpeedSheet(
      context: context,
      currentSpeed: _playbackSpeed,
      speedOptions: _MoviePlayerPageState._speedOptions,
      onSelect: (speed) {
        _updateState(() => _playbackSpeed = speed);
        unawaited(_player.setRate(speed));
        _showTopOsd(
          icon: Icons.speed_rounded,
          label:
              '${speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 2)}x',
        );
      },
      onClosed: _onPanelClosed,
    );
  }

  void _showAspectRatioPanel() {
    if (!mounted) return;
    _onPanelOpening();
    showAspectRatioSheet(
      context: context,
      currentRatio: _aspectRatio,
      isFill: _isFill,
      onSelect: (option) {
        _updateState(() {
          _aspectRatio = option.ratio;
          _isFill = option.isFill;
        });
        _showTopOsd(icon: option.icon, label: option.label);
      },
      onClosed: _onPanelClosed,
    );
  }

  void _cyclePlaybackSpeed() {
    const options = _MoviePlayerPageState._speedOptions;
    final currentIdx = options.indexWhere(
      (s) => (s - _playbackSpeed).abs() < 0.01,
    );
    final nextSpeed = options[(currentIdx + 1) % options.length];
    _updateState(() => _playbackSpeed = nextSpeed);
    unawaited(_player.setRate(nextSpeed));
    _showTopOsd(
      icon: Icons.speed_rounded,
      label:
          '${nextSpeed.toStringAsFixed(nextSpeed == nextSpeed.roundToDouble() ? 0 : 2)}x',
    );
  }

  void _showSettingsPanel(PlaybackPlan plan) {
    _onPanelOpening();
    if (_useMobilePlayerChrome(context)) {
      showMergedMobileSettingsSheet(
        context: context,
        plan: plan,
        playbackSpeed: _playbackSpeed,
        speedOptions: _MoviePlayerPageState._speedOptions,
        currentRatio: _aspectRatio,
        isFill: _isFill,
        currentRatioLabel: _currentRatioLabel,
        audioMode: _audioMode,
        activeSubtitleId: _activeSubtitleId,
        subtitleScale: _subtitleScale,
        isMuted: _isMuted,
        onSelectSpeed: (speed) {
          _updateState(() => _playbackSpeed = speed);
          unawaited(_player.setRate(speed));
          _showTopOsd(
            icon: Icons.speed_rounded,
            label:
                '${speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 2)}x',
          );
        },
        onSelectAspectRatio: (option) {
          _updateState(() {
            _aspectRatio = option.ratio;
            _isFill = option.isFill;
          });
          _showTopOsd(icon: option.icon, label: option.label);
        },
        onAudioTap:
            _hasAudioControls(plan) ? () => _showAudioPanel(plan) : null,
        onSubtitleTap: () => _showSubtitlePanel(plan),
        onSubtitleScaleChanged: (scale) {
          _updateState(() => _subtitleScale = scale);
          unawaited(
            ref.read(videoSubtitleScaleProvider.notifier).setScale(scale),
          );
        },
        onToggleMute: _toggleMute,
        onInfoTap: () => _showInfoPanel(plan),
        onClosed: _onPanelClosed,
      );
      return;
    }
    showSettingsSheet(
      context: context,
      plan: plan,
      playbackSpeed: _playbackSpeed,
      currentRatioLabel: _currentRatioLabel,
      audioMode: _audioMode,
      activeSubtitleId: _activeSubtitleId,
      onSpeedTap: _showSpeedPanel,
      onAspectRatioTap: _showAspectRatioPanel,
      onAudioTap: _hasAudioControls(plan) ? () => _showAudioPanel(plan) : null,
      onSubtitleTap: () => _showSubtitlePanel(plan),
      onInfoTap: () => _showInfoPanel(plan),
      onClosed: _onPanelClosed,
    );
  }

  void _showInfoPanel(PlaybackPlan plan) {
    if (!mounted) return;
    _onPanelOpening();
    showPlaybackInfo(
      context: context,
      plan: plan,
      audioMode: _audioMode,
      currentRatioLabel: _currentRatioLabel,
      volume: _volume,
      isMuted: _isMuted,
      onClosed: _onPanelClosed,
    );
  }

  void _onPanelOpening() {
    _hideTimer?.cancel();
    _openPanelCount++;
    if (!_showControls) {
      _updateState(() => _showControls = true);
    }
  }

  void _onPanelClosed() {
    if (_openPanelCount > 0) {
      _openPanelCount--;
    }
    if (!_controlPanelOpen) {
      _showControlsAndRestartTimer();
    }
  }

  ({MovieVideoItem? previous, MovieVideoItem? next}) _watchEpisodeNavigation(
    MovieVideoItem? item,
  ) => _episodeNavigation(item, watch: true);

  /// 求同季相邻剧集。
  ///
  /// [watch] 为 true 时供 build 使用（剧集数据变化会重算）；片尾连播只需要
  /// 事件发生那一刻的快照，用 [watch] 为 false 走 read，避免在监听里 watch 触发重建。
  ({MovieVideoItem? previous, MovieVideoItem? next}) _episodeNavigation(
    MovieVideoItem? item, {
    required bool watch,
  }) {
    final seriesId = item?.seriesId;
    final seasonNumber = item?.seasonNumber;
    if (seriesId == null || seasonNumber == null) {
      return (previous: null, next: null);
    }
    final seasonProvider = movieSeasonDetailProvider(
      SeasonKey(seriesId: seriesId, seasonNumber: seasonNumber),
    );
    final season =
        (watch ? ref.watch(seasonProvider) : ref.read(seasonProvider))
            .asData
            ?.value;
    if (season == null || season.episodes.isEmpty) {
      return (previous: null, next: null);
    }
    final episodes = season.episodes;
    final currentIndex = episodes.indexWhere(
      (episode) => episode.id == widget.videoItemId,
    );
    if (currentIndex < 0) {
      return (previous: null, next: null);
    }
    return (
      previous: currentIndex > 0 ? episodes[currentIndex - 1] : null,
      next:
          currentIndex < episodes.length - 1
              ? episodes[currentIndex + 1]
              : null,
    );
  }

  String? _episodeContext(MovieVideoItem? item) {
    final seasonNumber = item?.seasonNumber;
    final episodeNumber = item?.episodeNumber;
    if (seasonNumber == null || episodeNumber == null) {
      return null;
    }
    return AppLocalizations.of(
      context,
    ).videoSeasonEpisodeLabel(seasonNumber, episodeNumber);
  }

  /// 桌面端顶栏副标题（样例 `Movies.tsx` 播放器顶栏）：剧集显示季/集号，电影显示年份·类型·画质。
  String? _topBarSubtitle(MovieVideoItem? item, {required PlaybackPlan plan}) {
    final episodeLabel = _episodeContext(item);
    final rawEpisodeTitle = item?.cleanEpisodeTitle?.trim();
    // 避免季集号已含「第 N 集」而单集标题同为「第 N 集」时拼出「第 2 季 · 第 4 集 · 第 4 集」。
    final episodeTitle =
        rawEpisodeTitle != null &&
                rawEpisodeTitle.isNotEmpty &&
                (episodeLabel == null ||
                    !episodeLabel
                        .replaceAll(' ', '')
                        .endsWith(rawEpisodeTitle.replaceAll(' ', '')))
            ? rawEpisodeTitle
            : null;
    final parts = <String>[
      if (episodeLabel != null) episodeLabel,
      if (episodeTitle != null) episodeTitle,
      if (episodeLabel == null && item?.releaseDate != null)
        '${item!.releaseDate!.year}',
      if (episodeLabel == null && item != null && item.genres.isNotEmpty)
        item.genres.take(2).join(' / '),
      if ((item?.resolutionHeight ?? 0) >= 2160)
        '4K'
      else if ((item?.resolutionHeight ?? 0) >= 1080)
        '1080p'
      else if ((item?.resolutionHeight ?? 0) > 0)
        '${item!.resolutionHeight}p'
      else if (plan.videoCodec case final codec? when codec.isNotEmpty)
        codec.toUpperCase(),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Future<void> _playEpisode(MovieVideoItem episode) async {
    _onLongPressSpeedEnd();
    await _syncAndRefreshHistory();
    if (mounted) {
      // 只换掉播放器这一层：go 会连带换掉整条栈，看完一集后系统返回
      // 落在栈底直接退出应用；pushReplacement 保住进入播放页之前的来路。
      context.pushReplacement('/video/${episode.id}/play');
    }
  }

  void _onMouseActivity() {
    if (_controlPanelOpen) {
      return;
    }
    _showControlsAndRestartTimer();
  }

  void _startHideTimer() {
    // 面板关闭回调在 pop 之后才触发，此时本页可能已销毁：
    // 再建定时器就落在 _hideTimer 字段上，dispose 已跑过，没人再取消它。
    if (!mounted) {
      return;
    }
    _hideTimer?.cancel();
    _hideTimer = Timer(_MoviePlayerPageState._hideDelay, () {
      if (mounted && _player.state.playing && !_controlPanelOpen) {
        _updateState(() => _showControls = false);
      }
    });
  }

  void _showControlsAndRestartTimer() {
    _hideTimer?.cancel();
    if (!_showControls && mounted) {
      _updateState(() => _showControls = true);
    }
    _startHideTimer();
  }

  /// 触屏手势档：单击画面只负责显隐控制栏，播放/暂停交给控制栏中央按钮，
  /// 双击仍是左右半屏 ±10 秒。桌面/Web 保留"点画面切播放"的既有习惯。
  void _toggleControlsVisibility() {
    if (_showControls) {
      _hideTimer?.cancel();
      _updateState(() => _showControls = false);
      return;
    }
    _showControlsAndRestartTimer();
  }
}

class _PlayerFeedback {
  const _PlayerFeedback({
    required this.icon,
    required this.label,
    required this.placement,
    required this.sequence,
  });

  final IconData icon;
  final String label;
  final MoviePlayerFeedbackPlacement placement;
  final int sequence;
}

/// 中央动作闪现的一次性提示；[sequence] 换 Key 才能重播入场动画。
class _FlashCue {
  const _FlashCue({required this.icon, required this.sequence});

  final IconData icon;
  final int sequence;
}
