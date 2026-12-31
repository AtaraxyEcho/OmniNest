import 'package:omninest/features/music/presentation/deck/music_deck_transition.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/widgets/desktop_chrome_only.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/theme/feature/music_colors.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/brand_logo.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_segment_pager.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/font_scale_control.dart';
import 'package:omninest/core/widgets/workstation_portal_link.dart';
import 'package:omninest/features/notifications/notification_ui.dart';
import 'package:omninest/core/widgets/user_avatar_menu.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_deck_search_controller.dart';
import 'package:omninest/features/music/application/music_deck_source_selection_controller.dart';
import 'package:omninest/features/music/application/music_platform_library_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_content.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_layout.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_mini_player.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_models.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_navigation.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_queue_sheet.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_search.dart';
import 'package:omninest/features/music/presentation/widgets/music_platform_login.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_overlay.dart';
import 'package:omninest/features/music/presentation/player/music_playback_settings_dialog.dart';

import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/features/files/media_import_ui.dart'
    show MediaImportButton, MediaImportCompletionState;
import 'package:omninest/features/files/application/media_import_service.dart'
    show MediaImportBatchResult;
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/music/application/music_scan_job_controller.dart';
import 'package:omninest/features/music/application/music_selection_controller.dart';
import 'package:omninest/features/video/application/media_import_task_waiter.dart';

/// 自适应 Music Deck 主界面。
class MusicDeckShell extends ConsumerStatefulWidget {
  const MusicDeckShell({super.key});

  @override
  ConsumerState<MusicDeckShell> createState() => _MusicDeckShellState();
}

class _MusicDeckShellState extends ConsumerState<MusicDeckShell> {
  /// 播放岛玻璃与中内容列之间的呼吸间隙，避免两块玻璃的 1px 描边相贴。
  static const double _islandGap = 12;

  /// 中内容列与搜索浮层的底距：控制岛高度加呼吸间隙
  /// （高度取自 MusicDeckMiniPlayer.barHeight，单一事实来源）。
  /// 左右两张侧卡不使用该底距，与播放岛共用窗口底部的同一条基线。
  static const double _playerOverlayInset =
      MusicDeckMiniPlayer.barHeight + _islandGap;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode(debugLabel: 'Music Deck 搜索');
  VoidCallback? _triggerHostedImport;
  Timer? _searchDismissTimer;
  MusicDeckSection _section = MusicDeckSection.home;
  MusicDeckLibraryView _libraryView = MusicDeckLibraryView.tracks;
  MusicDeckCollectionSelection? _collection;
  bool _searchFocused = false;
  bool _immersivePlayerVisible = false;

  @override
  void dispose() {
    _searchDismissTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 甲板树只用到「已启用且已连接」的平台状态：按 `statuses` 切片订阅，
    // 账号未变时歌单/曲目发布不再重建整棵树。派生放在 build 内做，因为
    // `select` 以 `==` 比较，每次派生的新列表都会被判为变化。
    final platformStatuses = ref.watch(
      musicPlatformLibraryProvider.select(
        (async) =>
            async.asData?.value.statuses ?? const <MusicPlatformStatus>[],
      ),
    );
    final platform = musicConnectedPlatformStatuses(platformStatuses);
    final sources = ref.watch(musicDeckSourceSelectionProvider);
    final width = MediaQuery.sizeOf(context).width;
    final compact = MobileShellScope.isHosted(context) || width < 760;
    return AnimatedSwitcher(
      duration: MotionToken.reduced(context, MotionToken.pageSwitch),
      reverseDuration: MotionToken.reduced(
        context,
        const Duration(milliseconds: 200),
      ),
      switchInCurve: MotionToken.curve,
      switchOutCurve: MotionToken.curveIn,
      layoutBuilder:
          (currentChild, previousChildren) => excludeExitingSemanticsStack(
            currentChild,
            previousChildren,
            fit: StackFit.expand,
          ),
      transitionBuilder: musicDeckImmersiveTransition,
      child:
          _immersivePlayerVisible
              ? MusicImmersiveOverlay(
                key: const ValueKey<String>('music-player-detail'),
                onClose: () => setState(() => _immersivePlayerVisible = false),
              )
              // 语义容器：阻断子树语义向页面根合并。此前禁用态的播放按钮
              // 语义沿无边界祖先链一路合并到语义树根，整页被标记为
              // [disabled] 按钮，屏幕阅读器完全不可用。
              : Semantics(
                container: true,
                explicitChildNodes: true,
                child: Focus(
                  key: const ValueKey<String>('music-deck-system'),
                  autofocus: true,
                  onKeyEvent: _handleKeyEvent,
                  child: BlockSemantics(
                    // Music 模块整页遮盖下层路由（门户）：把被遮盖内容的
                    // 语义整体排除，避免其数百节点随每次语义更新重新序列
                    // 化，触发 Windows 辅助功能桥 "will not be in the tree"
                    // 的更新失败。
                    child: PopScope(
                      // 多选态与歌单/专辑/艺人详情均是页内层：侧滑先收多选态，再收详情，最后离开音乐模块。
                      canPop:
                          _collection == null &&
                          !ref.watch(
                            musicSelectionControllerProvider.select(
                              (s) => s.selectionMode,
                            ),
                          ),
                      onPopInvokedWithResult: (didPop, result) {
                        if (didPop) return;
                        final sel = ref.read(musicSelectionControllerProvider);
                        if (sel.selectionMode) {
                          ref
                              .read(musicSelectionControllerProvider.notifier)
                              .exitSelectionMode();
                          return;
                        }
                        _closeCollection();
                      },
                      child: Scaffold(
                        backgroundColor: Colors.transparent,
                        body:
                            compact
                                ? _buildMobile(context, platform, sources)
                                : _buildDesktop(context, platform, sources),
                      ),
                    ),
                  ),
                ),
              ),
    );
  }

