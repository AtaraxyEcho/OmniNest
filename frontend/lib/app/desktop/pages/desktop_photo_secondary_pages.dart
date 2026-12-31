import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/errors/user_facing_error_l10n.dart';
import 'package:omninest/core/navigation/navigation_extensions.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_editor_configs.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_grid_tile.dart';

/// 桌面端指定年月照片浏览页（对齐 `/photos/period/:year/:month`）。
class DesktopPhotoPeriodPage extends ConsumerStatefulWidget {
  const DesktopPhotoPeriodPage({
    required this.year,
    required this.month,
    super.key,
  });

  final int year;
  final int month;

  @override
  ConsumerState<DesktopPhotoPeriodPage> createState() =>
      _DesktopPhotoPeriodPageState();
}

class _DesktopPhotoPeriodPageState
    extends ConsumerState<DesktopPhotoPeriodPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(photoPeriodProvider.notifier).open(widget.year, widget.month);
      }
    });
  }

  @override
  void didUpdateWidget(covariant DesktopPhotoPeriodPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.year != widget.year || oldWidget.month != widget.month) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(photoPeriodProvider.notifier)
              .open(widget.year, widget.month);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(photoPeriodProvider);
    final photos = state.photos;
    final title = MaterialLocalizations.of(
      context,
    ).formatMonthYear(DateTime(widget.year, widget.month));

    return DesktopSliverPage(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DesktopLink(
                    label: l10n.desktopNavPhotos,
                    icon: DesktopIcons.left,
                    trailing: false,
                    onPressed: () => context.popOrGo(DesktopRoutes.photos),
                  ),
                ),
              ),
              DesktopPageHead(
                eyebrow: l10n.desktopNavPhotos,
                title: title,
                actions: [
                  DesktopButton(
                    label: l10n.coreRetry,
                    icon: DesktopIcons.retry,
                    variant: DesktopButtonVariant.ghost,
                    onPressed:
                        () => ref
                            .read(photoPeriodProvider.notifier)
                            .open(widget.year, widget.month),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (state.error != null && photos.isEmpty)
          SliverToBoxAdapter(
            child: DesktopErrorView(
              message: l10n.localizeStoredError(state.error!),
              onRetry:
                  () => ref
                      .read(photoPeriodProvider.notifier)
                      .open(widget.year, widget.month),
            ),
          )
        else if (state.isInitialLoading)
          const SliverToBoxAdapter(
            child: SizedBox(height: 220, child: Center(child: AppLoading())),
          )
        else if (photos.isEmpty)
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
              final columns = (constraints.crossAxisExtent / 210).floor().clamp(
                3,
                7,
              );
              return SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1,
                ),
                itemCount: photos.length,
                itemBuilder: (context, index) {
                  final photo = photos[index];
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: PhotoGridTile(
                      key: ValueKey(photo.id),
                      photo: photo,
                      enableHero: true,
                      onTap: () {
                        ref
                            .read(photoBrowseScopeProvider.notifier)
                            .set(
                              photos,
                              PhotoBrowseSource.timeline,
                              sourceKey: '${widget.year}-${widget.month}',
                            );
                        unawaited(context.push('/photos/${photo.id}'));
                      },
                    ),
                  );
                },
              );
            },
          ),
          if (state.error != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Center(
                  child: DesktopButton(
                    label:
                        '${l10n.localizeStoredError(state.error!)} · ${l10n.coreRetry}',
                    icon: DesktopIcons.retry,
                    variant: DesktopButtonVariant.soft,
                    onPressed:
                        () => ref.read(photoPeriodProvider.notifier).loadMore(),
                  ),
                ),
              ),
            )
          else if (state.hasMore || state.isLoadingMore)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Center(
                  child: DesktopButton(
                    label: l10n.photosLoadMore(
                      photos.length,
                      state.totalElements,
                    ),
                    variant: DesktopButtonVariant.soft,
                    busy: state.isLoadingMore,
                    onPressed:
                        state.isLoadingMore
                            ? null
                            : () =>
                                ref
                                    .read(photoPeriodProvider.notifier)
                                    .loadMore(),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// 桌面端影集「添加照片」多选页（对齐 `/photos/albums/:albumId/add`）。
class DesktopPhotoAlbumPickerPage extends ConsumerStatefulWidget {
  const DesktopPhotoAlbumPickerPage({required this.albumId, super.key});

  final String albumId;

  @override
  ConsumerState<DesktopPhotoAlbumPickerPage> createState() =>
      _DesktopPhotoAlbumPickerPageState();
}

class _DesktopPhotoAlbumPickerPageState
    extends ConsumerState<DesktopPhotoAlbumPickerPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(photoAlbumPickerProvider.notifier).open(widget.albumId);
      }
    });
  }

  @override
  void didUpdateWidget(covariant DesktopPhotoAlbumPickerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.albumId != widget.albumId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(photoAlbumPickerProvider.notifier).open(widget.albumId);
        }
      });
    }
  }

  Future<void> _submit() async {
    final current = ref.read(photoAlbumPickerProvider);
    if (current.selectedIds.isEmpty || current.isSubmitting) return;
    final selectedCount = current.selectedIds.length;
    final success = await ref.read(photoAlbumPickerProvider.notifier).submit();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (success) {
      showDesktopToast(
        context,
        l10n.photosPickerAddSuccess(selectedCount),
        icon: DesktopIcons.check,
      );
      context.popOrGo('/photos/albums/${widget.albumId}');
    } else {
      final error = ref.read(photoAlbumPickerProvider).error;
      showDesktopToast(
        context,
        error == null ? l10n.photosAddPhotos : l10n.localizeStoredError(error),
        kind: DesktopToastKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final state = ref.watch(photoAlbumPickerProvider);
    final notifier = ref.read(photoAlbumPickerProvider.notifier);
    final candidates = state.candidates;
    final selectedCount = state.selectedIds.length;

    return DesktopSliverPage(
      slivers: [
        DesktopStickySliver(
          child: DesktopPageHead(
            title: l10n.photosAddPhotos,
            countLabel: l10n.photosSelectedCount(selectedCount),
            leading: DesktopButton.iconOnly(
              icon: DesktopIcons.left,
              variant: DesktopButtonVariant.soft,
              subtle: true,
              topZone: true,
              tooltip: l10n.photosBack,
              onPressed:
                  () => context.popOrGo('/photos/albums/${widget.albumId}'),
            ),
            sticky: true,
            actions: [
              if (selectedCount > 0)
                DesktopButton(
                  label: l10n.coreCancel,
                  variant: DesktopButtonVariant.ghost,
                  topZone: true,
                  onPressed: notifier.clearSelection,
                ),
              DesktopButton(
                label: l10n.photosSelectAll,
                icon: DesktopIcons.check,
                variant: DesktopButtonVariant.soft,
                subtle: true,
                topZone: true,
                onPressed:
                    candidates.isEmpty ? null : notifier.selectAllCandidates,
              ),
              DesktopButton(
                label: l10n.photosDone,
                variant: DesktopButtonVariant.primary,
                topZone: true,
                busy: state.isSubmitting,
                onPressed:
                    selectedCount == 0 || state.isSubmitting
                        ? null
                        : () => unawaited(_submit()),
              ),
            ],
          ),
        ),
        if (state.error != null && candidates.isEmpty)
          SliverToBoxAdapter(
            child: DesktopErrorView(
              message: l10n.localizeStoredError(state.error!),
              onRetry: () => notifier.open(widget.albumId),
            ),
          )
        else if (state.isInitialLoading)
          const SliverToBoxAdapter(
            child: SizedBox(height: 220, child: Center(child: AppLoading())),
          )
        else if (state.isEmpty)
          SliverToBoxAdapter(
            child: DesktopEmpty(
              icon: DesktopIcons.image,
              message: l10n.photosPickerNoCandidates,
              large: true,
            ),
          )
        else ...[
          SliverLayoutBuilder(
            builder: (context, constraints) {
              final columns = (constraints.crossAxisExtent / 190).floor().clamp(
                3,
                8,
              );
              return SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1,
                ),
                itemCount: candidates.length,
                itemBuilder: (context, index) {
                  final photo = candidates[index];
                  final picked = state.selectedIds.contains(photo.id);
                  return GestureDetector(
                    onTap: () => notifier.toggle(photo.id),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: PhotoGridTile(
                            key: ValueKey(photo.id),
                            photo: photo,
                            onTap: () => notifier.toggle(photo.id),
                          ),
                        ),
                        if (picked)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: skin.accent,
                                    width: 2.5,
                                  ),
                                  color: skin.accent.withValues(alpha: 0.14),
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color:
                                  picked
                                      ? skin.accent
                                      : DesktopPalette.stageBlack.withValues(
                                        alpha: 0.55,
                                      ),
                              border: Border.all(
                                color:
                                    picked
                                        ? skin.accent
                                        : skin.onStage.withValues(alpha: 0.7),
                                width: 1.5,
                              ),
                            ),
                            child:
                                picked
                                    ? Icon(
                                      DesktopIcons.check,
                                      size: 13,
                                      color: skin.accentInk,
                                    )
                                    : null,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
          if (state.hasMore || state.isLoadingMore)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Center(
                  child: DesktopButton(
                    label: l10n.photosLoadMore(
                      candidates.length,
                      state.totalElements,
                    ),
                    variant: DesktopButtonVariant.soft,
                    busy: state.isLoadingMore,
                    onPressed: state.isLoadingMore ? null : notifier.loadMore,
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// 桌面端照片全窗编辑页（对齐 `/photos/:photoId/edit`，使用 DesktopSkin 配色与回退页）。
class DesktopPhotoEditorPage extends ConsumerWidget {
  const DesktopPhotoEditorPage({required this.photoId, super.key});

  final String photoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final photoAsync = ref.watch(photoDetailProvider(photoId));
    return photoAsync.when(
      data: (photo) {
        if (photo.isVideo || (!photo.hasCover && photo.sourceUrl == null)) {
          return _DesktopPhotoEditorFallback(
            photoId: photoId,
            child: DesktopEmpty(
              icon: DesktopIcons.image,
              message: l10n.photosEditSourceUnavailable,
              actionLabel: l10n.photosBackToPhotos,
              onAction: () => context.popOrGo('/photos/$photoId'),
              large: true,
            ),
          );
        }
        final editorScheme = (skin.isDark
                ? const ColorScheme.dark()
                : const ColorScheme.light())
            .copyWith(
              primary: skin.accent,
              onPrimary: skin.accentInk,
              surface: skin.panelSolid,
              onSurface: skin.text,
              surfaceContainerHighest: skin.raise2,
              onSurfaceVariant: skin.text2,
              outline: skin.line2,
            );
        final editorTheme = ThemeData(
          useMaterial3: true,
          colorScheme: editorScheme,
          scaffoldBackgroundColor: DesktopPalette.stageBlack,
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Scaffold(
            backgroundColor: DesktopPalette.stageBlack,
            body: ProImageEditor.network(
              photo.sourceUrl ?? photo.coverUrl!,
              configs: buildPhotoEditorConfigs(
                l10n,
                context.env,
                themeOverride: editorTheme,
              ),
              callbacks: ProImageEditorCallbacks(
                onImageEditingComplete: (bytes) async {
                  await _saveEditedImage(context, ref, bytes);
                },
                onCloseEditor: (_) => context.popOrGo('/photos/$photoId'),
              ),
            ),
          ),
        );
      },
      error:
          (error, _) => _DesktopPhotoEditorFallback(
            photoId: photoId,
            child: DesktopErrorView(
              message:
                  describeUserFacingError(error, l10n: l10n).displayMessage,
              onRetry: () => ref.invalidate(photoDetailProvider(photoId)),
              onBack: () => context.popOrGo('/photos/$photoId'),
            ),
          ),
      loading:
          () => const Scaffold(
            backgroundColor: DesktopPalette.stageBlack,
            body: Center(child: AppLoading()),
          ),
    );
  }

  Future<void> _saveEditedImage(
    BuildContext context,
    WidgetRef ref,
    Uint8List bytes,
  ) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final savingRoute = DialogRoute<void>(
      context: context,
      barrierDismissible: true,
      builder:
          (_) =>
              const PopScope(canPop: false, child: Center(child: AppLoading())),
    );
    unawaited(navigator.push(savingRoute));
    void dismissSavingOverlay() {
      if (savingRoute.isActive) {
        navigator.removeRoute(savingRoute);
      }
    }

    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .applyEditedImage(photoId, bytes);
      dismissSavingOverlay();
      if (!context.mounted) return;
      ref.invalidate(photoDetailProvider(photoId));
      showDesktopToast(context, l10n.photosEditSaved, icon: DesktopIcons.check);
    } on Object catch (error) {
      dismissSavingOverlay();
      if (context.mounted) {
        final detail =
            describeUserFacingError(error, l10n: l10n).displayMessage;
        showDesktopToast(
          context,
          '${l10n.photosSaveFailed}: $detail',
          kind: DesktopToastKind.error,
        );
      }
      rethrow;
    }
  }
}

class _DesktopPhotoEditorFallback extends StatelessWidget {
  const _DesktopPhotoEditorFallback({
    required this.photoId,
    required this.child,
  });

  final String photoId;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return DesktopSurfaceContext(
      onCardSurface: true,
      child: Scaffold(
        backgroundColor: skin.bg,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    DesktopLink(
                      label: l10n.photosBackToPhotos,
                      icon: DesktopIcons.left,
                      trailing: false,
                      onPressed: () => context.popOrGo('/photos/$photoId'),
                    ),
                  ],
                ),
              ),
              Expanded(child: Center(child: child)),
            ],
          ),
        ),
      ),
    );
  }
}
