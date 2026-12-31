import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/utils/image_decode_width.dart';

import 'package:omninest/app/desktop/desktop_brand.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_codes.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/utils/download_url_opener.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/features/photos/application/photo_repository_providers.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/domain/photo_share_link.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_thumb_image.dart';

bool _isPhotoSharePasswordError(String? code) {
  return code == AppErrorCodes.needPassword ||
      code == AppErrorCodes.passwordInvalid ||
      code == AppErrorCodes.sharePasswordRequired;
}

/// 桌面端公开分享独立壳层：顶栏展示品牌与返回门户入口，正片使用 Quiet Space 画布。
class _DesktopPublicShareShell extends StatelessWidget {
  const _DesktopPublicShareShell({required this.child, this.trailing});

  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return ColoredBox(
      color: skin.bg,
      child: Column(
        children: [
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: skin.line)),
            ),
            child: Row(
              children: [
                const DesktopBrandLockup(),
                const Spacer(),
                if (trailing != null) ...[trailing!, const SizedBox(width: 10)],
                DesktopButton(
                  label: l10n.coreBackToPortal,
                  icon: DesktopIcons.home,
                  variant: DesktopButtonVariant.ghost,
                  onPressed:
                      () => exitDetailRoute(
                        context,
                        fallbackRoute: DesktopRoutes.home,
                      ),
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _DesktopSharePasswordCard extends StatefulWidget {
  const _DesktopSharePasswordCard({
    required this.title,
    required this.subtitle,
    required this.onSubmit,
    this.errorText,
  });

  final String title;
  final String subtitle;
  final String? errorText;
  final ValueChanged<String> onSubmit;

  @override
  State<_DesktopSharePasswordCard> createState() =>
      _DesktopSharePasswordCardState();
}

class _DesktopSharePasswordCardState extends State<_DesktopSharePasswordCard> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onSubmit(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: DesktopCard(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: skin.accentWash(0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: skin.accentWash(0.32)),
                  ),
                  child: Icon(DesktopIcons.lock, size: 20, color: skin.accent),
                ),
              ),
              const SizedBox(height: 16),
              Text(widget.title, style: DesktopType.panelTitle(skin.text)),
              const SizedBox(height: 6),
              Text(widget.subtitle, style: DesktopType.dense(skin.text2)),
              if (widget.errorText != null) ...[
                const SizedBox(height: 10),
                Text(widget.errorText!, style: DesktopType.dense(skin.bad)),
              ],
              const SizedBox(height: 18),
              DesktopTextField(
                controller: _controller,
                obscure: true,
                hint: l10n.photosEnterPassword,
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 14),
              DesktopButton(
                label: l10n.photosAccess,
                variant: DesktopButtonVariant.primary,
                fullWidth: true,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 桌面端公开共享相册页（对齐 `/shared/photos/:token`）。
class DesktopSharedPhotoAlbumPage extends ConsumerStatefulWidget {
  const DesktopSharedPhotoAlbumPage({required this.token, super.key});

  final String token;

  @override
  ConsumerState<DesktopSharedPhotoAlbumPage> createState() =>
      _DesktopSharedPhotoAlbumPageState();
}

class _DesktopSharedPhotoAlbumPageState
    extends ConsumerState<DesktopSharedPhotoAlbumPage> {
  String? _password;
  bool _needPassword = false;
  String? _passwordError;
  PhotoSharedAlbum? _album;
  Object? _error;
  bool _loading = true;
  bool _loadingMore = false;
  int _loadGeneration = 0;
  String? _sessionToken;
  int? _lightboxIndex;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAlbum());
  }

  @override
  void didUpdateWidget(covariant DesktopSharedPhotoAlbumPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.token != widget.token) {
      _password = null;
      _needPassword = false;
      _passwordError = null;
      _sessionToken = null;
      _lightboxIndex = null;
      unawaited(_loadAlbum());
    }
  }

  @override
  void dispose() {
    _loadGeneration++;
    super.dispose();
  }

  Future<PhotoSharedAlbum> _accessSharedPage(int page, int size) async {
    final repo = ref.read(photoRepositoryProvider);
    var sessionToken = _sessionToken;
    if (sessionToken == null) {
      sessionToken = await repo.authorizeSharedAlbum(
        widget.token,
        password: _password,
      );
      _sessionToken = sessionToken;
    }
    try {
      return await repo.accessSharedAlbum(
        widget.token,
        sessionToken: sessionToken,
        page: page,
        size: size,
      );
    } on Object catch (error) {
      final code = describeUserFacingError(error).code;
      if (code != AppErrorCodes.shareSessionInvalid && code != 'UNAUTHORIZED') {
        rethrow;
      }
      final renewed = await repo.authorizeSharedAlbum(
        widget.token,
        password: _password,
      );
      _sessionToken = renewed;
      return repo.accessSharedAlbum(
        widget.token,
        sessionToken: renewed,
        page: page,
        size: size,
      );
    }
  }

  Future<void> _loadAlbum() async {
    final generation = ++_loadGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(photoRepositoryProvider);
      final sessionToken = await repo.authorizeSharedAlbum(
        widget.token,
        password: _password,
      );
      if (!mounted || generation != _loadGeneration) return;
      _sessionToken = sessionToken;
      final album = await repo.accessSharedAlbum(
        widget.token,
        sessionToken: sessionToken,
        page: 0,
        size: 50,
      );
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _album = album;
        _loading = false;
        _needPassword = false;
        _passwordError = null;
      });
    } on Object catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      final l10n = AppLocalizations.of(context);
      final code = describeUserFacingError(error).code;
      if (_isPhotoSharePasswordError(code)) {
        setState(() {
          _needPassword = true;
          _loading = false;
          _passwordError =
              _password == null || _password!.isEmpty
                  ? null
                  : describeUserFacingError(error, l10n: l10n).displayMessage;
        });
      } else {
        setState(() {
          _error = error;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    final album = _album;
    if (album == null || !album.hasMore || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final next = await _accessSharedPage(album.page + 1, album.size);
      if (!mounted) return;
      final seen = album.photos.map((photo) => photo.id).toSet();
      setState(() {
        _album = PhotoSharedAlbum(
          albumName: album.albumName,
          description: album.description,
          photos: <PhotoItem>[
            ...album.photos,
            ...next.photos.where((photo) => !seen.contains(photo.id)),
          ],
          page: next.page,
          size: next.size,
          total: next.total,
        );
      });
    } on Object catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showDesktopToast(
        context,
        l10n.photosSharedAlbumLoadMoreFailed(
          describeUserFacingError(error, l10n: l10n).displayMessage,
        ),
        kind: DesktopToastKind.error,
      );
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final album = _album;
    final index = _lightboxIndex;

    return _DesktopPublicShareShell(
      child:
          _loading
              ? const Center(child: AppLoading())
              : _error != null
              ? DesktopErrorView(
                message: l10n.photosSharedAlbumAccessError(
                  describeUserFacingError(_error!, l10n: l10n).displayMessage,
                ),
                onRetry: _loadAlbum,
              )
              : _needPassword
              ? _DesktopSharePasswordCard(
                title: l10n.photosSharedAlbumPasswordRequired,
                subtitle: l10n.photosSharedAlbumPasswordHint,
                errorText: _passwordError,
                onSubmit: (password) {
                  _password = password;
                  unawaited(_loadAlbum());
                },
              )
              : album == null
              ? const SizedBox.shrink()
              : Stack(
                fit: StackFit.expand,
                children: [
                  DesktopSliverPage(
                    slivers: [
                      SliverToBoxAdapter(
                        child: DesktopPageHead(
                          eyebrow: l10n.photosAlbumPhotoCountLabel(
                            album.total > 0 ? album.total : album.photos.length,
                          ),
                          title: album.albumName,
                          subtitle: album.description,
                        ),
                      ),
                      if (album.photos.isEmpty)
                        SliverToBoxAdapter(
                          child: DesktopEmpty(
                            icon: DesktopIcons.image,
                            message: l10n.photosNoPhotos,
                            large: true,
                          ),
                        )
                      else ...[
                        SliverLayoutBuilder(
                          builder: (context, constraints) {
                            final cols = (constraints.crossAxisExtent / 210)
                                .floor()
                                .clamp(3, 7);
                            return SliverGrid.builder(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    crossAxisSpacing: 8,
                                    mainAxisSpacing: 8,
                                    childAspectRatio: 1,
                                  ),
                              itemCount: album.photos.length,
                              itemBuilder: (context, i) {
                                final photo = album.photos[i];
                                return GestureDetector(
                                  onTap:
                                      () => setState(() => _lightboxIndex = i),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: PhotoThumbImage(
                                      imageUrl:
                                          photo.coverUrl ??
                                          photo.sourceUrl ??
                                          '',
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                        if (album.hasMore)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 20),
                              child: Center(
                                child: DesktopButton(
                                  label: l10n.photosLoadMore(
                                    album.photos.length,
                                    album.total,
                                  ),
                                  variant: DesktopButtonVariant.soft,
                                  busy: _loadingMore,
                                  onPressed: _loadingMore ? null : _loadMore,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                  if (index != null && index < album.photos.length)
                    _DesktopSharedPhotoLightbox(
                      photos: album.photos,
                      index: index,
                      onIndexChanged:
                          (next) => setState(() => _lightboxIndex = next),
                      onClose: () => setState(() => _lightboxIndex = null),
                    ),
                ],
              ),
    );
  }
}

class _DesktopSharedPhotoLightbox extends StatelessWidget {
  const _DesktopSharedPhotoLightbox({
    required this.photos,
    required this.index,
    required this.onIndexChanged,
    required this.onClose,
  });

  final List<PhotoItem> photos;
  final int index;
  final ValueChanged<int> onIndexChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final photo = photos[index];
    final imageUrl = photo.sourceUrl ?? photo.coverUrl;
    final mediaSize = MediaQuery.sizeOf(context);
    final decodeWidth = quantizedDecodeWidth(
      logicalWidth: mediaSize.width,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      step: 256,
      min: 512,
      max: 2400,
      scale: 1,
    );
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): onClose,
        if (index > 0)
          const SingleActivator(LogicalKeyboardKey.arrowLeft):
              () => onIndexChanged(index - 1),
        if (index < photos.length - 1)
          const SingleActivator(LogicalKeyboardKey.arrowRight):
              () => onIndexChanged(index + 1),
      },
      child: Focus(
        autofocus: true,
        child: ColoredBox(
          color: DesktopPalette.stageBlack.withValues(alpha: 0.94),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(48),
                  child:
                      imageUrl == null
                          ? Icon(
                            DesktopIcons.image,
                            size: 56,
                            color: skin.onStageWash(0.45),
                          )
                          : InteractiveViewer(
                            child: CachedNetworkImage(
                              imageUrl: imageUrl,
                              memCacheWidth: decodeWidth,
                              fit: BoxFit.contain,
                            ),
                          ),
                ),
              ),
              Positioned(
                top: 16,
                right: 20,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${index + 1} / ${photos.length}',
                      style: DesktopType.mono(skin.onStageWash(0.76)),
                    ),
                    const SizedBox(width: 12),
                    DesktopButton.iconOnly(
                      icon: DesktopIcons.close,
                      variant: DesktopButtonVariant.glass,
                      onPressed: onClose,
                    ),
                  ],
                ),
              ),
              if (index > 0)
                Positioned(
                  left: 20,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: DesktopButton.iconOnly(
                      icon: DesktopIcons.left,
                      variant: DesktopButtonVariant.glass,
                      onPressed: () => onIndexChanged(index - 1),
                    ),
                  ),
                ),
              if (index < photos.length - 1)
                Positioned(
                  right: 20,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: DesktopButton.iconOnly(
                      icon: DesktopIcons.chevron,
                      variant: DesktopButtonVariant.glass,
                      onPressed: () => onIndexChanged(index + 1),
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

/// 桌面端公开共享单张照片页（对齐 `/shared/photos/item/:token`）。
class DesktopSharedPhotoItemPage extends ConsumerStatefulWidget {
  const DesktopSharedPhotoItemPage({required this.token, super.key});

  final String token;

  @override
  ConsumerState<DesktopSharedPhotoItemPage> createState() =>
      _DesktopSharedPhotoItemPageState();
}

class _DesktopSharedPhotoItemPageState
    extends ConsumerState<DesktopSharedPhotoItemPage> {
  String? _password;
  bool _needPassword = false;
  String? _passwordError;
  PhotoItem? _photo;
  Object? _error;
  bool _loading = true;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPhoto());
  }

  @override
  void didUpdateWidget(covariant DesktopSharedPhotoItemPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.token != widget.token) {
      _password = null;
      _needPassword = false;
      _passwordError = null;
      _photo = null;
      unawaited(_loadPhoto());
    }
  }

  @override
  void dispose() {
    _loadGeneration++;
    super.dispose();
  }

  Future<void> _loadPhoto() async {
    final generation = ++_loadGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(photoRepositoryProvider);
      final sessionToken = await repo.authorizeSharedPhoto(
        widget.token,
        password: _password,
      );
      if (!mounted || generation != _loadGeneration) return;
      final photo = await repo.accessSharedPhoto(
        widget.token,
        sessionToken: sessionToken,
      );
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _photo = photo;
        _loading = false;
        _needPassword = false;
        _passwordError = null;
      });
    } on Object catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      final code = describeUserFacingError(error).code;
      if (_isPhotoSharePasswordError(code)) {
        setState(() {
          _needPassword = true;
          _loading = false;
          _passwordError =
              _password == null || _password!.isEmpty
                  ? null
                  : describeUserFacingError(
                    error,
                    l10n: AppLocalizations.of(context),
                  ).displayMessage;
        });
      } else {
        setState(() {
          _error = error;
          _loading = false;
        });
      }
    }
  }

  Future<void> _downloadPhoto(PhotoItem photo) async {
    final l10n = AppLocalizations.of(context);
    final url = photo.sourceUrl ?? photo.coverUrl;
    if (url == null || url.isEmpty) return;
    if (openDownloadUrl(url)) {
      showDesktopToast(context, l10n.filesDownloadOpened);
      return;
    }
    final copied = await copyTextToClipboard(url);
    if (!mounted) return;
    showDesktopToast(
      context,
      copied ? l10n.filesDownloadLinkCopied : l10n.clipboardCopyFailed,
      kind: copied ? DesktopToastKind.info : DesktopToastKind.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final photo = _photo;
    final imageUrl = photo?.sourceUrl ?? photo?.coverUrl;

    return _DesktopPublicShareShell(
      trailing:
          photo != null && imageUrl != null
              ? DesktopButton(
                label: l10n.filesDownload,
                icon: DesktopIcons.download,
                variant: DesktopButtonVariant.soft,
                onPressed: () => unawaited(_downloadPhoto(photo)),
              )
              : null,
      child:
          _loading
              ? const Center(child: AppLoading())
              : _error != null
              ? DesktopErrorView(
                message:
                    describeUserFacingError(_error!, l10n: l10n).displayMessage,
                onRetry: _loadPhoto,
              )
              : _needPassword
              ? _DesktopSharePasswordCard(
                title: l10n.photosSharedItemPasswordRequired,
                subtitle: l10n.photosSharedAlbumPasswordHint,
                errorText: _passwordError,
                onSubmit: (password) {
                  _password = password;
                  unawaited(_loadPhoto());
                },
              )
              : photo == null
              ? const SizedBox.shrink()
              : Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child:
                              imageUrl == null
                                  ? Container(
                                    width: 320,
                                    height: 240,
                                    color: skin.raise2,
                                    alignment: Alignment.center,
                                    child: Icon(
                                      DesktopIcons.image,
                                      size: 48,
                                      color: skin.text3,
                                    ),
                                  )
                                  : InteractiveViewer(
                                    child: CachedNetworkImage(
                                      imageUrl: imageUrl,
                                      memCacheWidth: quantizedDecodeWidth(
                                        logicalWidth:
                                            MediaQuery.sizeOf(context).width,
                                        devicePixelRatio:
                                            MediaQuery.devicePixelRatioOf(
                                              context,
                                            ),
                                        step: 256,
                                        min: 512,
                                        max: 2400,
                                        scale: 1,
                                      ),
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      photo.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.medium(skin.text),
                    ),
                  ],
                ),
              ),
    );
  }
}
