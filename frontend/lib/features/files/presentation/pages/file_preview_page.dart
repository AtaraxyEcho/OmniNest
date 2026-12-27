import 'dart:async';

import 'package:flutter/services.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/files_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/media/active_media_players.dart';
import 'package:omninest/core/media/media_kit_player_factory.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/utils/download_url_opener.dart';
import 'package:omninest/core/utils/file_saver.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/files/application/file_download_url_provider.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/domain/file_type_utils.dart';
import 'package:pdfrx/pdfrx.dart';

/// 全屏文件预览页面。
class FilePreviewPage extends ConsumerStatefulWidget {
  const FilePreviewPage({required this.file, this.embedded = false, super.key});

  final FileNode file;

  /// 桌面弹窗嵌入形态：不渲染 Scaffold/AppBar（标题、大小与操作钮由
  /// 弹窗壳统一提供），仅输出预览内容本体。
  final bool embedded;

  @override
  ConsumerState<FilePreviewPage> createState() => _FilePreviewPageState();
}

class _FilePreviewPageState extends ConsumerState<FilePreviewPage> {
  @override
  Widget build(BuildContext context) {
    final previewType = classifyForPreview(
      widget.file.mimeType,
      widget.file.name,
    );
    final preview = switch (previewType) {
      FilePreviewType.image => _ImagePreview(file: widget.file),
      FilePreviewType.video => _VideoPreview(file: widget.file),
      FilePreviewType.audio => _AudioPreview(file: widget.file),
      FilePreviewType.text => _TextPreview(file: widget.file),
      FilePreviewType.pdf => _PdfPreview(file: widget.file),
      FilePreviewType.unsupported => _UnsupportedPreview(file: widget.file),
    };
    if (widget.embedded) {
      // 嵌入形态：弹窗壳负责标题/操作钮，这里只输出内容底色与本体。
      return ColoredBox(color: context.filesColors.surface, child: preview);
    }
    final compact =
        MobileShellScope.isHosted(context) ||
        MediaQuery.sizeOf(context).width < 600;
    final subtitle = formatFileSize(widget.file.sizeBytes);

    if (compact) {
      return Scaffold(
        backgroundColor: context.mobileColors.pageMask,
        body: MobilePageSurface(
          child: Column(
            children: [
              MobileModuleHeader(
                title: widget.file.name,
                subtitle: subtitle,
                onBack: () => exitDetailRoute(context, fallbackRoute: '/files'),
                actions: [
                  _FilePreviewDownloadButton(file: widget.file, compact: true),
                ],
              ),
              Expanded(child: preview),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: context.filesColors.surface,
      appBar: AppBar(
        title: Text(
          widget.file.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                subtitle,
                style: TextStyle(
                  fontSize: AppTypography.bodyMedium,
                  color: context.filesColors.onSurfaceVariant,
                ),
              ),
            ),
          ),
          _FilePreviewDownloadButton(file: widget.file),
        ],
      ),
      body: preview,
    );
  }
}

class _FilePreviewDownloadButton extends ConsumerStatefulWidget {
  const _FilePreviewDownloadButton({required this.file, this.compact = false});

  final FileNode file;
  final bool compact;

