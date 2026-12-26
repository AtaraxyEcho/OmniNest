part of 'movie_player_page.dart';

/// 播放器音轨与字幕轨道选择逻辑，自 _MoviePlayerPageState 拆分。
extension _MoviePlayerPageTracks on _MoviePlayerPageState {
  void _switchAudioMode(String mode) {
    if (_audioMode == mode) return;
    // 切换音轨前记录当前播放秒数，重开流后原地续播不跳回片头或旧断点。
    final currentSeconds = _player.state.position.inSeconds;
    _updateState(() => _audioMode = mode);
    _loadedUrl = null;
    final plan = _readPlaybackPlan();
    if (plan is AsyncData<PlaybackPlan>) {
      _openIfNeeded(
        plan.value,
        overrideResumeSeconds: currentSeconds > 0 ? currentSeconds : null,
      );
    }
  }

  bool _hasAudioControls(PlaybackPlan plan) {
    return plan.hasAudioCache || _availableAudioTracks.isNotEmpty;
  }

  void _pauseBackgroundMusic() {
    final musicState = ref.read(musicCenterControllerProvider).asData?.value;
    if (musicState?.isPlaying == true) {
      ref.read(musicCenterControllerProvider.notifier).setPlaying(false);
    }
  }

  /// 将后端内嵌字幕映射到 libmpv 实际枚举出的字幕轨道。
  ///
  /// 后端 `streamIndex` 是容器全局 0-based 流号，而 libmpv 字幕 ID 为字幕内
  /// 1-based 序号；先按排序后的字幕序号对齐，再辅以语言/标题校验避免错轨。
  SubtitleTrack _resolveEmbeddedSubtitleTrack(
    PlaybackSubtitle sub,
    PlaybackPlan? plan,
  ) {
    final embedded =
        (plan?.subtitles.where((item) => item.isEmbedded).toList() ??
              <PlaybackSubtitle>[])
          ..sort((a, b) => (a.streamIndex ?? 0).compareTo(b.streamIndex ?? 0));
    final ordinal = embedded.indexWhere((item) => item.id == sub.id);
    final ordinalId =
        ordinal >= 0 ? '${ordinal + 1}' : '${sub.streamIndex ?? 1}';
    final subLang = sub.language.trim().toLowerCase();
    final subTitle = sub.label.trim().toLowerCase();

    if (_availableEmbeddedSubtitles.isNotEmpty) {
      final byId =
          _availableEmbeddedSubtitles
              .where((track) => track.id == ordinalId)
              .firstOrNull;
      if (byId != null &&
          (subLang.isEmpty ||
              byId.language == null ||
              byId.language!.trim().toLowerCase() == subLang)) {
        return byId;
      }
      final byMeta =
          _availableEmbeddedSubtitles.where((track) {
            final langMatch =
                subLang.isNotEmpty &&
                track.language?.trim().toLowerCase() == subLang;
            final titleMatch =
                subTitle.isNotEmpty &&
                track.title?.trim().toLowerCase() == subTitle;
            return (langMatch && titleMatch) || titleMatch || langMatch;
          }).firstOrNull;
      if (byMeta != null) {
        return byMeta;
      }
      if (ordinal >= 0 && ordinal < _availableEmbeddedSubtitles.length) {
        return _availableEmbeddedSubtitles[ordinal];
      }
    }
    return SubtitleTrack(ordinalId, sub.label, sub.language);
  }

  List<SubtitleTrack> _embeddedSubtitlesFor(PlaybackPlan plan) {
    final persistedIds =
        plan.subtitles
            .where((subtitle) => subtitle.isEmbedded)
            .map((subtitle) => _resolveEmbeddedSubtitleTrack(subtitle, plan).id)
            .toSet();
    return _availableEmbeddedSubtitles
        .where((track) => !persistedIds.contains(track.id))
        .toList(growable: false);
  }

  void _selectAudioTrack(AudioTrack track) {
    _updateState(() => _activeAudioTrackId = track.id);
    _player.setAudioTrack(track);
    _showTopOsd(
      icon: Icons.audiotrack_rounded,
      label: track.title ?? track.language ?? track.id,
    );
  }

  // ── 画面比例 ──

  String get _currentRatioLabel {
    if (_isFill) return AppLocalizations.of(context).videoFillScreen;
    if (_aspectRatio == null) {
      return AppLocalizations.of(context).videoOriginalAspectRatio;
    }
    if ((_aspectRatio! - 16 / 9).abs() < 0.01) return '16:9';
    if ((_aspectRatio! - 21 / 9).abs() < 0.01) return '21:9';
    if ((_aspectRatio! - 4 / 3).abs() < 0.01) return '4:3';
    return AppLocalizations.of(context).videoOriginalAspectRatio;
  }

