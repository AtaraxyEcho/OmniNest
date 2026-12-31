import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/features/reader/application/reader_tts_media_session.dart';
import 'package:omninest/features/reader/application/reader_tts_playback_controller.dart';
import 'package:omninest/features/reader/application/reader_tts_speed_controller.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_tts_voice_sheet.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

export 'package:omninest/features/reader/application/reader_tts_playback_controller.dart'
    show
        FlutterTtsEngine,
        ReaderTtsEngine,
        ReaderTtsHighlightState,
        ReaderTtsPlaybackController,
        TtsSentenceChunk,
        TtsSleepTimerMode,
        TtsState,
        findSentenceIndexForCharOffset,
        normalizeTtsSpeechRate,
        splitTtsSentences;

/// 阅读器模式 A（阅读内跟随）底部分句式 TTS 语音朗读控制条。
///
/// 优先复用外层共享的 [controller]，保证与模式 B（歌词式沉浸听书）无缝切换零中断；
/// 未传 [controller] 时退回组件自持控制器以兼容独立挂件测试。
class ReaderTtsControls extends ConsumerStatefulWidget {
  const ReaderTtsControls({
    this.controller,
    this.text = '',
    this.chapterId = '',
    this.sourceCharOffsets,
    this.itemId,
    this.bookTitle,
    this.chapterTitle,
    this.authorName,
    this.chapterLoading = false,
    this.settings,
    this.onChapterComplete,
    this.onPlaybackActiveChanged,
    this.onRequestStartCharOffset,
    this.onOpenImmersive,
    this.onClose,
    this.mediaSessionClient,
    super.key,
  });

  /// 外层共享播控器；为 null 时由本组件按传入的 [text] 自行创建并管理生命周期。
  final ReaderTtsPlaybackController? controller;
  final String text;
  final String chapterId;
  final List<int>? sourceCharOffsets;
  final String? itemId;
  final String? bookTitle;
  final String? chapterTitle;
  final String? authorName;

  /// 章节正文正在异步加载时为 true：保持朗读组件与系统前台服务存活，等待新章正文就绪后无缝续读。
  final bool chapterLoading;
  final ReaderViewSettings? settings;

  /// 当前章全部语句朗读完成且未设置「本章末停止」时触发；返回 true 表示已发起下一章切换，false 表示已到末章。
  final bool Function()? onChapterComplete;

  /// 播放状态变化回调（true = 正在发声）：Android 据此释放音量键翻页拦截以调节朗读音量。
  final ValueChanged<bool>? onPlaybackActiveChanged;

  /// 停止态首次点按播放时向阅读器查询当前可见视口首句的字符偏移。
  final int? Function()? onRequestStartCharOffset;

  /// 进入模式 B（歌词式沉浸听书视图）回调。
  final VoidCallback? onOpenImmersive;

  /// 收起并停止朗读条回调。
  final VoidCallback? onClose;

  /// 可选外部注入的系统媒体会话客户端（用于测试隔离）。
  final ReaderTtsMediaSessionClient? mediaSessionClient;

  @override
  ConsumerState<ReaderTtsControls> createState() => _ReaderTtsControlsState();
}

class _ReaderTtsControlsState extends ConsumerState<ReaderTtsControls> {
  ReaderTtsPlaybackController? _ownedController;