  @override
  ConsumerState<_FilePreviewDownloadButton> createState() =>
      _FilePreviewDownloadButtonState();
}

class _FilePreviewDownloadButtonState
    extends ConsumerState<_FilePreviewDownloadButton> {
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      tooltip: l10n.filesDownload,
      onPressed: _saving ? null : _download,
      style:
          widget.compact
              ? IconButton.styleFrom(
                backgroundColor: context.env.iconButtonGlass,
                foregroundColor: context.env.ink,
                side: BorderSide(color: context.env.line10),
                minimumSize: const Size.square(48),
              )
              : null,
      icon:
          _saving
              ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
              : const Icon(Icons.download_rounded),
    );
  }

  Future<void> _download() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      final url = await ref.read(
        filePreviewDownloadUrlProvider(widget.file).future,
      );
      if (!mounted) return;
      if (url == null || url.isEmpty) {
        showOmniFeedback(
          context,
          l10n.filesDownloadFailed,
          severity: OmniFeedbackSeverity.error,
        );
        return;
      }
      if (kIsWeb) {
        if (openDownloadUrl(url)) {
          showOmniFeedback(
            context,
            l10n.filesDownloadOpened,
            severity: OmniFeedbackSeverity.success,
          );
          return;
        }
        final copied = await copyTextToClipboard(url);
        if (!mounted) return;
        showOmniFeedback(
          context,
          copied ? l10n.filesDownloadLinkCopied : l10n.clipboardCopyFailed,
          severity:
              copied
                  ? OmniFeedbackSeverity.success
                  : OmniFeedbackSeverity.error,
        );
        return;
      }
      final result = await saveDownloadUrlToLocalFile(
        url: url,
        fileName: widget.file.name,
        sizeBytes: widget.file.sizeBytes,
      );
      if (!mounted || result is LocalFileSaveCancelled) return;
      showOmniFeedback(
        context,
        l10n.filesDownloadSaved,
        severity: OmniFeedbackSeverity.success,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      final detail = describeUserFacingError(error, l10n: l10n).displayMessage;
      showOmniFeedback(
        context,
        '${l10n.filesDownloadFailed}: $detail',
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

// ---- 图片预览 ----

class _ImagePreview extends ConsumerWidget {
  const _ImagePreview({required this.file});

  final FileNode file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final urlAsync = ref.watch(filePreviewDownloadUrlProvider(file));
    return urlAsync.when(
      data: (url) {
        if (url == null || url.isEmpty) {
          return Center(
            child: Text(AppLocalizations.of(context).filesCannotLoadImage),
          );
        }
        return InteractiveViewer(
          minScale: 0.5,
          maxScale: 5,
          child: Center(
            child: CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.contain,
              // 预览按屏宽解码并量化档位，最大化时不反复重解码。
              memCacheWidth: quantizedDecodeWidth(
                logicalWidth: MediaQuery.sizeOf(context).width,
                devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                step: 512,
                min: 800,
                max: 8192,
                scale: 5,
              ),
              placeholder: (context, url) => const AppLoading(),
              errorWidget:
                  (context, url, error) => Center(
                    child: Text(
                      AppLocalizations.of(context).filesImageLoadFailed,
                    ),
                  ),
            ),
          ),
        );
      },
      loading: () => const AppLoading(),
      error:
          (e, st) => Center(
            child: Text(AppLocalizations.of(context).filesCannotGetImageUrl),
          ),
    );
  }
}

// ---- 视频预览 ----

class _VideoPreview extends ConsumerWidget {
  const _VideoPreview({required this.file});

  final FileNode file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final urlAsync = ref.watch(filePreviewDownloadUrlProvider(file));
    return urlAsync.when(
      data: (url) {
        if (url == null || url.isEmpty) {
          return Center(
            child: Text(AppLocalizations.of(context).filesCannotLoadVideo),
          );
        }
        return _VideoPlayerBody(key: ValueKey(url), url: url);
      },
      loading: () => const AppLoading(),
      error:
          (e, st) => Center(
            child: Text(AppLocalizations.of(context).filesCannotGetVideoUrl),
          ),
    );
  }
}

class _VideoPlayerBody extends StatefulWidget {
  const _VideoPlayerBody({required this.url, super.key});

  final String url;

  @override
  State<_VideoPlayerBody> createState() => _VideoPlayerBodyState();
}

class _VideoPlayerBodyState extends State<_VideoPlayerBody> {
  late final Player _player;
  late final VideoController _videoController;
  late final MediaPreviewLoadController _loadController;

  @override
  void initState() {
    super.initState();
    _player = createOmniNestMediaPlayer();
    registerActiveMediaPlayer(_player);
    _videoController = VideoController(_player);
    _loadController = MediaPreviewLoadController(
      opener: (url) => _player.open(Media(url)),
    )..addListener(_handleLoadChanged);
    unawaited(_loadController.load(widget.url));
  }

