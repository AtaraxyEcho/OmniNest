part of 'photo_slideshow_page.dart';

/// 幻灯片画面层：照片舞台与右侧信息面板。

/// 扩展成员不算 State 实例成员，改状态必须走 _updateState，不能直接调 setState。
extension _PhotoSlideshowPageChrome on _PhotoSlideshowPageState {
  /// 舞台内容（照片层、控件与面板）：由 build 挂入场扩缩之下。
  Widget _buildStage(BuildContext context, PhotoItem photo, bool showControls) {
    if (MobileShellScope.isHosted(context)) {
      return _buildHostedSlideshowStage(context, photo);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        switch (_phase) {
          SlideshowPhase.loading => SlideshowLoadingStage(photo: photo),
          SlideshowPhase.failed => SlideshowErrorRetry(
            onRetry: () => unawaited(_retryInitialLoad()),
          ),
          SlideshowPhase.ready => Stack(
            fit: StackFit.expand,
            children: [
              SlideshowBackdropLayers(
                transition: _transitionFade,
                transitioning: _transitioning,
                leavingFrame: _leavingFrame,
                enteringFrame: _currentFrame,
              ),
              SlideshowSlideLayers(
                transition: _transitionFade,
                transitioning: _transitioning,
                leavingFrame: _leavingFrame,
                enteringFrame: _currentFrame,
                intervalSeconds: _intervalSeconds,
                isPlaying: _isPlaying,
              ),
            ],
          ),
        },
        SlideshowGradients(visible: showControls),
        PhotoSlideshowTopBar(
          photo: photo,
          current: _current,
          total: _photos.length,
          visible: showControls,
          showInfo: _showInfo,
          showShare: _showShare,
          onClose:
              () => Navigator.of(
                context,
              ).maybePop(<String, String>{'photoId': photo.id}),
          onToggleFavorite: () => _toggleFavorite(photo),
          onToggleShare:
              () => _updateState(() {
                _showShare = !_showShare;
                if (_showShare) _showInfo = false;
              }),
          onDownload: () => unawaited(_downloadPhoto(photo)),
          onToggleInfo: () => _updateState(() => _showInfo = !_showInfo),
          onFullscreen: _toggleFullscreen,
        ),
        if (_photos.length > 1) ...[
          SlideshowArrow(right: false, visible: showControls, onTap: _goPrev),
          SlideshowArrow(right: true, visible: showControls, onTap: _goNext),
        ],
        SlideshowBottomArea(
          photo: photo,
          visible: showControls,
          isPlaying: _isPlaying,
          intervalSeconds: _intervalSeconds,
          onIntervalSelected: _selectInterval,
          thumbnailsVisible: _thumbnailsVisible,
          onTogglePlay: _togglePlay,
          onToggleThumbnails:
              () =>
                  _updateState(() => _thumbnailsVisible = !_thumbnailsVisible),
          segments: SlideshowSegments(
            count: _photos.length,
            current: _current,
            isPlaying: _isPlaying,
            progress: _progressController,
            onTap: (index) => unawaited(_goTo(index)),
          ),
          thumbnailStrip: SlideshowThumbnailStrip(
            photos: _photos,
            current: _current,
            onTap: (index) => unawaited(_goTo(index)),
          ),
        ),
        // 面板 scrim 在侧栏之下（zIndex 语义），点击空白处同时收起。
        if (_showInfo || _showShare)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap:
                  () => _updateState(() {
                    _showInfo = false;
                    _showShare = false;
                  }),
            ),
          ),
        _buildInfoPanel(context, photo),
        PhotoSharePanel(
          visible: _showShare,
          photo: photo,
          onDone:
              () => _updateState(() {
                _showShare = false;
              }),
        ),
      ],
    );
  }

  // ─── Info 面板 ───

  Widget _buildInfoPanel(BuildContext context, PhotoItem photo) {
    return PhotoPanelHost(
      visible: _showInfo,
      onClose: () => _updateState(() => _showInfo = false),
      child: PhotoInfoPanel(
        photo: photo,
        onShare:
            () => _updateState(() {
              _showInfo = false;
              _showShare = true;
            }),
      ),
    );
  }

  /// 移动端 Living-Glass 幻灯片舞台（`.mph-ss`）：居中输入字幕 + 顶部 2.6s 提示 +
  /// 底部 3 列控制坞（间隔 / 播放暂停 / 退出）与 `env.accent` 线性进度条。
  Widget _buildHostedSlideshowStage(BuildContext context, PhotoItem photo) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final size = MediaQuery.sizeOf(context);
    final width = size.width;
    final isTablet = size.shortestSide >= 700;
    final baseIndexText =
        '${(_current + 1).toString().padLeft(2, '0')} — '
        '${_photos.length.toString().padLeft(2, '0')}';
    final indexText =
        _isPlaying
            ? baseIndexText
            : '$baseIndexText · ${preferZh ? '已暂停' : 'Paused'}';
    final location = photo.locationDisplay(preferZh: preferZh);
    final captionTitle =
        (location != null && location.isNotEmpty) ? location : photo.title;
    final date = photo.dateTaken ?? photo.createdAt;
    final dateText =
        date == null
            ? null
            : '${date.year}-${date.month.toString().padLeft(2, '0')}-'
                '${date.day.toString().padLeft(2, '0')}';

    return Stack(
      fit: StackFit.expand,
      children: [
        switch (_phase) {
          SlideshowPhase.loading => SlideshowLoadingStage(photo: photo),
          SlideshowPhase.failed => SlideshowErrorRetry(
            onRetry: () => unawaited(_retryInitialLoad()),
          ),
          SlideshowPhase.ready => Stack(
            fit: StackFit.expand,
            children: [
              SlideshowBackdropLayers(
                transition: _transitionFade,
                transitioning: _transitioning,
                leavingFrame: _leavingFrame,
                enteringFrame: _currentFrame,
              ),
              SlideshowSlideLayers(
                transition: _transitionFade,
                transitioning: _transitioning,
                leavingFrame: _leavingFrame,
                enteringFrame: _currentFrame,
                intervalSeconds: _intervalSeconds,
                isPlaying: _isPlaying,
              ),
            ],
          ),
        },
        Positioned(
          left: 24,
          right: 24,
          bottom:
              (MediaQuery.sizeOf(context).height <= 480 ? 56 : 84) + safeBottom,
          child: IgnorePointer(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  indexText,
                  style: const TextStyle(
                    fontSize: AppTypography.labelMicro,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w700,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  captionTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    // ignore: font_size_whitelist
                    fontSize:
                        MediaQuery.sizeOf(context).height <= 480 ? 26 : 34,
                    height: 1.0,
                    // polarity-stable
                    color: Colors.white,
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.8),
                        blurRadius: 16,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
                if (dateText != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    dateText,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      color: Colors.white.withValues(alpha: 0.74),
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.8),
                          blurRadius: 8,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Positioned(
          top: safeTop + 20,
          left: 0,
          right: 0,
          child: Center(
            child: IgnorePointer(
              child: _HostedSlideshowHintPill(
                label:
                    Localizations.localeOf(context).languageCode == 'zh'
                        ? '幻灯片已开始 · 点按暂停'
                        : 'Slideshow started · tap to pause',
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.only(bottom: safeBottom),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, env.stage.withValues(alpha: 0.92)],
                stops: const [0.0, 0.4],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width:
                        isTablet
                            ? 520.0.clamp(0.0, width - 48)
                            : double.infinity,
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      color: env.line25,
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: AnimatedBuilder(
                      animation: _progressController,
                      builder:
                          (context, _) => Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: _progressController.value.clamp(
                                0.0,
                                1.0,
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: env.accent,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Row(
                      children: [
                        Expanded(
                          child: _HostedDockBtn(
                            icon: OmniIcons.clock,
                            label: '${_intervalSeconds}s',
                            onTap: () {
                              const intervals = SlideshowBottomArea.intervals;
                              final nextIndex =
                                  (intervals.indexOf(_intervalSeconds) + 1) %
                                  intervals.length;
                              final nextSeconds = intervals[nextIndex];
                              _selectInterval(nextSeconds);
                              final isZh =
                                  Localizations.localeOf(
                                    context,
                                  ).languageCode ==
                                  'zh';
                              showOmniFeedback(
                                context,
                                isZh
                                    ? '切换间隔：$nextSeconds 秒'
                                    : 'Slide interval: ${nextSeconds}s',
                              );
                            },
                          ),
                        ),
                        Expanded(
                          child: _HostedDockBtn(
                            icon: _isPlaying ? OmniIcons.pause : OmniIcons.play,
                            label:
                                _isPlaying ? l10n.photosPause : l10n.photosPlay,
                            onTap: _togglePlay,
                          ),
                        ),
                        Expanded(
                          child: _HostedDockBtn(
                            icon: OmniIcons.close,
                            label: l10n.photosDone,
                            onTap:
                                () => Navigator.of(context).maybePop(
                                  <String, String>{'photoId': photo.id},
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HostedDockBtn extends StatelessWidget {
  const _HostedDockBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final OmniIconsData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 46,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OmniIcon(
                icon: icon,
                size: 16,
                color: env.ink,
                filled: icon == OmniIcons.play,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodySmall,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 幻灯片启动提示胶囊：展示约 2.3 秒后按 `MotionToken.normal` 淡出。
class _HostedSlideshowHintPill extends StatefulWidget {
  const _HostedSlideshowHintPill({required this.label});

  final String label;

  @override
  State<_HostedSlideshowHintPill> createState() =>
      _HostedSlideshowHintPillState();
}

class _HostedSlideshowHintPillState extends State<_HostedSlideshowHintPill> {
  bool _visible = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _hideTimer = Timer(const Duration(milliseconds: 2300), () {
      if (mounted) {
        setState(() => _visible = false);
      }
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return AnimatedOpacity(
      opacity: _visible ? 1.0 : 0.0,
      duration: MotionToken.resolve(context, MotionToken.normal),
      alwaysIncludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: env.stage.withValues(alpha: 0.70),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: env.line15),
        ),
        child: Text(
          widget.label,
          style: TextStyle(
            fontSize: AppTypography.bodySmall,
            fontWeight: FontWeight.w600,
            color: env.ink,
          ),
        ),
      ),
    );
  }
}