  Widget _buildDesktop(
    BuildContext context,
    List<MusicPlatformStatus> platform,
    Set<MusicPlatform> sources,
  ) {
    final width = MediaQuery.sizeOf(context).width;
    final layout = MusicDeckDesktopLayout.resolve(width);
    final user = ref.watch(authSessionProvider).value?.user;
    // 本地管理扫描按 ownerUserId 过滤，成员可维护自己的曲库
    final canManage = user?.permissions.contains('media:write') ?? false;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          layout.horizontalPadding,
          16,
          layout.horizontalPadding,
          16,
        ),
        child: Stack(
          key: const ValueKey<String>('music-deck-desktop-layout'),
          children: [
            Column(
              children: [
                _buildDesktopTopBar(
                  context,
                  searchMaxWidth: layout.searchMaxWidth,
                  sources: sources,
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Row(
                    children: [
                      // 侧卡与播放岛同底线：不设底距，卡片下探到窗口底部基线。
                      MusicDeckNavigation(
                        selected: _section,
                        compact: layout.compactNavigation,
                        canManage: canManage,
                        connectedPlatformCount: platform.length,
                        onSelected: _selectSection,
                        onManageAccounts: _openAccounts,
                      ),
                      const SizedBox(width: MusicDeckDesktopLayout.cardGap),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(
                            bottom: _playerOverlayInset,
                          ),
                          child: MusicDeckContent(
                            section: _section,
                            libraryView: _libraryView,
                            sources: sources,
                            collection: _collection,
                            onSectionChanged: _selectSection,
                            onLibraryViewChanged:
                                (view) => setState(() => _libraryView = view),
                            onOpenCollection: _openCollection,
                            onCloseCollection: _closeCollection,
                          ),
                        ),
                      ),
                      if (layout.showWidePanel) ...[
                        const SizedBox(width: MusicDeckDesktopLayout.cardGap),
                        SizedBox(
                          width: layout.widePanelWidth,
                          child: _WideNowPanel(platform: platform),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            Positioned(
              left: layout.navigationWidth + 14,
              right: layout.trailingPanelSpace,
              top: 54,
              // 矮视口下搜索结果尾部会滑入底部播放条下方：约束底边
              // 止于播放条顶线，列表内部自行滚动。
              bottom: _playerOverlayInset,
              child: IgnorePointer(
                ignoring: !_searchFocused,
                child: AnimatedOpacity(
                  opacity: _searchFocused ? 1 : 0,
                  duration: const Duration(milliseconds: 150),
                  // 透明度归零会整棵摘掉搜索结果的语义子树，重新聚焦时再整棵
                  // 加回：Windows 辅助功能桥会在仍持有旧节点 id 时更新失败
                  // （"will not be in the tree and is not the new root"）。
                  // 交互本身由外层 IgnorePointer 屏蔽，读屏可以继续停留在树上。
                  alwaysIncludeSemantics: true,
                  child: MusicDeckSearchOverlay(onDismiss: _closeSearch),
                ),
              ),
            ),
            // 播放岛取中内容列的整条水平带：与两张侧卡各留 cardGap，
            // 底边与侧卡落在同一条基线上；仅在超宽屏按上限收束居中。
            Positioned(
              left: layout.navigationWidth + MusicDeckDesktopLayout.cardGap,
              right: layout.trailingPanelSpace,
              bottom: 0,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: layout.playerMaxWidth),
                  child: MusicDeckMiniPlayer(
                    compact: false,
                    onOpenQueue: () => showMusicDeckQueue(context),
                    onOpenPlayer: _openImmersivePlayer,
                    onOpenImmersive: _openImmersivePlayer,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopTopBar(
    BuildContext context, {
    required double searchMaxWidth,
    required Set<MusicPlatform> sources,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.musicColors;
    void backToPortal() => context.go(modulePortalLinkTarget(context));
    return SizedBox(
      height: AppControlTokens.fieldHeight,
      child: Row(
        children: [
          DesktopChromeOnly(child: WorkstationPortalLink(onTap: backToPortal)),
          const SizedBox(width: 12),
          // 三端统一品牌入口：桌面顶栏以 logo 领起，与 Portal 顶栏同语言。
          DesktopChromeOnly(child: const BrandLogo(size: 22, radius: 6)),
          const SizedBox(width: 8),
          Text(
            'OmniNest',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: AppTypography.titleMedium,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: searchMaxWidth),
              child: MusicDeckSearchField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                sources: sources,
                onChanged: _updateSearch,
                onFocusChanged: _setSearchFocused,
              ),
            ),
          ),
          const SizedBox(width: 10),
          _SourceFilterButton(
            sources: sources,
            availableSources: _availableSources(),
            onToggle: _toggleSource,
          ),
          const Spacer(),
          _TopAction(
            tooltip: l10n.portalLocalBackdropTitle,
            icon: Icons.wallpaper_rounded,
            onPressed: _openBackdropSettings,
          ),
          _TopAction(
            tooltip: l10n.musicDeckManageAccounts,
            icon: Icons.cloud_sync_outlined,
            onPressed: _openAccounts,
          ),
          DesktopChromeOnly(
            child: FontScaleControl(size: 20, color: colors.onSurface),
          ),
          DesktopChromeOnly(
            child: NotificationIcon(size: 20, color: colors.onSurface),
          ),
          const SizedBox(width: 8),
          DesktopChromeOnly(child: const UserAvatarMenu()),
        ],
      ),
    );
  }

  Widget _buildMobile(
    BuildContext context,
    List<MusicPlatformStatus> platform,
    Set<MusicPlatform> sources,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = context.musicColors;
    final hosted = MobileShellScope.isHosted(context);
    final center = ref.watch(musicCenterControllerProvider).asData?.value;
    if (hosted) {
      final headerTitle = switch (_collection) {
        LocalMusicDeckCollection(:final playlist) => playlist.name,
        OnlineMusicDeckCollection(:final playlist) => playlist.name,
        DailyRecommendationMusicDeckCollection() =>
          l10n.musicDailyRecommendationTitle,
        AlbumMusicDeckCollection(:final album) => album.title,
        ArtistMusicDeckCollection(:final artist) => artist.name,
        OnlineAlbumMusicDeckCollection(:final title) => title,
        OnlineArtistMusicDeckCollection(:final name) => name,
        null => l10n.moduleMusicTitle,
      };
      final headerSubtitle = switch (_collection) {
        LocalMusicDeckCollection(:final playlist) => l10n.musicDeckTrackCount(
          playlist.trackCount,
        ),
        OnlineMusicDeckCollection(:final playlist) => l10n.musicDeckTrackCount(
          playlist.trackCount ?? 0,
        ),
        DailyRecommendationMusicDeckCollection(:final recommendation) => l10n
            .musicDeckTrackCount(recommendation.tracks.length),
        AlbumMusicDeckCollection(:final album) => l10n.musicDeckTrackCount(
          album.trackCount,
        ),
        ArtistMusicDeckCollection(:final artist) => l10n.musicDeckTrackCount(
          artist.trackCount,
        ),
        OnlineAlbumMusicDeckCollection(:final tracks) => l10n
            .musicDeckTrackCount(tracks.length),
        OnlineArtistMusicDeckCollection(:final tracks) => l10n
            .musicDeckTrackCount(tracks.length),
        null => l10n.musicModuleSubtitle(
          center == null
              ? 0
              : (center.dashboard.trackCount > center.tracks.length
                  ? center.dashboard.trackCount
                  : center.tracks.length),
          center == null
              ? 0
              : (center.dashboard.albumCount > center.albums.length
                  ? center.dashboard.albumCount
                  : center.albums.length),
        ),
      };
      final viewportSize = MediaQuery.sizeOf(context);
      final isTablet = ResponsiveBreakpoints.isTabletViewport(viewportSize);
      final tabletEmbedded = MobileShellScope.isTabletEmbedded(context);
      final headerHorizontalPad =
          isTablet
              ? (((viewportSize.width - 1320.0) / 2.0).clamp(
                    0.0,
                    double.infinity,
                  ) +
                  36.0)
              : 14.0;
      if (tabletEmbedded) {
        final gutter = TabletV2Tokens.gutterFor(
          MediaQuery.sizeOf(context).width,
        );
        final topbarHeight = TabletTopbar.estimatedHeight(
          context,
          hasSubtitle: headerSubtitle.isNotEmpty,
        );
        const subheaderHeight = 46.0;
        final hasPinnedTabs = _collection == null;
        return MobilePageSurface(
          exposeBackdrop: true,
          child: TabletFloatingTopbarViewport(
            horizontalPadding: gutter,
            scrollResetKey: _collection,
            pinnedSubheaderHeight: hasPinnedTabs ? subheaderHeight : 0.0,
            pinnedSubheader:
                hasPinnedTabs
                    ? MusicDeckMobileNavigation(
                      selected: _section,
                      onSelected: _selectSection,
                    )
                    : null,
            topbar: TabletTopbar(
              title: headerTitle,
              subtitle: headerSubtitle,
              onBack: _collection != null ? _closeCollection : null,
              searchPlaceholder: l10n.musicSearchTitle,
              onSearchTap: () => context.push('/search?scope=music'),
              actions: [
                _MusicImportGlassButton(
                  onRegisterTrigger:
                      (trigger) => _triggerHostedImport = trigger,
                ),
                TabletTopbarActionButton(
                  tooltip: l10n.musicDeckSources,
                  icon: OmniIcons.cloud,
                  active: platform.isNotEmpty,
                  onTap: () => unawaited(_openHostedMoreSheet(context)),
                ),
                TabletTopbarActionButton(
                  tooltip: l10n.musicPlaybackSettings,
                  icon: OmniIcons.sliders,
                  onTap: () {
                    unawaited(
                      showMusicPlaybackSettingsDialog(
                        context,
                        ref,
                        onManageSources:
                            () => unawaited(_openHostedMoreSheet(context)),
                      ),
                    );
                  },
                ),
              ],
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: NestedScrollView(
                // 切入或退出歌单/专辑详情时重置滚动容器，避免沿用首页滚动偏移导致 14F.3 头卡顶撞悬浮顶栏。
                key: ValueKey<Object?>(_collection ?? 'music-tablet-root'),
                headerSliverBuilder:
                    (context, _) => [
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height:
                              topbarHeight +
                              (hasPinnedTabs ? subheaderHeight + 14.0 : 12.0),
                        ),
                      ),
                    ],
                body:
                    _collection != null
                        ? MusicDeckContent(
                          section: _section,
                          libraryView: _libraryView,
                          sources: sources,
                          collection: _collection,
                          onSectionChanged: _selectSection,
                          onLibraryViewChanged:
                              (view) => setState(() => _libraryView = view),
                          onOpenCollection: _openCollection,
                          onCloseCollection: _closeCollection,
                        )
                        : MobileSegmentPager<MusicDeckSection>(
                          sections: MusicDeckMobileNavigation.mobileSections,
                          current: _section,
                          onChanged: _selectSection,
                          pageBuilder:
                              (context, section) => MusicDeckContent(
                                section: section,
                                libraryView: _libraryView,
                                sources: sources,
                                collection: null,
                                onSectionChanged: _selectSection,
                                onLibraryViewChanged:
                                    (view) =>
                                        setState(() => _libraryView = view),
                                onOpenCollection: _openCollection,
                                onCloseCollection: _closeCollection,
                              ),
                        ),
              ),
            ),
          ),
        );
      }
      return MobilePageSurface(
        exposeBackdrop: true,
        backdropOpacity: 0.92,
        child: MobileOverlayScaffold(
          title: headerTitle,
          subtitle: headerSubtitle,
          headerHorizontalPadding: headerHorizontalPad,
          scrollResetKey: (_section, _collection),
          onBack: () {
            if (_collection != null) {
              _closeCollection();
              return;
            }
            final navigator = Navigator.of(context);
            if (navigator.canPop()) {
              navigator.pop();
            } else {
              context.go('/library');
            }
          },
          actions: [
            _MusicImportGlassButton(
              onRegisterTrigger: (trigger) => _triggerHostedImport = trigger,
            ),
            MobileGlassIconButton(
              tooltip: l10n.musicPlaybackSettings,
              vector: OmniIcons.sliders,
              onPressed: () {
                unawaited(
                  showMusicPlaybackSettingsDialog(
                    context,
                    ref,
                    onManageSources:
                        () => unawaited(_openHostedMoreSheet(context)),
                  ),
                );
              },
            ),
          ],
          bodyBuilder:
              (context, topInset) => Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  // 对齐原型 tablet.css:154-155：平板音乐主区放宽至 1320px，顶栏毛玻璃通栏铺满。
                  constraints: BoxConstraints(maxWidth: isTablet ? 1320 : 650),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isTablet ? 36 : 20,
                    ),
                    child: NestedScrollView(
                      headerSliverBuilder:
                          (context, _) => [
                            SliverToBoxAdapter(
                              child: SizedBox(height: topInset),
                            ),
                            if (_collection == null)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: MusicDeckMobileNavigation(
                                      selected: _section,
                                      onSelected: _selectSection,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                      body:
                          _collection != null
                              ? MusicDeckContent(
                                section: _section,
                                libraryView: _libraryView,
                                sources: sources,
                                collection: _collection,
                                onSectionChanged: _selectSection,
                                onLibraryViewChanged:
                                    (view) =>
                                        setState(() => _libraryView = view),
                                onOpenCollection: _openCollection,
                                onCloseCollection: _closeCollection,
                              )
                              : MobileSegmentPager<MusicDeckSection>(
                                sections:
                                    MusicDeckMobileNavigation.mobileSections,
                                current: _section,
                                onChanged: _selectSection,
                                pageBuilder:
                                    (context, section) => MusicDeckContent(
                                      section: section,
                                      libraryView: _libraryView,
                                      sources: sources,
                                      collection: null,
                                      onSectionChanged: _selectSection,
                                      onLibraryViewChanged:
                                          (view) => setState(
                                            () => _libraryView = view,
                                          ),
                                      onOpenCollection: _openCollection,
                                      onCloseCollection: _closeCollection,
                                    ),
                              ),
                    ),
                  ),
                ),
              ),
        ),
      );
    }
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        children: [
          SizedBox(
            height: 44,
            child: Row(
              children: [
                DesktopChromeOnly(
                  child: WorkstationPortalLink(
                    onTap: () => context.go(modulePortalLinkTarget(context)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _section.label(l10n),
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: AppTypography.titleLarge,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.musicSearch,
                  onPressed: _openMobileSearch,
                  icon: const Icon(Icons.search_rounded),
                ),
                IconButton(
                  tooltip: l10n.musicDeckManageAccounts,
                  onPressed: _openAccounts,
                  icon: Badge(
                    isLabelVisible: platform.isNotEmpty,
                    child: const Icon(Icons.manage_accounts_rounded),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: MusicDeckMobileNavigation(
              selected: _section,
              onSelected: _selectSection,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: MobileSegmentPager<MusicDeckSection>(
              sections: MusicDeckMobileNavigation.mobileSections,
              current: _section,
              onChanged: _selectSection,
              pageBuilder:
                  (context, section) => MusicDeckContent(
                    section: section,
                    libraryView: _libraryView,
                    sources: sources,
                    collection: section == _section ? _collection : null,
                    onSectionChanged: _selectSection,
                    onLibraryViewChanged:
                        (view) => setState(() => _libraryView = view),
                    onOpenCollection: _openCollection,
                    onCloseCollection: _closeCollection,
                  ),
            ),
          ),
          MusicDeckMiniPlayer(
            compact: true,
            onOpenQueue: () => showMusicDeckQueue(context),
            onOpenPlayer: _openImmersivePlayer,
          ),
          const SizedBox(height: 7),
        ],
      ),
    );
    return SafeArea(child: content);
  }

  List<MusicPlatform> _availableSources() {
    final statuses =
        ref
            .watch(musicPlatformLibraryProvider)
            .asData
            ?.value
            .connectedStatuses ??
        const <MusicPlatformStatus>[];
    return <MusicPlatform>[
      MusicPlatform.local,
      for (final status in statuses)
        if (MusicPlatform.tryFromApiValue(status.platform) case final p?) p,
    ];
  }

  void _selectSection(MusicDeckSection section) {
    setState(() {
      _section = section;
      _collection = null;
    });
  }

  void _toggleSource(MusicPlatform source) {
    ref.read(musicDeckSourceSelectionProvider.notifier).toggle(source);
    _updateSearch(_searchController.text);
  }

  Future<void> _openCollection(MusicDeckCollectionSelection selection) async {
    setState(() => _collection = selection);
    switch (selection) {
      case LocalMusicDeckCollection(:final playlist):
        await ref
            .read(musicCenterControllerProvider.notifier)
            .openPlaylist(playlist);
      case OnlineMusicDeckCollection(:final playlist):
        await ref
            .read(musicPlatformLibraryProvider.notifier)
            .loadPlaylistTracks(playlist, forceRefresh: true);
      case DailyRecommendationMusicDeckCollection():
        break;
      case AlbumMusicDeckCollection(:final album):
        await ref.read(musicCenterControllerProvider.notifier).openAlbum(album);
      case ArtistMusicDeckCollection(:final artist):
        await ref
            .read(musicCenterControllerProvider.notifier)
            .openArtist(artist);
      case OnlineAlbumMusicDeckCollection() ||
          OnlineArtistMusicDeckCollection():
        break;
    }
  }

  void _closeCollection() {
    final selection = _collection;
    setState(() => _collection = null);
    switch (selection) {
      case LocalMusicDeckCollection():
        ref.read(musicCenterControllerProvider.notifier).closePlaylist();
      case AlbumMusicDeckCollection():
        ref.read(musicCenterControllerProvider.notifier).closeAlbum();
      case ArtistMusicDeckCollection():
        ref.read(musicCenterControllerProvider.notifier).closeArtist();
      case OnlineMusicDeckCollection() ||
          DailyRecommendationMusicDeckCollection() ||
          OnlineAlbumMusicDeckCollection() ||
          OnlineArtistMusicDeckCollection() ||
          null:
        break;
    }
  }

  void _updateSearch(String query) {
    final sources = ref.read(musicDeckSourceSelectionProvider);
    ref.read(musicDeckSearchProvider.notifier).updateQuery(query, sources);
    if (query.trim().length >= 2 && !_searchFocused) {
      setState(() => _searchFocused = true);
    }
  }

  void _setSearchFocused(bool focused) {
    _searchDismissTimer?.cancel();
    if (focused) {
      setState(() => _searchFocused = true);
      return;
    }
    _searchDismissTimer = Timer(const Duration(milliseconds: 160), () {
      if (mounted && !_searchFocusNode.hasFocus) {
        setState(() => _searchFocused = false);
      }
    });
  }

  void _closeSearch() {
    _searchController.clear();
    _searchFocusNode.unfocus();
    ref.read(musicDeckSearchProvider.notifier).clear();
    setState(() => _searchFocused = false);
  }

  Future<void> _openAccounts() async {
    await PlatformLoginSheet.show(context);
    if (!mounted) {
      return;
    }
    // 关闭面板同样走完整刷新链（资料 + 曲库失效），覆盖断开平台等
    // 未走 QR 确认路径的账号变更。
    final musicController = ref.read(musicCenterControllerProvider.notifier);
    unawaited(musicController.refreshAfterPlatformChange());
  }

  Future<void> _openHostedMoreSheet(BuildContext context) {
    final env = context.env;
    return showMobileModalSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: env.modalScrim,
      builder: (sheetContext) {
        return MobileSheetSemantics(
          child: _HostedMusicMoreSheet(
            onToggleSource: _toggleSource,
            onImport: () {
              Navigator.of(sheetContext).pop();
              // 延迟到抽屉退场后由常驻顶栏的 MediaImportButton 触发导入，避免组件卸载导致静默中止。
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _triggerHostedImport?.call();
                }
              });
            },
            onOpenScan: () {
              Navigator.of(sheetContext).pop();
              unawaited(context.push('/music/scan'));
            },
            onOpenAccounts: () {
              Navigator.of(sheetContext).pop();
              unawaited(_openAccounts());
            },
          ),
        );
      },
    );
  }

  Future<void> _openBackdropSettings() {
    if (MobileShellScope.isHosted(context) ||
        MediaQuery.sizeOf(context).width < 760) {
      return context.push('/profile?section=backdrop');
    }
    return showAppBackdropSettings(context);
  }

  Future<void> _openMobileSearch() {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => const MusicDeckMobileSearchPage(),
      ),
    );
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    if (_immersivePlayerVisible) {
      setState(() => _immersivePlayerVisible = false);
      return KeyEventResult.handled;
    }
    if (_searchFocused) {
      _closeSearch();
      return KeyEventResult.handled;
    }
    if (_collection != null) {
      _closeCollection();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _openImmersivePlayer() {
    if (MobileShellScope.isHosted(context)) {
      context.push('/music/now-playing');
      return;
    }
    if (_immersivePlayerVisible) {
      return;
    }
    setState(() => _immersivePlayerVisible = true);
  }
}

class _SourceFilterButton extends StatelessWidget {
  const _SourceFilterButton({
    required this.sources,
    required this.availableSources,
    required this.onToggle,
  });

  final Set<MusicPlatform> sources;
  final List<MusicPlatform> availableSources;
  final ValueChanged<MusicPlatform> onToggle;

  @override
  Widget build(BuildContext context) {
    return MusicDeckGlass(
      opacity: 0.2,
      blur: 12,
      child: PopupMenuButton<MusicPlatform>(
        tooltip: AppLocalizations.of(context).musicDeckSources,
        onSelected: onToggle,
        itemBuilder:
            (context) => availableSources
                .map(
                  (source) => CheckedPopupMenuItem<MusicPlatform>(
                    value: source,
                    checked: sources.contains(source),
                    child: MusicDeckSourceBadge(platform: source),
                  ),
                )
                .toList(growable: false),
        child: SizedBox(
          height: 42,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.tune_rounded, size: 18),
                const SizedBox(width: 7),
                Text(
                  AppLocalizations.of(context).musicDeckSources,
                  style: const TextStyle(fontSize: AppTypography.bodySmall),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopAction extends StatelessWidget {
  const _TopAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, color: context.musicColors.onSurface, size: 19),
    );
  }
}

/// 样例 Music 页头右端的 + 导入钮：沿用统一媒体导入流程，导入完成后
/// 先触发曲库扫描再刷新音乐中心，外观与其余 48px 玻璃圆钮一致。
class _MusicImportGlassButton extends ConsumerWidget {
  const _MusicImportGlassButton({this.onRegisterTrigger});

  final ValueChanged<VoidCallback?>? onRegisterTrigger;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return MediaImportButton(
      subsystemDirectory: 'Music',
      allowSharedSpace: true,
      acceptedExtensions: const [
        'mp3',
        'flac',
        'aac',
        'm4a',
        'ogg',
        'opus',
        'wav',
        'wma',
        'ape',
        'aiff',
        'aif',
        'alac',
      ],
      onImportComplete: () async {
        await ref.read(musicScanJobControllerProvider.notifier).startScan();
        if (context.mounted) {
          await ref.read(musicCenterControllerProvider.notifier).refresh();
        }
      },
      onImportCompleteWithOptions:
          (result, {required matchMetadata}) =>
              _completeMobileMusicImport(context, ref, result),
      onExistingFilesPicked:
          ({
            required fileNodeIds,
            required spaceType,
            required matchMetadata,
          }) => _importExistingMusicFiles(context, ref, fileNodeIds),
      buttonBuilder: (buttonContext, {required onPressed, required busy}) {
        onRegisterTrigger?.call(busy ? null : onPressed);
        if (MobileShellScope.isTabletEmbedded(buttonContext)) {
          return TabletTopbarActionButton(
            tooltip: l10n.filesImport,
            icon: OmniIcons.plus,
            onTap: busy ? () {} : () => onPressed?.call(),
          );
        }
        return MobileGlassIconButton(
          tooltip: l10n.filesImport,
          vector: OmniIcons.plus,
          iconSize: 20,
          onPressed: busy ? () {} : () => onPressed?.call(),
        );
      },
    );
  }
}

class _WideNowPanel extends ConsumerWidget {
  const _WideNowPanel({required this.platform});

  final List<MusicPlatformStatus> platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.musicColors;
    final center = ref.watch(musicCenterControllerProvider).asData?.value;
    final track = center?.activeTrack;
    final statuses = platform;
    return MusicDeckGlass(
      opacity: 0.16,
      blur: 10,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context).musicDeckNowPlaying,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: AppTypography.bodyLarge,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          AspectRatio(
            aspectRatio: 1,
            child: MusicDeckArtwork(
              title: track?.title ?? '',
              imageUrl: track?.coverUrl,
            ),
          ),
          const SizedBox(height: 13),
          Text(
            track?.title ?? AppLocalizations.of(context).musicNotPlaying,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: AppTypography.bodyLarge,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            track?.artistName ??
                AppLocalizations.of(context).musicDeckSelectTrack,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: AppTypography.labelSmall,
            ),
          ),
          const Spacer(),
          Text(
            AppLocalizations.of(context).musicDeckConnectedSources,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              const MusicDeckSourceBadge(platform: MusicPlatform.local),
              for (final status in statuses)
                MusicDeckSourceBadge(
                  platform: MusicPlatform.fromApiValue(status.platform),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 托管态音乐主页顶栏「更多」底部抽屉：补齐本地导入、扫库、平台账号管理与音源筛选。
class _HostedMusicMoreSheet extends ConsumerWidget {
  const _HostedMusicMoreSheet({
    required this.onToggleSource,
    required this.onImport,
    required this.onOpenScan,
    required this.onOpenAccounts,
  });

  final ValueChanged<MusicPlatform> onToggleSource;
  final VoidCallback onImport;
  final VoidCallback onOpenScan;
  final VoidCallback onOpenAccounts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final statuses =
        ref
            .watch(musicPlatformLibraryProvider)
            .asData
            ?.value
            .connectedStatuses ??
        const <MusicPlatformStatus>[];
    final availableSources = <MusicPlatform>[
      MusicPlatform.local,
      for (final status in statuses)
        MusicPlatform.fromApiValue(status.platform),
    ];
    final selectedSources = ref.watch(musicDeckSourceSelectionProvider);
    final isTablet = isMobileTabletModal(context);
    return Align(
      alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: ClipRRect(
          borderRadius: mobileSheetBorderRadius(context),
          child: Material(
            color: env.sheetSolid,
            child: SafeArea(
              top: false,
              bottom: !isTablet,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const MobileSheetDragHandle(topMargin: 10, bottomMargin: 0),
                    MobileSheetTitleBar(
                      eyebrow: l10n.moduleMusicTitle,
                      title: l10n.musicDeckSources,
                      padding: EdgeInsets.fromLTRB(
                        20,
                        isTablet ? 16 : 12,
                        14,
                        8,
                      ),
                      onClose: () => Navigator.of(context).pop(),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final source in availableSources)
                            FilterChip(
                              selected: selectedSources.contains(source),
                              showCheckmark: true,
                              checkmarkColor: env.accentInk,
                              backgroundColor: env.surfaceRaised,
                              selectedColor: env.accent.withValues(alpha: 0.18),
                              side: BorderSide(
                                color:
                                    selectedSources.contains(source)
                                        ? env.accentInk
                                        : env.line12,
                              ),
                              label: Text(
                                musicDeckSourceLabel(l10n, source),
                                style: TextStyle(
                                  color:
                                      selectedSources.contains(source)
                                          ? env.accentInk
                                          : env.ink,
                                  fontSize: AppTypography.labelSmall,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onSelected: (_) => onToggleSource(source),
                            ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: env.line10),
                    ListTile(
                      leading: OmniIcon(
                        icon: OmniIcons.upload,
                        size: 20,
                        color: env.ink,
                      ),
                      title: Text(
                        l10n.filesImport,
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodyMedium,
                        ),
                      ),
                      onTap: onImport,
                    ),
                    ListTile(
                      leading: OmniIcon(
                        icon: OmniIcons.refresh,
                        size: 20,
                        color: env.ink,
                      ),
                      title: Text(
                        l10n.musicStartScan,
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodyMedium,
                        ),
                      ),
                      subtitle: Text(
                        l10n.musicDeckLocalManagement,
                        style: TextStyle(
                          color: env.inkMuted,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                      onTap: onOpenScan,
                    ),
                    ListTile(
                      leading: Badge(
                        isLabelVisible: statuses.isNotEmpty,
                        child: OmniIcon(
                          icon: OmniIcons.cloud,
                          size: 20,
                          color: env.ink,
                        ),
                      ),
                      title: Text(
                        l10n.musicDeckManageAccounts,
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodyMedium,
                        ),
                      ),
                      onTap: onOpenAccounts,
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<MediaImportCompletionState?> _importExistingMusicFiles(
  BuildContext context,
  WidgetRef ref,
  List<String> fileNodeIds,
) async {
  final tasks = await ref
      .read(fileBrowserControllerProvider.notifier)
      .requestMediaImports(fileNodeIds: fileNodeIds, mediaType: 'MUSIC');
  if (!context.mounted) return null;
  final taskWaiter = ref.read(mediaImportTaskWaiterProvider);
  for (final task in tasks) {
    await taskWaiter.waitForTerminal(task.taskId);
    if (!context.mounted) return null;
  }
  if (!context.mounted) return null;
  await ref.read(musicCenterControllerProvider.notifier).refresh();
  if (!context.mounted) return null;
  return MediaImportCompletionState.completed;
}

Future<MediaImportCompletionState?> _completeMobileMusicImport(
  BuildContext context,
  WidgetRef ref,
  MediaImportBatchResult result,
) async {
  final waiter = ref.read(mediaImportTaskWaiterProvider);
  for (final imported in result.imported) {
    final taskId = imported.mediaAutoImportTaskId;
    if (taskId == null || taskId.isEmpty) continue;
    await waiter.waitForTerminal(taskId);
    if (!context.mounted) return null;
  }
  if (!context.mounted) return null;
  await ref.read(musicScanJobControllerProvider.notifier).startScan();
  if (!context.mounted) return null;
  await ref.read(musicCenterControllerProvider.notifier).refresh();
  if (!context.mounted) return null;
  return MediaImportCompletionState.completed;
}
