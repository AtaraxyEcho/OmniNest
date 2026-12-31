import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/feature/photos_chrome_colors.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_view_meta.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_thumb_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/navigation/photo_transition_registry.dart';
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
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/widgets/mobile_sample_kit.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/files/media_import_ui.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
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
import 'package:omninest/features/photos/presentation/widgets/photo_album_picker_sheet.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_trash_view.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_hosted_chrome.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_common_widgets.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_timeline_view.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';

part 'photos_page_batch_actions.dart';
part 'photos_page_hosted_grid.dart';
part 'photos_page_view_content.dart';

/// `?tab=` 深链参数到分栏的映射；未知取值按「全部」。
FrameView photosFrameViewFromTab(String? tab) {
  return switch (tab?.trim().toLowerCase()) {
    'albums' => FrameView.albums,
    'places' || 'locations' => FrameView.locations,
    'favorites' => FrameView.favorites,
    'timeline' => FrameView.timeline,
    'trash' => FrameView.trash,
    _ => FrameView.grid,
  };
}

/// 移动托管路由入口：把 `?tab=` / `?location=` 深链参数交给页面。
///
/// 参数必须来自本条路由的 `state`：全局 routeInformationProvider 的值在
/// push 之后会被回写成上一条路由，读它等于永远读不到深链。
PhotosPage photosPageFromRoute(GoRouterState state) => PhotosPage(
  initialView: photosFrameViewFromTab(state.uri.queryParameters['tab']),
  initialLocationKey: state.uri.queryParameters['location'],
);

/// 照片中心托管主页：移动壳层提供导航，页面只保留模块头、视图页签与内容。
class PhotosPage extends ConsumerStatefulWidget {
  const PhotosPage({this.initialView, this.initialLocationKey, super.key});

  /// 深链请求的分栏（`?tab=`）；null 时按「全部」进入。
  final FrameView? initialView;