  void _handleLoadChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _loadController
      ..removeListener(_handleLoadChanged)
      ..dispose();
    unawaited(stopAndDisposeMediaPlayer(_player));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return switch (_loadController.state) {
      MediaPreviewLoadState.loading => const AppLoading(),
      MediaPreviewLoadState.failed => _MediaPreviewFailure(
        message: AppLocalizations.of(context).filesCannotLoadVideo,
        onRetry: () => unawaited(_loadController.retry()),
      ),
      MediaPreviewLoadState.ready => Center(
        child: Video(controller: _videoController),
      ),
    };
  }
}

// ---- 音频预览 ----

class _MediaPreviewFailure extends StatelessWidget {
  const _MediaPreviewFailure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                color: context.filesColors.error,
                size: 36,
              ),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: Text(AppLocalizations.of(context).coreRetry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- 文本预览 ----

class _TextPreview extends ConsumerWidget {
  const _TextPreview({required this.file});

  final FileNode file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contentAsync = ref.watch(filePreviewTextProvider(file));
    return contentAsync.when(
      data:
          (content) => SelectionArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: SelectableText(
                content,
                style: const TextStyle(
                  fontFamily: AppTypography.monoFamily,
                  fontFamilyFallback: AppTypography.monoFamilyFallback,
                  fontSize: AppTypography.bodyMedium,
                  height: 1.5,
                ),
              ),
            ),
          ),
      loading: () => const AppLoading(),
      error:
          (error, stackTrace) => Center(
            child: Text(
              AppLocalizations.of(context).filesLoadFailed(
                describeUserFacingError(
                  error,
                  l10n: AppLocalizations.of(context),
                ).displayMessage,
              ),
            ),
          ),
    );
  }
}

// ---- PDF 预览 ----

class _PdfPreview extends ConsumerWidget {
  const _PdfPreview({required this.file});

  final FileNode file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final urlAsync = ref.watch(filePreviewDownloadUrlProvider(file));
    return urlAsync.when(
      loading: () => const AppLoading(),
      error:
          (error, stackTrace) => _MediaPreviewFailure(
            message: errorReason(error, AppLocalizations.of(context)),
            onRetry: () => ref.invalidate(filePreviewDownloadUrlProvider(file)),
          ),
      data: (url) {
        if (url == null || url.isEmpty) {
          return _MediaPreviewFailure(
            message: l10n.filesPdfDownloadHint,
            onRetry: () => ref.invalidate(filePreviewDownloadUrlProvider(file)),
          );
        }
        return Column(
          children: [
            Expanded(
              child: PdfViewer.uri(
                Uri.parse(url),
                params: PdfViewerParams(
                  // 签名地址与页面不同源，Web 上可能因跨源或分段读取被拦下；
                  // pdfrx 默认错误横幅是英文原文，这里换成与「拿不到地址」同一张卡片，
                  // 下载入口仍在下方，用户不必退出预览去列表里找。
                  errorBannerBuilder:
                      (context, error, stackTrace, documentRef) =>
                          _MediaPreviewFailure(
                            message: l10n.filesPdfDownloadHint,
                            onRetry:
                                () => ref.invalidate(
                                  filePreviewDownloadUrlProvider(file),
                                ),
                          ),
                ),
              ),
            ),
            _PdfActionBar(
              url: url,
              fileName: file.name,
              sizeBytes: file.sizeBytes,
            ),
          ],
        );
      },
    );
  }
}

/// PDF 预览底部的下载入口。
///
/// 内联渲染与下载走同一条签名地址：浏览器端若被 CORS 或分段读取拦下，
/// 用户仍然拿得到文件，不必关掉预览回列表里再找下载菜单。
class _PdfActionBar extends StatefulWidget {
  const _PdfActionBar({
    required this.url,
    required this.fileName,
    required this.sizeBytes,
  });

  final String url;
  final String fileName;
  final int sizeBytes;

  @override
  State<_PdfActionBar> createState() => _PdfActionBarState();
}