  ReaderTtsPlaybackController get _controller =>
      widget.controller ?? _ownedController!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      final ownsMedia = widget.mediaSessionClient == null;
      final mediaClient =
          widget.mediaSessionClient ??
          ReaderTtsMediaSessionClient(
            artResolver: ref.read(readerTtsCoverArtResolverProvider),
          );
      final initialSpeed =
          ref.read(readerTtsSpeedControllerProvider).value ??
          ReaderTtsSpeedController.defaultSpeed;
      _ownedController = ReaderTtsPlaybackController(
        mediaSessionClient: mediaClient,
        ownsMediaSessionClient: ownsMedia,
        initialSpeed: initialSpeed,
        onChapterComplete: widget.onChapterComplete,
        onPlaybackActiveChanged: widget.onPlaybackActiveChanged,
        onSpeedPersist:
            (v) =>
                ref.read(readerTtsSpeedControllerProvider.notifier).setSpeed(v),
        onUnavailable: _showUnavailableSnackBar,
      );
      _syncOwnedControllerChapter();
    }
  }

  void _syncOwnedControllerChapter() {
    final owned = _ownedController;
    if (owned == null) return;
    owned.updateChapter(
      chapterId: widget.chapterId,
      rawText: widget.text,
      sourceCharOffsets: widget.sourceCharOffsets,
      metadata: ReaderTtsMediaMetadata(
        itemId: widget.itemId ?? '',
        bookTitle: widget.bookTitle ?? '',
        chapterTitle: widget.chapterTitle,
        authorName: widget.authorName,
      ),
      chapterLoading: widget.chapterLoading,
    );
  }

  void _showUnavailableSnackBar() {
    if (!mounted) return;
    showReaderSnackBar(
      context,
      AppLocalizations.of(context).readerTtsUnavailable,
    );
  }

  @override
  void didUpdateWidget(covariant ReaderTtsControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ownedController != null) {
      _ownedController!
        ..onChapterComplete = widget.onChapterComplete
        ..onPlaybackActiveChanged = widget.onPlaybackActiveChanged;
      _syncOwnedControllerChapter();
    }
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    _ownedController = null;
    super.dispose();
  }

  static const List<double> _speedPresets = <double>[
    0.5,
    0.75,
    1.0,
    1.25,
    1.5,
    1.75,
    2.0,
  ];

  void _cycleSpeed(double current) {
    var next = _speedPresets.first;
    for (final preset in _speedPresets) {
      if (preset > current + 0.05) {
        next = preset;
        break;
      }
    }
    unawaited(_controller.setSpeed(next));
  }

  Future<void> _handleTogglePlay() async {
    final ctrl = _controller;
    if (ctrl.isStopped) {
      final anchor = widget.onRequestStartCharOffset?.call();
      await ctrl.play(startCharOffset: anchor);
      return;
    }
    await ctrl.toggle();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final settings = widget.settings;
    final scheme = Theme.of(context).colorScheme;
    final surface =
        settings?.controlSurfaceColor ??
        scheme.surfaceContainerHighest.withValues(alpha: 0.96);
    final fg = settings?.onSurfaceColor ?? scheme.onSurface;
    final muted = settings?.onSurfaceVariantColor ?? scheme.onSurfaceVariant;
    final accent = settings?.accentColor ?? scheme.primary;
    final line =
        settings?.lineColor ?? scheme.outlineVariant.withValues(alpha: 0.28);
    final shadow = settings?.shadowColor ?? scheme.shadow;
    final onAccent =
        accent.computeLuminance() > 0.55 ? scheme.onPrimary : Colors.white;

    final providerSpeed = ref.watch(readerTtsSpeedControllerProvider).value;
    if (providerSpeed != null && _ownedController != null) {
      _ownedController!.syncExternalSpeed(providerSpeed);
    }

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final ctrl = _controller;
        final speed = ctrl.displaySpeed;
        final hasChunks = ctrl.hasChunks;
        final total = ctrl.chunks.length;
        final displayIndex = hasChunks ? (ctrl.chunkIndex + 1) : 0;
        final isPlaying = ctrl.isPlaying;
        final sleepActive = ctrl.sleepMode != TtsSleepTimerMode.off;
        final sleepText = ctrl.sleepLabel(isZh: isZh);
        final immersiveLabel = isZh ? '沉浸听书' : 'Listen';

        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 640;

            final playButton = Tooltip(
              message: isPlaying ? l10n.readerTtsPause : l10n.readerTtsPlay,
              child: InkWell(
                key: const ValueKey('readerTtsPlayToggle'),
                customBorder: const CircleBorder(),
                onTap: hasChunks ? () => unawaited(_handleTogglePlay()) : null,
                child: AnimatedContainer(
                  duration: MotionToken.reduced(context, MotionToken.fast),
                  width: wide ? 36 : 34,
                  height: wide ? 36 : 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: hasChunks ? accent : muted.withValues(alpha: 0.22),
                  ),
                  child: Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 21,
                    color: hasChunks ? onAccent : muted,
                  ),
                ),
              ),
            );

            final sleepPill = InkWell(
              key: const ValueKey('readerTtsSleepButton'),
              borderRadius: BorderRadius.circular(999),
              onTap: ctrl.cycleSleepTimer,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color:
                      sleepActive
                          ? accent.withValues(alpha: 0.14)
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: sleepActive ? accent.withValues(alpha: 0.48) : line,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 13,
                      color: sleepActive ? accent : muted,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      sleepText,
                      style: TextStyle(
                        color: sleepActive ? accent : muted,
                        fontSize: AppTypography.labelMicro,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            );

            final immersiveButton =
                widget.onOpenImmersive == null
                    ? null
                    : Tooltip(
                      message: immersiveLabel,
                      child: InkWell(
                        key: const ValueKey('readerTtsImmersiveButton'),
                        borderRadius: BorderRadius.circular(999),
                        onTap: hasChunks ? widget.onOpenImmersive : null,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: wide ? 11 : 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.34),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.graphic_eq_rounded,
                                size: 15,
                                color: accent,
                              ),
                              if (wide) ...[
                                const SizedBox(width: 5),
                                Text(
                                  immersiveLabel,
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: AppTypography.labelSmall,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );

            if (!wide) {
              // 移动端/窄窗：紧凑单行高辨识度控制台，320px 下零溢出。
              final veryCompact = constraints.maxWidth < 380;
              return Material(
                color: surface,
                elevation: 8,
                shadowColor: shadow.withValues(alpha: 0.24),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: line)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: veryCompact ? 4 : 10,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: BoxConstraints.tightFor(
                            width: veryCompact ? 26 : 30,
                            height: veryCompact ? 26 : 30,
                          ),
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            Icons.skip_previous_rounded,
                            size: veryCompact ? 18 : 19,
                            color:
                                hasChunks && ctrl.chunkIndex > 0
                                    ? fg
                                    : muted.withValues(alpha: 0.45),
                          ),
                          tooltip: l10n.readerPreviousPage,
                          onPressed:
                              hasChunks && ctrl.chunkIndex > 0
                                  ? () => unawaited(ctrl.stepSentence(-1))
                                  : null,
                        ),
                        SizedBox(width: veryCompact ? 1 : 2),
                        playButton,
                        SizedBox(width: veryCompact ? 1 : 2),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: BoxConstraints.tightFor(
                            width: veryCompact ? 26 : 30,
                            height: veryCompact ? 26 : 30,
                          ),
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            Icons.skip_next_rounded,
                            size: veryCompact ? 18 : 19,
                            color:
                                hasChunks && ctrl.chunkIndex + 1 < total
                                    ? fg
                                    : muted.withValues(alpha: 0.45),
                          ),
                          tooltip: l10n.readerNextPage,
                          onPressed:
                              hasChunks && ctrl.chunkIndex + 1 < total
                                  ? () => unawaited(ctrl.stepSentence(1))
                                  : null,
                        ),
                        if (hasChunks && !veryCompact) ...[
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '$displayIndex/$total',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: muted,
                                fontSize: AppTypography.labelMicro,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                        if (ctrl.isUsingNeuralVoice) ...[
                          const SizedBox(width: 4),
                          Tooltip(
                            message: isZh ? '神经语音朗读' : 'Neural TTS',
                            child: Icon(
                              Icons.auto_awesome_rounded,
                              key: const ValueKey('readerTtsNeuralCompactIcon'),
                              size: 13,
                              color:
                                  (settings?.isDark ??
                                          Theme.of(context).brightness ==
                                              Brightness.dark)
                                      ? accent
                                      : Color.lerp(accent, fg, 0.28) ?? accent,
                            ),
                          ),
                        ],
                        const Spacer(),
                        InkWell(
                          key: const ValueKey('readerTtsSpeedCycleButton'),
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => _cycleSpeed(speed),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: veryCompact ? 6 : 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: line),
                            ),
                            child: Text(
                              '${speed.toStringAsFixed(speed % 0.5 == 0 ? 1 : 2)}x',
                              style: TextStyle(
                                color: fg,
                                fontSize: AppTypography.labelMicro,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: veryCompact ? 2 : 4),
                        IconButton(
                          key: const ValueKey('readerTtsVoiceButton'),
                          visualDensity: VisualDensity.compact,
                          constraints: BoxConstraints.tightFor(
                            width: veryCompact ? 24 : 28,
                            height: veryCompact ? 24 : 28,
                          ),
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            Icons.record_voice_over_rounded,
                            size: veryCompact ? 15 : 16,
                            color: ctrl.isUsingNeuralVoice ? accent : muted,
                          ),
                          tooltip: isZh ? '朗读音色' : 'Voice',
                          onPressed:
                              () => unawaited(
                                showReaderTtsVoiceSheet(
                                  context: context,
                                  controller: ctrl,
                                  settings: settings,
                                ),
                              ),
                        ),
                        if (!veryCompact) ...[
                          const SizedBox(width: 2),
                          sleepPill,
                        ],
                        if (immersiveButton != null) ...[
                          const SizedBox(width: 4),
                          immersiveButton,
                        ],
                        if (widget.onClose != null) ...[
                          const SizedBox(width: 2),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints.tightFor(
                              width: 28,
                              height: 28,
                            ),
                            padding: EdgeInsets.zero,
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: muted,
                            ),
                            tooltip: l10n.coreClose,
                            onPressed: () {
                              unawaited(ctrl.stop());
                              widget.onClose!.call();
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }

            // 桌面/平板宽屏：居中悬浮圆润胶囊条，与阅读页面留白浑然一体。
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Material(
                    color: surface,
                    elevation: 12,
                    shadowColor: shadow.withValues(alpha: 0.22),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: line),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.skip_previous_rounded,
                              size: 20,
                              color:
                                  hasChunks && ctrl.chunkIndex > 0
                                      ? fg
                                      : muted.withValues(alpha: 0.45),
                            ),
                            tooltip: l10n.readerPreviousPage,
                            onPressed:
                                hasChunks && ctrl.chunkIndex > 0
                                    ? () => unawaited(ctrl.stepSentence(-1))
                                    : null,
                          ),
                          playButton,
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.skip_next_rounded,
                              size: 20,
                              color:
                                  hasChunks && ctrl.chunkIndex + 1 < total
                                      ? fg
                                      : muted.withValues(alpha: 0.45),
                            ),
                            tooltip: l10n.readerNextPage,
                            onPressed:
                                hasChunks && ctrl.chunkIndex + 1 < total
                                    ? () => unawaited(ctrl.stepSentence(1))
                                    : null,
                          ),
                          if (ctrl.isActive)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.stop_rounded,
                                size: 19,
                                color: muted,
                              ),
                              tooltip: l10n.readerTtsStop,
                              onPressed: () => unawaited(ctrl.stop()),
                            ),
                          const SizedBox(width: 6),
                          if (hasChunks)
                            Text(
                              '$displayIndex / $total',
                              style: TextStyle(
                                color: muted,
                                fontSize: AppTypography.labelMicro,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          if (ctrl.isUsingNeuralVoice) ...[
                            const SizedBox(width: 8),
                            Builder(
                              builder: (context) {
                                final isDark =
                                    settings?.isDark ??
                                    Theme.of(context).brightness ==
                                        Brightness.dark;
                                final badgeFg =
                                    isDark
                                        ? accent
                                        : Color.lerp(accent, fg, 0.28) ??
                                            accent;
                                return Container(
                                  key: const ValueKey('readerTtsNeuralBadge'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgeFg.withValues(
                                      alpha: isDark ? 0.14 : 0.10,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: badgeFg.withValues(alpha: 0.28),
                                    ),
                                  ),
                                  child: Text(
                                    isZh ? '神经语音' : 'Neural',
                                    style: TextStyle(
                                      color: badgeFg,
                                      fontSize: AppTypography.labelMicro,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                          const SizedBox(width: 10),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                activeTrackColor: accent,
                                inactiveTrackColor: fg.withValues(alpha: 0.15),
                                thumbColor: accent,
                                overlayColor: accent.withValues(alpha: 0.14),
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6,
                                ),
                              ),
                              child: AppSlider(
                                value: speed,
                                min: 0.5,
                                max: 2.0,
                                divisions: 6,
                                label: '${speed.toStringAsFixed(1)}x',
                                onChanged: (v) => unawaited(ctrl.setSpeed(v)),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 38,
                            child: Text(
                              '${speed.toStringAsFixed(1)}x',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: fg,
                                fontSize: AppTypography.labelSmall,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          InkWell(
                            key: const ValueKey('readerTtsVoiceButton'),
                            borderRadius: BorderRadius.circular(999),
                            onTap:
                                () => unawaited(
                                  showReaderTtsVoiceSheet(
                                    context: context,
                                    controller: ctrl,
                                    settings: settings,
                                  ),
                                ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: line),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.record_voice_over_rounded,
                                    size: 13,
                                    color:
                                        ctrl.isUsingNeuralVoice
                                            ? accent
                                            : muted,
                                  ),
                                  const SizedBox(width: 4),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 72,
                                    ),
                                    child: Text(
                                      ctrl.activeVoiceLabel ??
                                          (isZh ? '音色' : 'Voice'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: fg,
                                        fontSize: AppTypography.labelMicro,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          sleepPill,
                          if (immersiveButton != null) ...[
                            const SizedBox(width: 8),
                            immersiveButton,
                          ],
                          if (widget.onClose != null) ...[
                            const SizedBox(width: 4),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: muted,
                              ),
                              tooltip: l10n.coreClose,
                              onPressed: () {
                                unawaited(ctrl.stop());
                                widget.onClose!.call();
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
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

/// 用户在 TTS 朗读期间手动滚离或翻离当前朗读位置后出现的轻量「回到朗读处」悬浮胶囊。
class ReaderTtsReturnToSpeakingPill extends StatelessWidget {
  const ReaderTtsReturnToSpeakingPill({
    required this.settings,
    required this.onTap,
    super.key,
  });

  final ReaderViewSettings settings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final accent = settings.accentColor;
    final surface = settings.controlSurfaceColor;
    final shadow = settings.shadowColor;

    return Material(
      color: surface,
      elevation: 8,
      shadowColor: shadow.withValues(alpha: 0.25),
      shape: StadiumBorder(
        side: BorderSide(color: accent.withValues(alpha: 0.42)),
      ),
      child: InkWell(
        key: const ValueKey('readerTtsReturnToSpeakingPill'),
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.my_location_rounded, size: 15, color: accent),
              const SizedBox(width: 6),
              Text(
                isZh ? '回到朗读处' : 'Back to speaking',
                style: TextStyle(
                  color: accent,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