  /// 剥离播放器底层错误中的 URL 查询串，防止播放令牌泄露至日志或界面。
  static String _redactSignedUrls(String raw) {
    return raw.replaceAllMapped(
      RegExp(r'(https?://[^\s?]+)\?[^\s"\x27)]+'),
      (match) => '${match.group(1)}?<redacted>',
    );
  }

  void _openIfNeeded(PlaybackPlan plan, {int? overrideResumeSeconds}) {
    _currentDurationSeconds = plan.durationSeconds;
    // 只在首次打开流时应用默认音频模式。切换音轨会把 _loadedUrl 置空，
    // 不能再用它判断“首次加载”，否则用户选择会被立即覆盖回 cached。
    if (!_initialAudioModeResolved) {
      _initialAudioModeResolved = true;
      _audioMode = plan.hasAudioCache ? 'cached' : 'original';
    }
    // Web 端有 streamUrl 时使用转码流，否则使用原始 URL
    final playbackUrl = _resolvePlaybackUrl(plan);
    devLog(
      '[_openIfNeeded] mode=${plan.mode}, '
      'hasStreamUrl=${plan.streamUrl?.isNotEmpty == true}, '
      'audioMode=$_audioMode, '
      'isWeb=$isWebPlatform',
    );
    if (_loadedUrl == playbackUrl || playbackUrl.isEmpty) return;
    _loadedUrl = playbackUrl;
    final generation = ++_openGeneration;

    // 续播：优先使用重试保留的当前位置，其次使用播放计划自带的已存进度；
    // 仅主条目套用进度，播放器内切集不携带主条目位置；
    // 进度接近片尾（≥95%）视为已看完，从头播放。
    final retryResume = _pendingRetryResumeSeconds;
    _pendingRetryResumeSeconds = null;
    final isMainItem = plan.videoItemId == widget.videoItemId;
    final resumeSeconds =
        overrideResumeSeconds ??
        retryResume ??
        (widget.fromStart && isMainItem
            ? 0
            : resolveMovieResumeSeconds(
              isMainItem: isMainItem,
              positionSeconds: plan.positionSeconds,
              durationSeconds: plan.durationSeconds,
            ));

    // Web 端遇到远程外部视频且浏览器无法硬解时（后端返回 webFallbackReason），
    // 直接释放既有租约并给出清晰指引，不再挂起无用的 Redis 播放会话。
    if (isWebPlatform &&
        plan.webFallbackReason == 'EXTERNAL_TRANSCODE_UNSUPPORTED') {
      _playbackSessionLease?.dispose();
      _playbackSessionLease = null;
      _updateState(() {
        _isBuffering = false;
        _playbackError = AppLocalizations.of(context).videoExternalWebFallback;
        _showControls = true;
      });
      return;
    }

    // 挂载滑动播放会话心跳租约（每 10 分钟续约，URL 全程不变；退出或切集时自动销毁）。
    // 复用同一播放计划重开流（切音轨/Seek 回退）时保留既有租约，避免提前 DELETE 吊销当前活跃会话。
    final sessionId = plan.playbackSessionId;
    if (sessionId != null && sessionId.isNotEmpty) {
      if (_playbackSessionLease?.sessionId != sessionId) {
        _playbackSessionLease?.dispose();
        _playbackSessionLease = ref
            .read(playbackSessionHeartbeatServiceProvider)
            .attach(
              sessionId,
              isActivelyPlaying: () => mounted && _player.state.playing,
            );
      }
    } else {
      _playbackSessionLease?.dispose();
      _playbackSessionLease = null;
    }

    // 取消上一次的 tracks / playing / error 监听
    _tracksSub?.cancel();
    _playingSub?.cancel();
    _errorSub?.cancel();
    if (_playbackError != null) {
      _updateState(() => _playbackError = null);
    }

    _errorSub = _player.stream.error.listen((message) {
      if (!mounted || generation != _openGeneration) return;
      final trimmed = message.trim();
      if (trimmed.isEmpty) return;
      // 脱敏签名查询参数，严禁将带 token/signature 的完整访问 URL 写入日志或暴露到界面。
      final redacted = _redactSignedUrls(trimmed);
      devLog('[_openIfNeeded] 播放器流错误: $redacted');
      // 令牌/预签名地址过期（401/403）或 libmpv 仅上报 Failed to open 时，
      // 自动刷新一次播放计划原地续播。
      final lower = trimmed.toLowerCase();
      final shouldAutoRefresh =
          lower.contains('403') ||
          lower.contains('401') ||
          lower.contains('forbidden') ||
          lower.contains('unauthorized') ||
          lower.contains('failed to open');
      if (shouldAutoRefresh && !_autoRefreshTriedForCurrentUrl) {
        _autoRefreshTriedForCurrentUrl = true;
        final currentSec = _player.state.position.inSeconds;
        _pendingRetryResumeSeconds = currentSec > 0 ? currentSec : null;
        _loadedUrl = null;
        _invalidatePlaybackPlan();
        return;
      }
      final l10n = AppLocalizations.of(context);
      final userMessage =
          (lower.contains('failed to open') ||
                  lower.contains('http://') ||
                  lower.contains('https://'))
              ? l10n.videoRequestFailed
              : redacted;
      _updateState(() {
        _isBuffering = false;
        _playbackError = userMessage;
        _showControls = true;
      });
    });

    _playingSub = _player.stream.playing.listen((playing) {
      if (!mounted || generation != _openGeneration) return;
      _playbackSessionLease?.notifyPlayingChanged(playing);
      if (playing) {
        _pauseBackgroundMusic();
      }
      if (_isPlaying != playing) {
        _updateState(() => _isPlaying = playing);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || generation != _openGeneration) {
        return;
      }
      _pauseBackgroundMusic();
      try {
        devLog('[_openIfNeeded] 正在打开播放器... resumeSeconds=$resumeSeconds');
        // Web 端不向 Media(start:) 传值：media_kit WebPlayer 会拼接 #t= 并把 position 钳位在 >= start，
        // 既破坏转码 fMP4 时间轴，也会让直连流无法回拖到续播点之前。
        await _player.open(
          Media(
            playbackUrl,
            start:
                !isWebPlatform && resumeSeconds > 0
                    ? Duration(seconds: resumeSeconds)
                    : null,
          ),
          play: true,
        );
        if (!mounted || generation != _openGeneration) {
          return;
        }
        devLog('[_openIfNeeded] 播放器已打开');
        if (mounted && plan.hasAudioCache && isWebPlatform) {
          await _showAudioCacheNotice();
        }
      } catch (e) {
        devLog('[_openIfNeeded] 播放器打开失败: $e');
        if (mounted && generation == _openGeneration) {
          _updateState(() {
            _isBuffering = false;
            _playbackError = userFacingErrorText(e);
            _showControls = true;
          });
        }
        return;
      }
      if (!mounted || generation != _openGeneration) {
        return;
      }
      await _player.setVolume(_volume);
      if (!mounted || generation != _openGeneration) {
        return;
      }

      // 监听缓冲状态
      _bufferingSub?.cancel();
      _bufferingSub = _player.stream.buffering.listen((buffering) {
        if (!mounted) return;
        if (buffering) {
          // 缓冲开始：记录当前播放状态
          _wasPlayingBeforeBuffering = _player.state.playing;
        } else if (_wasPlayingBeforeBuffering) {
          // 缓冲结束且之前正在播放：自动恢复播放
          _wasPlayingBeforeBuffering = false;
          _player.play();
        }
        _updateState(() => _isBuffering = buffering);
      });
      // 轮询缓冲进度 — 暂停时浏览器仍从 ffmpeg HTTP 流接收数据，
      // 但 _player.stream.buffer 不会触发事件，改用定时器轮询 _player.state.buffer
      _bufferPollTimer?.cancel();
      _bufferPollTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (!mounted) return;
        // 暂停且不在缓冲时浏览器不会继续消费流，轮询只会制造无意义的重建。
        if (!_player.state.playing && !_isBuffering) return;
        final buffer = _player.state.buffer;
        // fMP4 流的 duration 不可靠，优先使用播放计划的时长
        final durationMs =
            plan.durationSeconds > 0
                ? plan.durationSeconds * 1000
                : _player.state.duration.inMilliseconds;
        if (durationMs > 0) {
          final progress = (buffer.inMilliseconds / durationMs).clamp(0.0, 1.0);
          if ((progress - _bufferProgress.value).abs() > 0.001) {
            _bufferProgress.value = progress;
          }
        }
      });
      // 轮询播放位置 — fMP4 流的 timeupdate 事件频率不足（仅在 fragment 边界触发），
      // 定时器保证进度条平滑更新
      _positionPollTimer?.cancel();
      _positionPollTimer = Timer.periodic(const Duration(milliseconds: 250), (
        _,
      ) {
        if (!mounted || _isSeeking || !_player.state.playing) return;
        final pos = _player.state.position;
        if (pos > Duration.zero && _autoRefreshTriedForCurrentUrl) {
          // 播放已实际推进，说明新一轮计划有效，恢复后续过期自动续刷额度。
          _autoRefreshTriedForCurrentUrl = false;
        }
        if ((pos - _polledPosition.value).inMilliseconds.abs() > 200) {
          _polledPosition.value = pos;
        }
      });

      // 片尾自动连播：每次开流重挂完成事件监听，旧的随本次开流一起作废。
      _attachEpisodeAutoplay();

      // 显式激活音频和字幕轨道
      _activateTracks();

      // 优先 seek 到用户拖拽目标（_seekStart），其次恢复上次播放进度。
      // Web 转码流已在 URL 的 start 参数上完成定位，不能再对 MSE 时间轴 seek。
      final streamStartApplied =
          isWebPlatform && plan.streamUrl?.isNotEmpty == true;
      if (_seekStart > 0) {
        if (!streamStartApplied) {
          await _player.seek(Duration(seconds: _seekStart));
          if (!mounted || generation != _openGeneration) {
            return;
          }
        }
        _polledPosition.value = Duration(seconds: _seekStart);
        _updateState(() {
          _isSeeking = false;
        });
        _seekStart = 0;
      } else if (isWebPlatform && !streamStartApplied && resumeSeconds > 0) {
        // 原生端 Media(start:) 已交由 libmpv 一步定位，无需二次 seek 触发多余远程 Range 丢弃；
        // Web 非转码直连流不识别 Media(start:)，仍需显式 seek 一次。
        await _player.seek(Duration(seconds: resumeSeconds));
        if (!mounted || generation != _openGeneration) {
          return;
        }
      }
      await _syncCurrentProgress();
      if (!mounted || generation != _openGeneration) {
        return;
      }
      _startProgressSync(plan);
    });
  }

  /// 解析实际播放 URL：Web 端有 streamUrl 时优先使用服务端转码流
  String _resolvePlaybackUrl(PlaybackPlan plan) {
    return _playbackService.resolvePlaybackUrl(
      plan,
      useWebStream: isWebPlatform,
      audioMode: _audioMode,
      startSeconds: _seekStart,
    );
  }

  Future<void> _showAudioCacheNotice() async {
    if (!mounted || _audioNoticeChecked) return;
    _audioNoticeChecked = true;
    final noticeShown = await ref.read(
      videoLocalPreferencesControllerProvider.future,
    );
    if (!mounted) return;
    if (noticeShown) return;
    await ref
        .read(videoLocalPreferencesControllerProvider.notifier)
        .markAudioCacheNoticeShown();
    if (!mounted) return;
    showOmniFeedback(
      context,
      AppLocalizations.of(context).videoCompatibleAudioNotice,
      actionLabel: AppLocalizations.of(context).videoGotIt,
      duration: const Duration(seconds: 3),
    );
  }

  /// 显式选择音频和字幕轨道，确保解码器被激活。
  /// 先读取当前状态，再持续监听后续轨道变化。
  void _activateTracks() {
    _tracksSub?.cancel();
    final current = _player.state.tracks;
    _applyTracks(current);
    _tracksSub = _player.stream.tracks.listen(_applyTracks);
  }

  void _applyTracks(Tracks tracks) {
    if (isWebPlatform || !mounted) {
      return;
    }
    final audioTracks = tracks.audio
        .where((track) => track.id != 'auto' && track.id != 'no')
        .toList(growable: false);
    final subtitleTracks = tracks.subtitle
        .where(
          (track) =>
              track.id != 'auto' &&
              track.id != 'no' &&
              !track.uri &&
              !track.data,
        )
        .toList(growable: false);
    final changed =
        !_sameTrackIds(_availableAudioTracks, audioTracks) ||
        !_sameTrackIds(_availableEmbeddedSubtitles, subtitleTracks);
    if (changed) {
      _updateState(() {
        _availableAudioTracks = audioTracks;
        _availableEmbeddedSubtitles = subtitleTracks;
      });
    }
    if (_activeAudioTrackId == null && audioTracks.isNotEmpty) {
      final initialTrack = audioTracks.firstWhere(
        (track) => track.isDefault == true,
        orElse: () => audioTracks.first,
      );
      _activeAudioTrackId = initialTrack.id;
      _player.setAudioTrack(initialTrack);
    }
  }

  bool _sameTrackIds<T>(List<T> current, List<T> next) {
    if (current.length != next.length) {
      return false;
    }
    for (var index = 0; index < current.length; index++) {
      final currentId = switch (current[index]) {
        AudioTrack track => track.id,
        SubtitleTrack track => track.id,
        _ => '',
      };
      final nextId = switch (next[index]) {
        AudioTrack track => track.id,
        SubtitleTrack track => track.id,
        _ => '',
      };
      if (currentId != nextId) {
        return false;
      }
    }
    return true;
  }
}