class _PdfActionBarState extends State<_PdfActionBar> {
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: OutlinedButton.icon(
          onPressed: _saving ? null : _onDownload,
          icon: const Icon(Icons.download_rounded),
          label: Text(l10n.filesDownload),
        ),
      ),
    );
  }

  Future<void> _onDownload() async {
    final l10n = AppLocalizations.of(context);
    if (kIsWeb) {
      if (openDownloadUrl(widget.url)) {
        showOmniFeedback(
          context,
          l10n.filesDownloadOpened,
          severity: OmniFeedbackSeverity.success,
        );
        return;
      }
      await _copyLink(context);
      return;
    }
    setState(() => _saving = true);
    try {
      final result = await saveDownloadUrlToLocalFile(
        url: widget.url,
        fileName: widget.fileName,
        sizeBytes: widget.sizeBytes,
      );
      if (!mounted || result is LocalFileSaveCancelled) {
        return;
      }
      showOmniFeedback(
        context,
        l10n.filesDownloadSaved,
        severity: OmniFeedbackSeverity.success,
      );
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      final detail = describeUserFacingError(error, l10n: l10n).displayMessage;
      showOmniFeedback(
        context,
        '${l10n.filesDownloadFailed}: $detail',
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _copyLink(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final copied = await copyTextToClipboard(widget.url);
    if (!context.mounted) {
      return;
    }
    showOmniFeedback(
      context,
      copied ? l10n.filesDownloadLinkCopied : l10n.clipboardCopyFailed,
      severity:
          copied ? OmniFeedbackSeverity.success : OmniFeedbackSeverity.error,
    );
  }
}

// ---- 不支持的文件类型 ----

class _UnsupportedPreview extends StatelessWidget {
  const _UnsupportedPreview({required this.file});

  final FileNode file;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Card(
          margin: const EdgeInsets.all(24),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.insert_drive_file_outlined,
                  size: 64,
                  color: context.filesColors.onSurfaceVariant,
                ),
                const SizedBox(height: 16),
                Text(
                  file.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppTypography.titleMedium,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                _InfoRow(
                  label: AppLocalizations.of(context).filesType,
                  value:
                      file.mimeType ??
                      AppLocalizations.of(context).filesUnknown,
                ),
                _InfoRow(
                  label: AppLocalizations.of(context).filesSizeLabel,
                  value: formatFileSize(file.sizeBytes),
                ),
                _InfoRow(
                  label: AppLocalizations.of(context).filesPath,
                  value: file.normalizedPath,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 48,
            child: Text(
              label,
              style: TextStyle(
                fontSize: AppTypography.bodyMedium,
                color: context.filesColors.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: AppTypography.bodyMedium),
            ),
          ),
        ],
      ),
    );
  }
}

class _AudioPreview extends ConsumerWidget {
  const _AudioPreview({required this.file});

  final FileNode file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final urlAsync = ref.watch(filePreviewDownloadUrlProvider(file));
    return urlAsync.when(
      data: (url) {
        if (url == null || url.isEmpty) {
          return Center(
            child: Text(AppLocalizations.of(context).filesCannotLoadAudio),
          );
        }
        return _AudioPlayerBody(key: ValueKey(url), file: file, url: url);
      },
      loading: () => const AppLoading(),
      error:
          (e, st) => Center(
            child: Text(AppLocalizations.of(context).filesCannotGetAudioUrl),
          ),
    );
  }
}

class _AudioPlayerBody extends StatefulWidget {
  const _AudioPlayerBody({required this.file, required this.url, super.key});

  final FileNode file;
  final String url;

  @override
  State<_AudioPlayerBody> createState() => _AudioPlayerBodyState();
}

