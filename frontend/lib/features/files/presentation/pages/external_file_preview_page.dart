import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/files_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/media/active_media_players.dart';
import 'package:omninest/core/media/media_kit_player_factory.dart';
import 'package:omninest/core/media/playback_session_heartbeat_service.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/utils/download_url_opener.dart';
import 'package:omninest/core/utils/file_saver.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/files/application/external_file_preview_provider.dart';
import 'package:omninest/features/files/domain/file_preview_target.dart';
import 'package:omninest/features/files/domain/file_type_utils.dart';
import 'package:pdfrx/pdfrx.dart';

/// 外部存储文件直览页面（支持图片、音视频、PDF、纯文本预览及直下，不复制至受管主存储）。
class ExternalFilePreviewPage extends ConsumerStatefulWidget {
  const ExternalFilePreviewPage({
    required this.target,
    this.embedded = false,
    super.key,
  });

  final ExternalFilePreviewTarget target;

  /// 桌面弹窗嵌入模式：不渲染自身 Scaffold/AppBar，由外层弹窗壳承载标题与关闭动作。
  final bool embedded;

  @override
  ConsumerState<ExternalFilePreviewPage> createState() =>
      _ExternalFilePreviewPageState();
}

class _ExternalFilePreviewPageState
    extends ConsumerState<ExternalFilePreviewPage> {
  PlaybackSessionLease? _sessionLease;
  String? _boundSessionId;
  bool _saving = false;
  bool _mediaPlaying = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final existing =
          ref.read(externalContentTicketProvider(widget.target)).asData?.value;
      if (existing != null) {
        _syncSessionLease(existing);
      }
    });
  }

  @override
  void didUpdateWidget(covariant ExternalFilePreviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.target != widget.target) {
      _disposeSessionLease();
      _mediaPlaying = false;
      final existing =
          ref.read(externalContentTicketProvider(widget.target)).asData?.value;
      if (existing != null) {
        _syncSessionLease(existing);
      }
    }
  }

  @override
  void dispose() {
    _disposeSessionLease();
    super.dispose();
  }

  void _disposeSessionLease() {
    _sessionLease?.dispose();
    _sessionLease = null;
    _boundSessionId = null;
  }

  void _syncSessionLease(ExternalContentTicket? ticket) {
    final sessionId = ticket?.playbackSessionId;
    if (ticket == null || sessionId == null || sessionId.isEmpty) {
      _disposeSessionLease();
      return;
    }
    if (_boundSessionId == sessionId) {
      return;
    }
    _disposeSessionLease();
    final previewType = classifyForPreview(ticket.mimeType, widget.target.name);
    final isMedia =
        previewType == FilePreviewType.video ||
        previewType == FilePreviewType.audio;
    _boundSessionId = sessionId;
    _sessionLease = ref
        .read(playbackSessionHeartbeatServiceProvider)
        .attach(
          sessionId,
          // 音视频按真实播放态决定是否续约；图片/文本/PDF 等静态直览首屏 60m TTL 足够，不空转 12h 续期。
          isActivelyPlaying: () => mounted && isMedia && _mediaPlaying,
        );
    if (!isMedia) {
      _sessionLease?.notifyPlayingChanged(false);
    }
  }

  void _onMediaPlayingChanged(bool playing) {
    _mediaPlaying = playing;
    _sessionLease?.notifyPlayingChanged(playing);
  }

  Future<void> _download(ExternalContentTicket ticket) async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      final url = ticket.downloadUrl;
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
        fileName: widget.target.name,
        sizeBytes:
            ticket.sizeBytes > 0 ? ticket.sizeBytes : widget.target.sizeBytes,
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
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.listen<AsyncValue<ExternalContentTicket>>(
      externalContentTicketProvider(widget.target),
      (_, next) => _syncSessionLease(next.asData?.value),
    );
    final ticketAsync = ref.watch(externalContentTicketProvider(widget.target));
    final ticket = ticketAsync.asData?.value;
    final body = ticketAsync.when(
      loading: () => const Center(child: AppLoading()),
      error: (error, _) {
        final message =
            describeUserFacingError(error, l10n: l10n).displayMessage;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 36,
                    color: context.filesColors.error,
                  ),
                  const SizedBox(height: 12),
                  Text(message, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed:
                        () => ref.invalidate(
                          externalContentTicketProvider(widget.target),
                        ),
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l10n.coreRetry),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      data: (ticket) {
        final previewType = classifyForPreview(
          ticket.mimeType,
          widget.target.name,
        );
        return switch (previewType) {
          FilePreviewType.image => InteractiveViewer(
            minScale: 0.5,
            maxScale: 5,
            child: Center(
              child: CachedNetworkImage(
                imageUrl: ticket.contentUrl,
                fit: BoxFit.contain,
                memCacheWidth: quantizedDecodeWidth(
                  logicalWidth: MediaQuery.sizeOf(context).width,
                  devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                  step: 512,
                  min: 800,
                  max: 8192,
                  scale: 5,
                ),
                placeholder: (context, _) => const AppLoading(),
                errorWidget:
                    (context, _, _) =>
                        Center(child: Text(l10n.filesImageLoadFailed)),
              ),
            ),
          ),
          FilePreviewType.video => _ExternalMediaPlayerBody(
            key: ValueKey(ticket.contentUrl),
            url: ticket.contentUrl,
            audioOnly: false,
            onPlayingChanged: _onMediaPlayingChanged,
            onRetryTicket:
                () => ref.invalidate(
                  externalContentTicketProvider(widget.target),
                ),
          ),
          FilePreviewType.audio => _ExternalMediaPlayerBody(
            key: ValueKey(ticket.contentUrl),
            url: ticket.contentUrl,
            audioOnly: true,
            title: widget.target.name,
            onPlayingChanged: _onMediaPlayingChanged,
            onRetryTicket:
                () => ref.invalidate(
                  externalContentTicketProvider(widget.target),
                ),
          ),
          FilePreviewType.text => _ExternalTextPreviewBody(
            target: widget.target,
          ),
          FilePreviewType.pdf => PdfViewer.uri(
            Uri.parse(ticket.contentUrl),
            params: PdfViewerParams(
              errorBannerBuilder:
                  (context, error, stackTrace, documentRef) => Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l10n.filesPdfDownloadHint),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => unawaited(_download(ticket)),
                          icon: const Icon(Icons.download_rounded),
                          label: Text(l10n.filesDownload),
                        ),
                      ],
                    ),
                  ),
            ),
          ),
          FilePreviewType.unsupported => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.insert_drive_file_outlined,
                  size: 48,
                  color: context.filesColors.onSurfaceVariant,
                ),
                const SizedBox(height: 12),
                Text(widget.target.name, textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(
                  formatFileSize(widget.target.sizeBytes),
                  style: TextStyle(color: context.filesColors.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed:
                      _saving ? null : () => unawaited(_download(ticket)),
                  icon: const Icon(Icons.download_rounded),
                  label: Text(l10n.filesDownload),
                ),
              ],
            ),
          ),
        };
      },
    );

    final subtitle = formatFileSize(
      ticket != null && ticket.sizeBytes > 0
          ? ticket.sizeBytes
          : widget.target.sizeBytes,
    );

    if (widget.embedded) {
      return ColoredBox(
        color: context.filesColors.surface,
        child: Column(
          children: [
            Expanded(child: body),
            if (ticket != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: context.filesColors.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: AppTypography.bodySmall,
                          color: context.filesColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed:
                          _saving ? null : () => unawaited(_download(ticket)),
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: Text(l10n.filesDownload),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    final compact =
        MobileShellScope.isHosted(context) ||
        MediaQuery.sizeOf(context).width < 600;

    if (compact) {
      return Scaffold(
        backgroundColor: context.mobileColors.pageMask,
        body: MobilePageSurface(
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                MobileModuleHeader(
                  title: widget.target.name,
                  subtitle: subtitle,
                  onBack: () => Navigator.of(context).maybePop(),
                  actions: [
                    if (ticket != null)
                      IconButton(
                        tooltip: l10n.filesDownload,
                        onPressed:
                            _saving ? null : () => unawaited(_download(ticket)),
                        style: IconButton.styleFrom(
                          backgroundColor: context.env.iconButtonGlass,
                          foregroundColor: context.env.ink,
                        ),
                        icon: const Icon(Icons.download_rounded),
                      ),
                  ],
                ),
                Expanded(child: body),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: context.filesColors.surface,
      appBar: AppBar(
        title: Text(
          widget.target.name,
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
          if (ticket != null)
            IconButton(
              tooltip: l10n.filesDownload,
              onPressed: _saving ? null : () => unawaited(_download(ticket)),
              icon: const Icon(Icons.download_rounded),
            ),
        ],
      ),
      body: body,
    );
  }
}

class _ExternalTextPreviewBody extends ConsumerWidget {
  const _ExternalTextPreviewBody({required this.target});

  final ExternalFilePreviewTarget target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contentAsync = ref.watch(externalTextPreviewProvider(target));
    return contentAsync.when(
      loading: () => const Center(child: AppLoading()),
      error:
          (error, _) => Center(
            child: Text(
              AppLocalizations.of(context).filesLoadFailed(
                describeUserFacingError(
                  error,
                  l10n: AppLocalizations.of(context),
                ).displayMessage,
              ),
            ),
          ),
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
    );
  }
}

class _ExternalMediaPlayerBody extends StatefulWidget {
  const _ExternalMediaPlayerBody({
    required this.url,
    required this.audioOnly,
    required this.onPlayingChanged,
    required this.onRetryTicket,
    this.title,
    super.key,
  });

  final String url;
  final bool audioOnly;
  final ValueChanged<bool> onPlayingChanged;
  final VoidCallback onRetryTicket;
  final String? title;

  @override
  State<_ExternalMediaPlayerBody> createState() =>
      _ExternalMediaPlayerBodyState();
}

class _ExternalMediaPlayerBodyState extends State<_ExternalMediaPlayerBody> {
  late final Player _player;
  VideoController? _videoController;
  bool _playing = false;
  String? _errorMessage;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<String>? _errorSub;

  @override
  void initState() {
    super.initState();
    _player = createOmniNestMediaPlayer();
    registerActiveMediaPlayer(_player);
    if (!widget.audioOnly) {
      _videoController = VideoController(_player);
    }
    _playingSub = _player.stream.playing.listen((playing) {
      widget.onPlayingChanged(playing);
      if (mounted) {
        setState(() {
          _playing = playing;
          if (playing && _errorMessage != null) {
            _errorMessage = null;
          }
        });
      }
    });
    _errorSub = _player.stream.error.listen((message) {
      final trimmed = message.trim();
      if (trimmed.isEmpty || !mounted) {
        return;
      }
      // libmpv 原始错误串常包含带签名/票据参数的完整 URL，严禁原样暴露给 UI。
      final l10n = AppLocalizations.of(context);
      setState(
        () =>
            _errorMessage =
                widget.audioOnly
                    ? l10n.filesCannotLoadAudio
                    : l10n.filesCannotLoadVideo,
      );
    });
    unawaited(_openMedia());
  }

  Future<void> _openMedia() async {
    try {
      await _player.open(Media(widget.url));
    } on Object {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        setState(
          () =>
              _errorMessage =
                  widget.audioOnly
                      ? l10n.filesCannotLoadAudio
                      : l10n.filesCannotLoadVideo,
        );
      }
    }
  }

  @override
  void dispose() {
    widget.onPlayingChanged(false);
    _playingSub?.cancel();
    _errorSub?.cancel();
    unawaited(stopAndDisposeMediaPlayer(_player));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: context.filesColors.error,
              ),
              const SizedBox(height: 12),
              Text(_errorMessage!, textAlign: TextAlign.center, maxLines: 4),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: widget.onRetryTicket,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(l10n.coreRetry),
              ),
            ],
          ),
        ),
      );
    }
    if (!widget.audioOnly && _videoController != null) {
      return Center(child: Video(controller: _videoController!));
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.audiotrack_rounded,
            size: 56,
            color: context.filesColors.onSurfaceVariant,
          ),
          if (widget.title != null) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(widget.title!, textAlign: TextAlign.center),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => unawaited(_player.playOrPause()),
            icon: Icon(
              _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            ),
            label: Text(_playing ? l10n.videoPause : l10n.videoPlay),
          ),
        ],
      ),
    );
  }
}
