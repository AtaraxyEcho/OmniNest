import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_view_meta.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/feature/photos_colors.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/errors/user_facing_error_l10n.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/file_purge_confirmation.dart';
import 'package:omninest/core/widgets/mobile_segment_pager.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_sample_kit.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/files/media_import_ui.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/domain/photo_album.dart';
import 'package:omninest/features/photos/domain/photo_timeline.dart';
import 'package:omninest/features/photos/presentation/widgets/batch_progress_dialog.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_albums_view.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_locations_view.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_masonry_grid.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_palette.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_tags_view.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_dialogs.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_trash_view.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_hosted_chrome.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_common_widgets.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_timeline_view.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';

part 'photos_page_batch_actions.dart';
part 'photos_page_view_content.dart';

/// 照片中心托管主页：移动壳层提供导航，页面只保留模块头、视图页签与内容。
class PhotosPage extends ConsumerStatefulWidget {
  const PhotosPage({super.key});

  @override
  ConsumerState<PhotosPage> createState() => _PhotosPageState();
}

class _PhotosPageState extends ConsumerState<PhotosPage> {
  /// 离开照片模块：优先返回上一路由（Library/Home 推入栈），直达链接
  /// 作为栈底时回到媒体库空间。必须用 Navigator.pop 直弹：页面被
  /// PopScope(canPop: false) 拦截，maybePop 会反复回落到本回调形成
  /// 同步无限递归（真机表现为无响应后退出）。
  void _leavePhotos(BuildContext context) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go('/library');
    }
  }

  /// hosted 模块页返回：多选 → 回首栏（全部）→ 清搜索 → 离开模块；
  /// 头部返回钮与系统返回共用同一入口。
  void _handleHostedBack(BuildContext context) {
    final photoState = ref.read(photoCenterControllerProvider).asData?.value;
    final controller = ref.read(photoCenterControllerProvider.notifier);
    if (photoState?.isSelectionMode == true) {
      controller.toggleSelectionMode();
      return;
    }
    if (photoState != null && photoState.frameView != FrameView.grid) {
      controller.setFrameView(FrameView.grid);
      return;
    }
    if (photoState != null && photoState.searchQuery.isNotEmpty) {
      controller.setSearchQuery('');
      return;
    }
    _leavePhotos(context);
  }

  static const List<int> _gridDensityOptions = <int>[3, 4, 5];
  int _hostedGridColumns = 3;
  bool _hostedViewResetApplied = false;

  void _cycleGridDensity() {
    final currentIndex = _gridDensityOptions.indexOf(_hostedGridColumns);
    final nextIndex = (currentIndex + 1) % _gridDensityOptions.length;
    setState(() => _hostedGridColumns = _gridDensityOptions[nextIndex]);
  }

  VoidCallback? _routeListener;
  GoRouter? _router;
  DateTime _lastRefresh = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 样例模块页进入即定位第一栏（全部）：每次新挂载重置视图态，
    // 避免上次离开的分栏（时间线/影集…）在重进时残留。
    if (_hostedViewResetApplied) {
      return;
    }
    _hostedViewResetApplied = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final controller = ref.read(photoCenterControllerProvider.notifier);
      final current = ref.read(photoCenterControllerProvider).asData?.value;
      if (current == null) {
        return;
      }
      if (current.frameView != FrameView.grid) {
        controller.setFrameView(FrameView.grid);
      }
      if (current.isSelectionMode) {
        controller.toggleSelectionMode();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = GoRouter.of(context);
      _router = router;
      void listener() {
        final path = router.routeInformationProvider.value.uri.path;
        if (path == '/photos' && mounted) {
          final now = DateTime.now();
          if (now.difference(_lastRefresh).inMilliseconds > 500) {
            _lastRefresh = now;
            ref.read(photoCenterControllerProvider.notifier).refresh();
          }
        }
      }

      _routeListener = listener;
      router.routeInformationProvider.addListener(listener);
    });
  }

  @override
  void dispose() {
    if (_routeListener != null && _router != null) {
      _router!.routeInformationProvider.removeListener(_routeListener!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(photoCenterControllerProvider);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _handleHostedBack(context);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ColoredBox(
          color: Colors.transparent,
          child: _buildHostedLayout(stateAsync),
        ),
      ),
    );
  }

  /// 托管布局：模块头、六段页签、可横滑视图内容与批量操作条。
  Widget _buildHostedLayout(AsyncValue<PhotoCenterState> stateAsync) {
    return stateAsync.when(
      data: (data) {
        final notifier = ref.read(photoCenterControllerProvider.notifier);
        final l10n = AppLocalizations.of(context);
        Widget contentFor(FrameView view) => _FrameViewContent(
          state: data.copyWith(frameView: view),
          compact: true,
          hostedGridColumns: _hostedGridColumns,
          onCycleGridDensity: _cycleGridDensity,
          onOpenPhoto: (photo) => context.push('/photos/${photo.id}'),
          onOpenAlbum: (album) => context.push('/photos/albums/${album.id}'),
          onDeleteAlbum: (album) => _confirmDeleteAlbum(context, album),
          onCreateAlbum: () => _showCreateAlbumDialog(context),
          onToggleFavorite:
              ref.watch(userCapabilitiesProvider).canManageOwnActivity
                  ? (photo) => unawaited(_toggleFavorite(photo))
                  : null,
          onRestoreFromTrash: (photo) => unawaited(_restoreFromTrash(photo)),
          onDeleteForeverFromTrash:
              (photo) => unawaited(_purgeFromTrash(photo)),
          onEmptyTrash: () => unawaited(_purgeTrashWithFeedback()),
        );
        return MobilePageSurface(
          exposeBackdrop: true,
          backdropOpacity: 0.92,
          child: Column(
            children: [
              MobileModuleHeader(
                title: l10n.modulePhotosTitle,
                // 副标题读服务端总数：只列首屏 50 张时用已加载长度计数，
                // 超过首屏就永远停在 50。
                subtitle: l10n.photosModuleSubtitle(
                  data.photoTotalElements,
                  data.dashboard.totalAlbums,
                ),
                // 头部返回钮 = 直接离开模块回媒体库；逐级回退（多选→
                // 图库→清搜索）只留给系统返回，见 PopScope 分支。
                onBack: () => _leavePhotos(context),
                actions: [
                  if (!data.isSelectionMode &&
                      MediaQuery.sizeOf(context).width >= 260)
                    MobileGlassIconButton(
                      tooltip: l10n.photosFrameNavTags,
                      icon:
                          data.frameView == FrameView.tags
                              ? Icons.sell_rounded
                              : Icons.sell_outlined,
                      onPressed:
                          () => notifier.setFrameView(
                            data.frameView == FrameView.tags
                                ? FrameView.grid
                                : FrameView.tags,
                          ),
                    ),
                  if (!data.isSelectionMode) const _PhotosImportAction(),
                  MobileGlassIconButton(
                    tooltip: l10n.photosSearchHint,
                    icon: Icons.search_rounded,
                    // 搜索统一进全局覆盖层并预选相册档：相册档走服务端
                    // 关键词，覆盖面比页内条更广。
                    onPressed:
                        () => unawaited(context.push('/search?scope=photo')),
                  ),
                ],
              ),
              if (!data.isSelectionMode)
                _PhotosViewTabBar(
                  activeView: data.frameView,
                  onSelectView: notifier.setFrameView,
                ),
              Expanded(
                // Tags 只保留在桌面/非托管：视图不在托管六段次序里时没有邻位
                // 内容可画，分页会把它画成首段，所以这种视图不横滑——与旧检测器
                // adjacentSection 返回 null 的口径一致。
                child:
                    _PhotosViewTabBar.hostedViews.contains(data.frameView)
                        ? MobileSegmentPager<FrameView>(
                          sections: _PhotosViewTabBar.hostedViews,
                          current: data.frameView,
                          // 选择模式下页签行已隐藏，多选进行中一次误划就悄悄换掉
                          // 视图，用户无从察觉换到了哪。关掉横滑只换分页物理：
                          // 页内纵向滚动与滚动位置都不受影响，退出后跟手立刻回来。
                          interactionEnabled: !data.isSelectionMode,
                          onChanged: notifier.setFrameView,
                          pageBuilder: (context, view) => contentFor(view),
                        )
                        : contentFor(data.frameView),
              ),
              if (data.isSelectionMode && data.selectedPhotoIds.isNotEmpty)
                _buildAnimatedBatchBar(data),
            ],
          ),
        );
      },
      error:
          (error, stackTrace) => AppErrorView(
            message: AppLocalizations.of(
              context,
            ).localizeUserFacing(describeUserFacingError(error)),
            onRetry: () => ref.invalidate(photoCenterControllerProvider),
          ),
      loading: () => const AppLoading(),
    );
  }

  /// 从回收站恢复照片。
  Future<void> _restoreFromTrash(PhotoItem photo) async {
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .restorePhotoFromTrash(photo.id);
      if (!mounted) return;
      showOmniFeedback(
        context,
        AppLocalizations.of(context).photosTrashRestored,
        severity: OmniFeedbackSeverity.success,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        AppLocalizations.of(
          context,
        ).localizeUserFacing(describeUserFacingError(error)),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 永久删除回收站中的照片。
  Future<void> _purgeFromTrash(PhotoItem photo) async {
    try {
      final deleted = await confirmAndRunFilePurge(
        context,
        resourceName: photo.title,
        action: (cascade) async {
          await ref
              .read(photoCenterControllerProvider.notifier)
              .purgePhotoFromTrash(photo.id, cascade: cascade);
        },
      );
      if (!deleted || !mounted) return;
      showOmniFeedback(context, AppLocalizations.of(context).photosTrashPurged);
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        AppLocalizations.of(
          context,
        ).localizeUserFacing(describeUserFacingError(error)),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 清空回收站。
  Future<void> _purgeTrashWithFeedback() async {
    try {
      await ref.read(photoCenterControllerProvider.notifier).purgeTrash();
      if (!mounted) return;
      showOmniFeedback(context, AppLocalizations.of(context).photosTrashPurged);
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        AppLocalizations.of(
          context,
        ).localizeUserFacing(describeUserFacingError(error)),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 卡片心形切换收藏；失败时给出用户可读提示。
  Future<void> _toggleFavorite(PhotoItem photo) async {
    final wasFavorite = photo.favorite;
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .toggleFavorite(photo.id, currentFavorite: photo.favorite);
      if (!mounted) return;
      showOmniFeedback(
        context,
        wasFavorite
            ? AppLocalizations.of(context).favoriteRemoved
            : AppLocalizations.of(context).favoriteAdded,
        severity: OmniFeedbackSeverity.success,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        AppLocalizations.of(
          context,
        ).localizeUserFacing(describeUserFacingError(error)),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 多选操作条入场：自底部滑入并渐显。
  Widget _buildAnimatedBatchBar(PhotoCenterState state) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration:
          MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder:
          (context, t, child) => Transform.translate(
            offset: Offset(0, t * 72),
            child: Opacity(
              opacity: 1 - t,
              alwaysIncludeSemantics: true,
              child: child,
            ),
          ),
      child: _BatchActionBar(state: state, ref: ref),
    );
  }

  Future<void> _confirmDeleteAlbum(
    BuildContext context,
    PhotoAlbum album,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showFrameConfirmDialog(
      context,
      title: l10n.photosDeleteAlbumTitle,
      body: l10n.photosDeleteAlbumConfirm(album.name),
      confirmLabel: l10n.photosDelete,
      destructive: true,
    );
    if (confirmed && context.mounted) {
      try {
        await ref
            .read(photoCenterControllerProvider.notifier)
            .deleteAlbum(album.id);
        if (context.mounted) {
          showOmniFeedback(
            context,
            AppLocalizations.of(context).photosDeletedAlbum(album.name),
            severity: OmniFeedbackSeverity.success,
          );
        }
      } on Exception catch (error) {
        if (context.mounted) {
          showOmniFeedback(
            context,
            AppLocalizations.of(
              context,
            ).localizeUserFacing(describeUserFacingError(error)),
            severity: OmniFeedbackSeverity.error,
          );
        }
      }
    }
  }

  Future<void> _showCreateAlbumDialog(BuildContext context) async {
    final created = await showFrameNewAlbumDialog(context);
    if (created == null || !context.mounted) return;
    final (name, description) = created;
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .createAlbum(name: name, description: description);
      if (context.mounted) {
        // 先清掉在播提示再弹出：同名相册连续创建时两条同文案 SnackBar
        // 并存会触发 SnackBar Hero tag 重复断言。
        showOmniFeedback(
          context,
          AppLocalizations.of(context).photosAlbumCreated(name),
          severity: OmniFeedbackSeverity.success,
        );
      }
    } on Exception catch (error) {
      if (context.mounted) {
        showOmniFeedback(
          context,
          AppLocalizations.of(
            context,
          ).localizeUserFacing(describeUserFacingError(error)),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }
}

/// 托管照片页导入入口：紧凑触控使用 44px 命中区，宽屏保持图标按钮。
class _PhotosImportAction extends ConsumerWidget {
  const _PhotosImportAction();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = ResponsiveBreakpoints.isCompact(
      MediaQuery.sizeOf(context).width,
    );
    return SizedBox(
      width: compact ? 44 : 36,
      height: compact ? 44 : 36,
      child: MediaImportButton(
        subsystemDirectory: 'Photos',
        enableCamera: true,
        acceptedExtensions: const <String>[
          'jpg',
          'jpeg',
          'png',
          'gif',
          'heic',
          'heif',
          'bmp',
          'tif',
          'tiff',
        ],
        unsupportedExtensions: const <String>[],
        onImportComplete: () {},
        onImportCompleteWithResult: (result) async {
          if (!context.mounted) return null;
          final controller = ref.read(photoCenterControllerProvider.notifier);
          final visible = await controller.refreshAfterImport(
            expectedFileIds: result.imported.map((file) => file.fileNodeId),
            taskIds:
                result.imported
                    .map((file) => file.mediaAutoImportTaskId)
                    .whereType<String>(),
          );
          if (!context.mounted) return null;
          final failure = controller.lastImportNotice;
          if (!visible && failure != null) {
            showOmniFeedback(
              context,
              photoImportNoticeText(AppLocalizations.of(context), failure),
            );
            return MediaImportCompletionState.failed;
          }
          return visible
              ? MediaImportCompletionState.completed
              : MediaImportCompletionState.processing;
        },
        allowSharedSpace: false,
        reuseExistingFiles: true,
        style: ImportButtonStyle.iconButton,
        color: context.frameColors.muted,
      ),
    );
  }
}

/// 托管态视图页签行：图库、影集、收藏、时间线、地点与回收站。
class _PhotosViewTabBar extends StatelessWidget {
  const _PhotosViewTabBar({
    required this.activeView,
    required this.onSelectView,
  });

  final FrameView activeView;
  final ValueChanged<FrameView> onSelectView;

  /// 托管移动页签对齐样例六段（Library/Albums/Favorites/Timeline/Places/
  /// Trash）；Tags 仅桌面保留。
  static const List<FrameView> hostedViews = [
    FrameView.grid,
    FrameView.albums,
    FrameView.favorites,
    FrameView.timeline,
    FrameView.locations,
    FrameView.trash,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
        child: MobileSegmentedControl<FrameView>(
          values: hostedViews,
          selected:
              hostedViews.contains(activeView) ? activeView : hostedViews.first,
          labelBuilder: (view) => frameViewLabel(l10n, view),
          onSelected: onSelectView,
          // 样例六段在 390 宽放不下，按等分档让全部视图保持可见。
          shrinkToFit: true,
        ),
      ),
    );
  }
}