class _AudioPlayerBodyState extends State<_AudioPlayerBody> {
  late final Player _player;
  late final MediaPreviewLoadController _loadController;
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _player = createOmniNestMediaPlayer();
    registerActiveMediaPlayer(_player);
    _loadController = MediaPreviewLoadController(
      opener: (url) => _player.open(Media(url)),
    )..addListener(_handleLoadChanged);
    _playingSub = _player.stream.playing.listen((playing) {
      if (mounted) setState(() => _playing = playing);
    });
    _positionSub = _player.stream.position.listen((pos) {
      if (mounted) setState(() => _position = pos);
    });
    _durationSub = _player.stream.duration.listen((dur) {
      if (mounted) setState(() => _duration = dur);
    });
    unawaited(_loadController.load(widget.url));
  }

  void _handleLoadChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _playingSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _loadController
      ..removeListener(_handleLoadChanged)
      ..dispose();
    unawaited(stopAndDisposeMediaPlayer(_player));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return switch (_loadController.state) {
      MediaPreviewLoadState.loading => const AppLoading(),
      MediaPreviewLoadState.failed => _MediaPreviewFailure(
        message: AppLocalizations.of(context).filesCannotLoadAudio,
        onRetry: () => unawaited(_loadController.retry()),
      ),
      MediaPreviewLoadState.ready => CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.space):
              () => _player.playOrPause(),
          const SingleActivator(LogicalKeyboardKey.arrowLeft):
              () => _seekBy(const Duration(seconds: -5)),
          const SingleActivator(LogicalKeyboardKey.arrowRight):
              () => _seekBy(const Duration(seconds: 5)),
          const SingleActivator(LogicalKeyboardKey.keyM): _toggleMute,
        },
        child: Focus(
          autofocus: true,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Card(
                margin: const EdgeInsets.all(24),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.audiotrack,
                        size: 64,
                        color: context.filesColors.primary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        widget.file.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: AppTypography.titleMedium,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 24),
                      AppSlider(
                        value:
                            _duration.inMilliseconds <= 0
                                ? 0
                                : (_position.inMilliseconds /
                                        _duration.inMilliseconds)
                                    .clamp(0.0, 1.0),
                        onChanged: (value) {
                          final pos = Duration(
                            milliseconds:
                                (value * _duration.inMilliseconds).round(),
                          );
                          _player.seek(pos);
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _formatDuration(_position),
                              style: TextStyle(
                                fontSize: AppTypography.bodySmall,
                                color: context.filesColors.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              _formatDuration(_duration),
                              style: TextStyle(
                                fontSize: AppTypography.bodySmall,
                                color: context.filesColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip:
                                _playing
                                    ? AppLocalizations.of(context).corePause
                                    : AppLocalizations.of(context).corePlay,
                            iconSize: 48,
                            icon: Icon(
                              _playing
                                  ? Icons.pause_circle_filled
                                  : Icons.play_circle_filled,
                              color: context.filesColors.primary,
                            ),
                            onPressed: () => _player.playOrPause(),
                          ),
                          const SizedBox(width: 12),
                          IconButton(
                            tooltip:
                                _muted
                                    ? AppLocalizations.of(context).musicUnmute
                                    : AppLocalizations.of(context).musicMute,
                            iconSize: 24,
                            icon: Icon(
                              _muted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              color: context.filesColors.onSurfaceVariant,
                            ),
                            onPressed: _toggleMute,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    };
  }

  void _seekBy(Duration delta) {
    var target = _position + delta;
    if (target < Duration.zero) {
      target = Duration.zero;
    }
    if (_duration > Duration.zero && target > _duration) {
      target = _duration;
    }
    _player.seek(target);
  }

  void _toggleMute() {
    _muted = !_muted;
    _player.setVolume(_muted ? 0 : 100);
    setState(() {});
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

enum MediaPreviewLoadState { loading, ready, failed }

/// 预览打开进度的 Widget 本地编排器。
///
/// 仅承载 presentation 层 loading/ready/failed 与 generation 防串台，
/// 不持有业务领域状态；按 AGENTS 属于页面私有短生命周期控制。
class MediaPreviewLoadController extends ChangeNotifier {
  MediaPreviewLoadController({required this.opener});

  final Future<void> Function(String url) opener;
  MediaPreviewLoadState state = MediaPreviewLoadState.loading;
  String? _url;
  var _generation = 0;
  var _disposed = false;

  Future<void> load(String url) async {
    final generation = ++_generation;
    _url = url;
    state = MediaPreviewLoadState.loading;
    _notifySafely();
    try {
      await opener(url);
      if (_disposed || generation != _generation) {
        return;
      }
      state = MediaPreviewLoadState.ready;
    } on Object {
      if (_disposed || generation != _generation) {
        return;
      }
      state = MediaPreviewLoadState.failed;
    }
    _notifySafely();
  }

  Future<void> retry() async {
    final url = _url;
    if (url != null) {
      await load(url);
    }
  }

  void _notifySafely() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