  /// 深链指定的地点（`?location=`）：进入地点页后直接展开该地点。
  final String? initialLocationKey;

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
      // 用户逐级回退：深链要求的分栏不再强制，否则回退后又被顶回去。
      _requestedView = null;
      controller.setFrameView(FrameView.grid);
      return;
    }
    if (photoState != null && photoState.searchQuery.isNotEmpty) {
      controller.setSearchQuery('');
      return;
    }
    _leavePhotos(context);
  }

  /// 页签点选与分页器落页：用户自己选了分栏，深链要求随之作废。
  void _selectView(FrameView view) {
    _requestedView = null;
    ref.read(photoCenterControllerProvider.notifier).setFrameView(view);
  }

  static const List<int> _phoneGridDensityOptions = <int>[3, 4, 2];
  static const List<int> _tabletPortraitGridDensityOptions = <int>[4, 5, 3];
  static const List<int> _tabletLandscapeGridDensityOptions = <int>[6, 8, 4];
  int? _hostedGridColumns;

  /// 深链或新挂载要求的目标分栏：达成一次或用户自己改选后置 null，不再强制。
  FrameView? _requestedView;
  bool _initialStateScheduled = false;
  bool _selectionResetApplied = false;

  /// 把目标分栏与「退出残留多选」套到控制器上。
  ///
  /// `setFrameView` 在控制器加载期是空操作，而首屏 `build()` 完成时会把
  /// 分栏重置回「全部」：因此不能在挂载首帧就套，必须等状态真有数据后再套。
  /// 目标一旦达成就停止校正，避免顶掉用户点选与页面自身的程序化改栏。
  void _scheduleInitialState(AsyncValue<PhotoCenterState> stateAsync) {
    final target = _requestedView;
    final current = stateAsync.asData?.value;
    if (current == null) {
      return;
    }
    if (target == null || current.frameView == target) {
      _requestedView = null;
    }
    final needsView = _requestedView != null;
    final needsSelectionReset =
        !_selectionResetApplied && current.isSelectionMode;
    if (!needsView && !needsSelectionReset) {
      _selectionResetApplied = true;
      return;
    }
    if (_initialStateScheduled) {
      return;
    }
    _initialStateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initialStateScheduled = false;
      if (!mounted) {
        return;
      }
      final controller = ref.read(photoCenterControllerProvider.notifier);
      final live = ref.read(photoCenterControllerProvider).asData?.value;
      if (live == null) {
        return;
      }
      final pending = _requestedView;
      if (pending != null && live.frameView != pending) {
        controller.setFrameView(pending);
      }
      _selectionResetApplied = true;
      if (live.isSelectionMode) {
        controller.toggleSelectionMode();
      }
    });
  }

  List<int> _gridDensityOptionsFor(Size size) {
    if (!ResponsiveBreakpoints.isTabletViewport(size)) {
      return _phoneGridDensityOptions;
    }
    return size.width < size.height
        ? _tabletPortraitGridDensityOptions
        : _tabletLandscapeGridDensityOptions;
  }

  int _resolveGridColumns(double width) {
    final options = _gridDensityOptionsFor(MediaQuery.sizeOf(context));
    final current = _hostedGridColumns;
    if (current != null && options.contains(current)) {
      return current;
    }
    return options.first;
  }

  void _cycleGridDensity(double width) {
    final options = _gridDensityOptionsFor(MediaQuery.sizeOf(context));
    final active = _resolveGridColumns(width);
    final currentIndex = options.indexOf(active);
    final nextIndex = (currentIndex + 1) % options.length;
    setState(() => _hostedGridColumns = options[nextIndex]);
  }

  VoidCallback? _routeListener;
  GoRouter? _router;
  DateTime _lastRefresh = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void didUpdateWidget(covariant PhotosPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 同一条路由被 `go` 改写查询参数时 State 复用：目标分栏要跟着新参数走。
    if (oldWidget.initialView != widget.initialView) {
      _requestedView = widget.initialView ?? FrameView.grid;
    }
  }

  @override
  void initState() {
    super.initState();
    // 样例模块页进入即定位第一栏（全部）：每次新挂载重置视图态，
    // 避免上次离开的分栏（时间线/影集…）在重进时残留；深链带 `?tab=` 时按它落栏。
    _requestedView = widget.initialView ?? FrameView.grid;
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
            // 返回列表页采用无破坏增量刷新（refreshForRealtime），避免将已翻页列表重置回第 0 页。
            ref
                .read(photoCenterControllerProvider.notifier)
                .refreshForRealtime();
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
    _scheduleInitialState(stateAsync);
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

  /// 托管布局：模块头、五段页签、可横滑视图内容与悬浮暗色磨砂多选底座。
  Widget _buildHostedLayout(AsyncValue<PhotoCenterState> stateAsync) {
    return stateAsync.when(
      data: (data) {
        final l10n = AppLocalizations.of(context);
        final screenWidth = MediaQuery.sizeOf(context).width;
        final safeBottom = MediaQuery.paddingOf(context).bottom;
        final gridColumns = _resolveGridColumns(screenWidth);
        Widget contentFor(FrameView view) => _FrameViewContent(
          state: data.copyWith(
            frameView: view,
            tab:
                view == FrameView.favorites ? PhotoTab.favorites : PhotoTab.all,
          ),
          compact: true,
          hostedGridColumns: gridColumns,
          onCycleGridDensity: () => _cycleGridDensity(screenWidth),
          initialLocationKey: widget.initialLocationKey,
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
        final locationsCount =
            data.frameView == FrameView.locations
                ? ref.watch(photoLocationGroupsProvider).asData?.value.length
                : null;
        final isZh = Localizations.localeOf(context).languageCode == 'zh';
        final headerSubtitle =
            data.frameView == FrameView.locations && locationsCount != null
                ? (isZh ? '$locationsCount 个地点' : '$locationsCount places')
                : l10n.photosModuleSubtitle(
                  data.photoTotalElements,
                  data.dashboard.totalAlbums,
                );
        final tabletEmbedded = MobileShellScope.isTabletEmbedded(context);
        if (tabletEmbedded) {
          final size = MediaQuery.sizeOf(context);
          final horizontalPad = TabletV2Tokens.gutterFor(size.width);
          final notifier = ref.read(photoCenterControllerProvider.notifier);
          final allVisibleSelected =
              data.visiblePhotos.isNotEmpty &&
              data.visiblePhotos.every(
                (p) => data.selectedPhotoIds.contains(p.id),
              );
          final tabletSubtitle =
              data.isSelectionMode
                  ? l10n.photosSelectedCount(data.selectedPhotoIds.length)
                  : headerSubtitle;
          final topbarHeight = TabletTopbar.estimatedHeight(
            context,
            hasSubtitle: tabletSubtitle.isNotEmpty,
          );
          const subheaderHeight = 48.0;
          final showGridInlineControls =
              data.frameView == FrameView.grid &&
              !data.isSelectionMode &&
              (data.visiblePhotos.isNotEmpty || data.photoTotalElements > 0);
          return MobilePageSurface(
            exposeBackdrop: true,
            child: Stack(
              fit: StackFit.expand,
              children: [
                TabletFloatingTopbarViewport(
                  horizontalPadding: horizontalPad,
                  scrollResetKey: data.frameView,
                  pinnedSubheaderHeight: subheaderHeight,
                  pinnedSubheader: _PhotosViewTabBar(
                    activeView: data.frameView,
                    onSelectView: _selectView,
                    compactVerticalPad: true,
                    horizontalPaddingOverride: 0.0,
                    trailing:
                        showGridInlineControls
                            ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _ToolbarPillButton(
                                  icon: Icons.grid_view_rounded,
                                  label: '$gridColumns',
                                  onPressed:
                                      () => _cycleGridDensity(screenWidth),
                                ),
                                const SizedBox(width: 8),
                                _ToolbarPillButton(
                                  label: l10n.photosSelectPhotos,
                                  onPressed:
                                      () => notifier.toggleSelectionMode(),
                                ),
                              ],
                            )
                            : null,
                  ),
                  topbar: TabletTopbar(
                    title: l10n.modulePhotosTitle,
                    subtitle: tabletSubtitle,
                    searchPlaceholder: l10n.searchTitle,
                    onSearchTap:
                        data.isSelectionMode
                            ? null
                            : () => context.push('/search?scope=photos'),
                    actions: [
                      if (!data.isSelectionMode)
                        const _PhotosImportAction()
                      else ...[
                        if (data.selectedPhotoIds.isNotEmpty)
                          TabletTopbarActionButton(
                            tooltip: l10n.photosTag,
                            materialIcon: Icons.label_outline,
                            onTap:
                                () => unawaited(
                                  _openPhotoBatchTagDialog(context, ref),
                                ),
                          ),
                        TabletTopbarActionButton(
                          tooltip:
                              allVisibleSelected
                                  ? l10n.photosDeselectAll
                                  : l10n.photosSelectAll,
                          materialIcon:
                              allVisibleSelected
                                  ? Icons.deselect_rounded
                                  : Icons.check_rounded,
                          onTap: () => notifier.toggleSelectAllVisible(),
                        ),
                        TabletTopbarActionButton(
                          tooltip: l10n.photosDone,
                          materialIcon: Icons.close_rounded,
                          active: true,
                          onTap: () => notifier.toggleSelectionMode(),
                        ),
                      ],
                    ],
                  ),
                  child: NestedScrollView(
                    headerSliverBuilder:
                        (context, _) => [
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: topbarHeight + subheaderHeight + 14.0,
                            ),
                          ),
                        ],
                    body:
                        _PhotosViewTabBar.viewsFor(
                              context,
                            ).contains(data.frameView)
                            ? MobileSegmentPager<FrameView>(
                              sections: _PhotosViewTabBar.viewsFor(context),
                              current: data.frameView,
                              onChanged: _selectView,
                              pageBuilder: (context, view) => contentFor(view),
                            )
                            : contentFor(data.frameView),
                  ),
                ),
                if (data.isSelectionMode)
                  Positioned(
                    left: 28,
                    right: 28,
                    bottom: 16 + safeBottom,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: _buildAnimatedBatchBar(data),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }
        return MobilePageSurface(
          exposeBackdrop: true,
          backdropOpacity: 0.92,
          child: MobileOverlayScaffold(
            title: l10n.modulePhotosTitle,
            subtitle: headerSubtitle,
            // 头部返回钮 = 直接离开模块回媒体库；逐级回退只留给系统返回。
            onBack: () => _leavePhotos(context),
            actions: [if (!data.isSelectionMode) const _PhotosImportAction()],
            scrollResetKey: data.frameView,
            bodyBuilder:
                (context, topInset) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: topInset),
                    _PhotosViewTabBar(
                      activeView: data.frameView,
                      onSelectView: _selectView,
                    ),
                    Expanded(
                      child:
                          _PhotosViewTabBar.hostedViews.contains(data.frameView)
                              ? MobileSegmentPager<FrameView>(
                                sections: _PhotosViewTabBar.hostedViews,
                                current: data.frameView,
                                onChanged: _selectView,
                                pageBuilder:
                                    (context, view) => contentFor(view),
                              )
                              : contentFor(data.frameView),
                    ),
                  ],
                ),
            bottomOverlay:
                data.isSelectionMode
                    ? Builder(
                      builder: (overlayContext) {
                        final isTablet = ResponsiveBreakpoints.isTabletViewport(
                          MediaQuery.sizeOf(overlayContext),
                        );
                        return Positioned(
                          left: isTablet ? 28 : 14,
                          right: isTablet ? 28 : 14,
                          bottom: 12 + safeBottom,
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: isTablet ? 560 : 460,
                              ),
                              child: _buildAnimatedBatchBar(data),
                            ),
                          ),
                        );
                      },
                    )
                    : null,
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
    final hosted = MobileShellScope.isHosted(context);
    final tabletEmbedded = MobileShellScope.isTabletEmbedded(context);
    final compact = ResponsiveBreakpoints.isCompact(
      MediaQuery.sizeOf(context).width,
    );
    // 平板 v2 顶栏动作钮统一 42×42（对齐 TabletTopbarActionButton）；手机维持 48×48。
    final dimension =
        tabletEmbedded ? 42.0 : (hosted ? 48.0 : (compact ? 44.0 : 36.0));
    return SizedBox(
      width: dimension,
      height: dimension,
      child: MediaImportButton(
        subsystemDirectory: 'Photos',
        enableCamera: true,
        acceptedExtensions: const <String>[
          'jpg',
          'jpeg',
          'png',
          'gif',
          'webp',
          'heic',
          'heif',
          'avif',
          'bmp',
          'tif',
          'tiff',
          'dng',
          'arw',
          'cr2',
          'cr3',
          'nef',
          'raf',
          'orf',
          'rw2',
          'mp4',
          'mov',
          'm4v',
          'avi',
          'webm',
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
        onExistingFilesPicked: ({
          required fileNodeIds,
          required spaceType,
          required matchMetadata,
        }) async {
          final tasks = await ref
              .read(fileBrowserControllerProvider.notifier)
              .requestMediaImports(
                fileNodeIds: fileNodeIds,
                mediaType: 'PHOTO',
              );
          if (!context.mounted) return null;
          final controller = ref.read(photoCenterControllerProvider.notifier);
          final visible = await controller.refreshAfterImport(
            expectedFileIds: fileNodeIds,
            taskIds: tasks.map((task) => task.taskId),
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
        buttonBuilder:
            MobileShellScope.isHosted(context)
                ? (btnContext, {required onPressed, required busy}) =>
                    MobileShellScope.isTabletEmbedded(btnContext)
                        ? TabletTopbarActionButton(
                          tooltip: AppLocalizations.of(btnContext).filesImport,
                          icon: OmniIcons.plus,
                          onTap: onPressed ?? () {},
                        )
                        : MobileGlassIconButton(
                          tooltip: AppLocalizations.of(btnContext).filesImport,
                          vector: OmniIcons.plus,
                          onPressed: onPressed ?? () {},
                        )
                : null,
      ),
    );
  }
}

/// 托管态视图页签行：图库、影集、收藏、时间线、地点与回收站。
class _PhotosViewTabBar extends StatelessWidget {
  const _PhotosViewTabBar({
    required this.activeView,
    required this.onSelectView,
    this.trailing,
    this.compactVerticalPad = false,
    this.horizontalPaddingOverride,
  });

  final FrameView activeView;
  final ValueChanged<FrameView> onSelectView;
  final Widget? trailing;
  final bool compactVerticalPad;
  final double? horizontalPaddingOverride;

  /// 托管移动页签对齐原型五段：
  /// - 手机：`All / Albums / Places / Favorites / Trash`；
  /// - 平板 v2：`All / Favorites / Albums / Places / Trash`。
  static const List<FrameView> hostedViews = [
    FrameView.grid,
    FrameView.albums,
    FrameView.locations,
    FrameView.favorites,
    FrameView.trash,
  ];

  static const List<FrameView> tabletV2Views = [
    FrameView.grid,
    FrameView.albums,
    FrameView.locations,
    FrameView.favorites,
    FrameView.trash,
  ];

  static List<FrameView> viewsFor(BuildContext context) {
    return ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context))
        ? tabletV2Views
        : hostedViews;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final views = viewsFor(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
    final horizontalPad =
        horizontalPaddingOverride ??
        (isTablet ? TabletV2Tokens.gutterFor(size.width) : 20.0);
    final tabs = MobileSegmentedControl<FrameView>(
      values: views,
      selected: views.contains(activeView) ? activeView : views.first,
      labelBuilder: (view) => frameViewLabel(l10n, view),
      onSelected: onSelectView,
      // 原型使用 max-content + 66dp 最小段宽；窄屏不足时保留横向滚动，
      // 不压缩文字与段间比例。
      shrinkToFit: false,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPad,
        compactVerticalPad ? 0 : (isTablet ? 0 : 8),
        horizontalPad,
        compactVerticalPad ? 0 : (isTablet ? 16 : 14),
      ),
      child:
          trailing != null
              ? Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Align(alignment: Alignment.bottomLeft, child: tabs),
                  ),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: trailing!,
                  ),
                ],
              )
              : Align(alignment: Alignment.bottomLeft, child: tabs),
    );
  }
}
