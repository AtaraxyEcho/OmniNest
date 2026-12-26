part of 'music_immersive_lyrics.dart';

/// 滚动跟随、自由惯性浏览（居中准星）与回到当前行。
extension _MusicImmersiveLyricFollow on _MusicImmersiveLyricsState {
  /// 滚动通知处理：
  /// - 用户拖拽/滚轮/触控板触发非 idle 的 [UserScrollNotification] 或带 dragDetails 的
  ///   [ScrollStartNotification] 时，立即暂停自动跟随并开启自由浏览模式；
  /// - 拖动与惯性滑行期间仅通过 [_guideLineIndex]（ValueNotifier）更新居中准星时间戳，
  ///   不触发整列歌词 `setState`，且松手惯性停稳后**绝不强制 seek 或倒弹**；
  /// - 停稳后启动 3s 自动回弹倒计时，用户可点任意行、点准星播放钮或点「回到当前播放」。
  bool _handleScrollNotification(
    ScrollNotification notification, {
    required double slotHeight,
    required double leadPadding,
    required double anchor,
  }) {
    if (notification is UserScrollNotification &&
        notification.direction != ScrollDirection.idle) {
      _pauseFollow();
      _syncGuideIndex(
        notification.metrics,
        slotHeight: slotHeight,
        leadPadding: leadPadding,
        anchor: anchor,
      );
    } else if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _pauseFollow();
      _syncGuideIndex(
        notification.metrics,
        slotHeight: slotHeight,
        leadPadding: leadPadding,
        anchor: anchor,
      );
    } else if (notification is ScrollUpdateNotification) {
      if (notification.dragDetails != null) {
        _pauseFollow();
      }
      if (_userScrolling) {
        _followResumeTimer?.cancel();
        _syncGuideIndex(
          notification.metrics,
          slotHeight: slotHeight,
          leadPadding: leadPadding,
          anchor: anchor,
        );
      }
    } else if (notification is ScrollEndNotification) {
      if (_userScrolling) {
        _syncGuideIndex(
          notification.metrics,
          slotHeight: slotHeight,
          leadPadding: leadPadding,
          anchor: anchor,
        );
        _resumeFollowAfterDelay();
      }
    }
    return false;
  }

  void _syncGuideIndex(
    ScrollMetrics metrics, {
    required double slotHeight,
    required double leadPadding,
    required double anchor,
  }) {
    final next = _indexAtAnchor(
      metrics,
      slotHeight: slotHeight,
      leadPadding: leadPadding,
      anchor: anchor,
    );
    if (_guideLineIndex.value != next) {
      _guideLineIndex.value = next;
    }
  }

  /// 焦点位命中的歌词行下标（支持等高与逐行自适应变高两种模式）。
  int _indexAtAnchor(
    ScrollMetrics metrics, {
    required double slotHeight,
    required double leadPadding,
    required double anchor,
  }) {
    if (widget.lyrics.isEmpty) {
      return 0;
    }
    final focusOffset =
        metrics.pixels - leadPadding + metrics.viewportDimension * anchor;
    if (_useVariableHeights) {
      return _layout.indexAtOffset(focusOffset, widget.lyrics.length);
    }
    if (slotHeight <= 0) {
      return _activeIndex;
    }
    final index = (focusOffset / slotHeight).floor();
    return index.clamp(0, widget.lyrics.length - 1);
  }

  /// 焦点行的滚动目标偏移。
  double _followTarget(ScrollPosition position) {
    final anchor = _focusAnchor;
    final double lineCenter;
    if (_useVariableHeights) {
      final lineHeight = _layout.slotHeightAt(_activeIndex, _slotHeight);
      lineCenter =
          _leadPadding + _layout.offsetAt(_activeIndex) + lineHeight / 2;
    } else {
      lineCenter = _leadPadding + _activeIndex * _slotHeight + _slotHeight / 2;
    }
    final target = lineCenter - position.viewportDimension * anchor;
    return target
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
  }

  /// 跟随当前行：把活动行以速度连续的物理弹簧滚到焦点位。
  void _scheduleFollowActive({bool animate = true}) {
    if (_userScrolling) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients || _userScrolling) {
        return;
      }
      _hasCompletedInitialFollow = true;
      _followNow(_followTarget(_scrollController.position), animate: animate);
    });
  }

  /// 执行一次速度连续的弹簧跟随滚动：无需排队等待上一段停止。
  void _followNow(double target, {bool animate = true}) {
    if (!_scrollController.hasClients) {
      return;
    }
    final shouldAnimate = animate && !MotionToken.prefersReduced(context);
    _scrollController.scrollToTarget(target, animate: shouldAnimate);
  }

  /// 生效的文本排列：块锚点非居中时由锚点决定（居左→左对齐、居右→右对齐）。
  TextAlign get _effectiveTextAlign {
    if (widget.blockAnchor == Alignment.centerLeft) {
      return TextAlign.left;
    }
    if (widget.blockAnchor == Alignment.centerRight) {
      return TextAlign.right;
    }
    return widget.textAlign;
  }

  void _pauseFollow() {
    _followResumeTimer?.cancel();
    if (_scrollController.hasClients) {
      _syncGuideIndex(
        _scrollController.position,
        slotHeight: _slotHeight,
        leadPadding: _leadPadding,
        anchor: _focusAnchor,
      );
    }
    if (!_userScrolling) {
      _updateState(() => _userScrolling = true);
    }
    // 边界零位移滚轮不会派发 ScrollEndNotification，预挂 3s 自动恢复定时兜底；
    // 若后续产生滚动更新或拖拽，ScrollUpdateNotification 会取消并在 ScrollEnd 重置。
    _resumeFollowAfterDelay();
  }

  void _resumeFollowAfterDelay() {
    _followResumeTimer?.cancel();
    _followResumeTimer = Timer(
      _MusicImmersiveLyricsState._followResumeDelay,
      () {
        if (!mounted) {
          return;
        }
        _guideLineIndex.value = null;
        _updateState(() => _userScrolling = false);
        _lastFollowedIndex = _activeIndex;
        if (_scrollController.hasClients) {
          _followNow(_followTarget(_scrollController.position));
        }
      },
    );
  }

  /// 点击准星播放按钮跳转到准星所指行并恢复平滑跟随。
  void _seekFromGuide(int index) {
    _followResumeTimer?.cancel();
    _guideLineIndex.value = null;
    if (_userScrolling) {
      _updateState(() => _userScrolling = false);
    }
    _seekTo(index);
  }

  /// 回到当前播放：恢复跟随并把当前行以弹簧平滑滚回焦点位。
  void _backToCurrent() {
    _followResumeTimer?.cancel();
    _guideLineIndex.value = null;
    _updateState(() => _userScrolling = false);
    _lastFollowedIndex = _activeIndex;
    if (_scrollController.hasClients) {
      _followNow(_followTarget(_scrollController.position));
    }
  }
}
