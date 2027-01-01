import 'dart:async';
import 'dart:ui' as ui show ImageFilter;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/module_entry_refresh_listener.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/files_colors.dart';
import 'package:omninest/app/theme/mobile_env_theme.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/errors/user_facing_error_l10n.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/utils/download_url_opener.dart';
import 'package:omninest/core/utils/file_saver.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/hosted_touch_canvas.dart';
import 'package:omninest/core/widgets/mobile_sample_kit.dart';
import 'package:omninest/core/widgets/mobile_action_sheet.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_sliding_segment_row.dart';
import 'package:omninest/core/widgets/mobile_status_kit.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/space_selector_sheet.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/domain/file_operation.dart';
import 'package:omninest/features/files/domain/file_preview_target.dart';
import 'package:omninest/features/files/presentation/pages/external_file_preview_page.dart';
import 'package:omninest/features/files/presentation/pages/file_preview_page.dart';
import 'package:omninest/features/files/presentation/theme/files_workstation_theme.dart';
import 'package:omninest/features/files/presentation/widgets/external_storage_account_dialog.dart';
import 'package:omninest/features/files/presentation/widgets/file_drop_upload_surface.dart';
import 'package:omninest/features/files/presentation/widgets/file_env_glyph.dart';
import 'package:omninest/features/files/presentation/widgets/file_inspector_panel.dart';
import 'package:omninest/features/files/presentation/widgets/file_list.dart';
import 'package:omninest/features/files/presentation/widgets/file_node_actions.dart';
import 'package:omninest/features/files/presentation/widgets/file_thumbnail.dart';
import 'package:omninest/features/files/presentation/widgets/files_dialog.dart';
import 'package:omninest/features/files/presentation/widgets/files_table_view.dart';
import 'package:omninest/features/files/presentation/widgets/files_toolbar_control.dart';
import 'package:omninest/features/files/presentation/widgets/shared_folder_browser.dart';
import 'package:omninest/features/files/presentation/widgets/share_link_sheet.dart';
import 'package:omninest/platform/file_pick.dart';
import 'package:url_launcher/url_launcher.dart';

part 'file_browser_page_workspace.dart';
part 'file_browser_page_upload.dart';
part 'file_browser_page_batch.dart';
part 'file_browser_page_folder_picker.dart';
part 'file_browser_page_dialogs.dart';
part 'file_browser_page_mobile_actions.dart';
part 'file_browser_page_mobile_home.dart';
part 'file_mobile_folder_view.dart';
part 'file_mobile_section_views.dart';
part 'file_browser_page_storage_stats.dart';
part 'file_browser_page_mobile_tools.dart';
part 'file_browser_tablet_v2_workbench.dart';

class FileBrowserPage extends ConsumerStatefulWidget {
  const FileBrowserPage({
    super.key,
    this.initialSection,
    this.initialOAuthStatus,
  });

  final FileManagerSection? initialSection;

  /// 外部存储 OAuth 回调状态（success/error）；只消费一次。
  final String? initialOAuthStatus;

  @override
  ConsumerState<FileBrowserPage> createState() => _FileBrowserPageState();
}

class _FileBrowserPageState extends ConsumerState<FileBrowserPage> {
  /// 已处理过的深链分区：同一分区不再重复进入，否则用户从子页返回模块首页后
  /// 会被 build 再次弹回子页（「退不出去」）。widget.initialSection 变化时复位。
  FileManagerSection? _handledInitialSection;

  @override
  void initState() {
    super.initState();
    scheduleFileOAuthStatusFeedback(
      context: context,
      ref: ref,
      status: widget.initialOAuthStatus,
    );
  }

  /// 深链进来的那一帧：state 还没换成目标分区，先按子页渲染，
  /// 否则顶栏与底部 tab 会在家页面闪一帧再收起。回首页时清除。
  bool _deepLinkedSubpage = false;
  final List<FileManagerSection> _sectionHistory = [];
  FileManagerSection? _lastSection;

  /// 移动首页态：true 时显示位置/分区卡首页。状态源是
  /// [FileBrowserState.mobileSubpage]——壳层要据此收起顶栏与底部 tab，
  /// 留在 Widget 里壳层就读不到。
  bool get _mobileHomeOpen =>
      ref.read(fileBrowserControllerProvider).asData?.value.mobileSubpage !=
      true;

  void _onSectionChanged(FileManagerSection section) {
    if (_lastSection != null && _lastSection != section) {
      _sectionHistory.add(_lastSection!);
    }
    _lastSection = section;
    ref.read(fileBrowserControllerProvider.notifier).loadSection(section);
  }

  void _onBack() {
    // 托管窄屏：先逐级回目录，再回模块首页，最后才走 section 历史栈 → 门户。
    final current = ref.read(fileBrowserControllerProvider).asData?.value;
    // 目录层级只在「全部文件」里成立：切到最近/收藏/共享时 breadcrumbs
    // 不会清空，拿它回退会把用户强切回全部文件（进不去也退不出的观感）。
    // 根是空列表不是根节点：一级目录 = length 1，必须一并处理，否则一级目录下
    // 返回会直接离站，再按一次就是分支首路由的 bubble → 引擎退出应用。
    // 多选是最内一层，先于目录与页面层级：一次侧滑只退出多选，
    // 不把「清选中」和「离开子页」压在同一次手势里。
    if (current != null && current.hasSelection) {
      ref.read(fileBrowserControllerProvider.notifier).clearSelection();
      return;
    }
    if (current != null &&
        current.section == FileManagerSection.sharedSpace &&
        current.sharedSpaceBreadcrumbs.isNotEmpty) {
      final crumbs = current.sharedSpaceBreadcrumbs;
      if (crumbs.length > 1) {
        unawaited(
          ref
              .read(fileBrowserControllerProvider.notifier)
              .goToSharedSpaceBreadcrumb(crumbs.length - 2),
        );
      } else {
        unawaited(
          ref
              .read(fileBrowserControllerProvider.notifier)
              .goToSharedSpaceRoot(),
        );
      }
      return;
    }
    if (current != null &&
        current.section == FileManagerSection.allFiles &&
        current.breadcrumbs.isNotEmpty) {
      final crumbs = current.breadcrumbs;
      if (crumbs.length > 1) {
        unawaited(
          ref
              .read(fileBrowserControllerProvider.notifier)
              .goToBreadcrumb(crumbs.length - 2),
        );
      } else {
        unawaited(ref.read(fileBrowserControllerProvider.notifier).goToRoot());
      }
      return;
    }
    if (current != null &&
        current.section == FileManagerSection.externalStorage &&
        current.externalBrowseAccountId != null) {
      final accountId = current.externalBrowseAccountId!;
      final browsePath = current.externalBrowsePath ?? '/';
      final segments = browsePath
          .split('/')
          .where((segment) => segment.isNotEmpty)
          .toList(growable: false);
      final controller = ref.read(fileBrowserControllerProvider.notifier);
      if (segments.isNotEmpty) {
        final parentPath =
            segments.length <= 1
                ? '/'
                : '/${segments.take(segments.length - 1).join('/')}';
        unawaited(controller.browseExternalSubdirectory(accountId, parentPath));
      } else {
        controller.closeExternalBrowse();
      }
      return;
    }
    if (!_mobileHomeOpen) {
      // 回到首页即回到导航根：清空分区历史栈，首页态的返回直接离站，
      // 否则历史栈残留会让返回做一次不可见的分区回退（返回键失灵观感）。
      _sectionHistory.clear();
      final controller = ref.read(fileBrowserControllerProvider.notifier);
      controller.setMobileSubpage(false);
      _deepLinkedSubpage = false;
      // 存储统计、外部存储等仅在子页展示的分区退出时必须切回首页内联根分区，
      // 否则首页内联列表落空且工具栏隐藏新建/上传按钮。
      if (current != null && !_isMobileHomeInlineSection(current.section)) {
        final fallback =
            current.spaceType == 'SHARED'
                ? FileManagerSection.sharedSpace
                : FileManagerSection.allFiles;
        _lastSection = fallback;
        unawaited(controller.loadSection(fallback));
      }
      return;
    }
    if (_sectionHistory.isNotEmpty) {
      final prev = _sectionHistory.removeLast();
      _lastSection = prev;
      ref.read(fileBrowserControllerProvider.notifier).loadSection(prev);
    } else {
      context.go('/portal');
    }
  }

  /// 首页支持直接内联渲染的分区集合；其余仅子页分区退出时需回落到当前空间根。
  bool _isMobileHomeInlineSection(FileManagerSection section) {
    return switch (section) {
      FileManagerSection.allFiles ||
      FileManagerSection.sharedSpace ||
      FileManagerSection.recent ||
      FileManagerSection.favorites ||
      FileManagerSection.myShares ||
      FileManagerSection.shareManagement ||
      FileManagerSection.sharedWithMe ||
      FileManagerSection.recycleBin => true,
      _ => false,
    };
  }

  /// 从首页打开分区：进入列表态。
  void _openMobileSection(FileManagerSection section) {
    _onSectionChanged(section);
    ref.read(fileBrowserControllerProvider.notifier).setMobileSubpage(true);
  }

  /// 首页页签切换只更新列表内容，不把页签导航压入子页历史。
  void _selectMobileHomeSection(FileManagerSection section) {
    _lastSection = section;
    ref.read(fileBrowserControllerProvider.notifier).loadSection(section);
  }

  /// 从首页内联列表直接进入工作区（不切换分区，保留当前列表态）。
  void _enterMobileWorkspace() {
    ref.read(fileBrowserControllerProvider.notifier).setMobileSubpage(true);
  }

  @override
  void didUpdateWidget(covariant FileBrowserPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSection != oldWidget.initialSection) {
      // 深链再次指向别的分区：闩锁必须复位，否则第二次进入是静默空操作
      // （go_router 的 page key 只认路径，`?section=` 变化走的是原地更新）。
      _handledInitialSection = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final filesState = ref.watch(fileBrowserControllerProvider);
    final target = widget.initialSection;
    if (target != null && _handledInitialSection != target) {
      final data = filesState.asData?.value;
      if (data != null) {
        // 认领即消费：同一分区只处理一次，否则用户从子页返回模块首页后
        // build 会再次把它弹回子页（退不出去）。
        _handledInitialSection = target;
        if (data.section != target) {
          _deepLinkedSubpage = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            // post-frame 也是异步边界：这一帧之后页面可能已被销毁，
            // 再用 ref 读控制器会命中已释放的 Element。
            if (!mounted) {
              return;
            }
            final controller = ref.read(fileBrowserControllerProvider.notifier);
            controller.setMobileSubpage(true);
            controller.loadSection(target);
          });
        } else if (!data.mobileSubpage) {
          // 已是目标分区但停在模块首页（回首页后再点同一入口）：直接进子页。
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) {
              return;
            }
            ref
                .read(fileBrowserControllerProvider.notifier)
                .setMobileSubpage(true);
          });
        }
      }
    }
    return ModuleEntryRefreshListener(
      modulePath: '/files',
      onRefresh:
          () => unawaited(
            ref
                .read(fileBrowserControllerProvider.notifier)
                .refreshForRealtime(),
          ),
      child: filesState.when(
        data: (state) {
          _lastSection ??= state.section;
          return _FileManagerShell(
            state: state,
            onBack: _onBack,
            mobileHomeOpen: !(state.mobileSubpage || _deepLinkedSubpage),
            onOpenMobileSection: _openMobileSection,
            onSelectMobileHomeSection: _selectMobileHomeSection,
            onEnterMobileWorkspace: _enterMobileWorkspace,
          );
        },
        error:
            (error, stackTrace) => Scaffold(
              body: AppErrorView(
                message: AppLocalizations.of(
                  context,
                ).localizeUserFacing(describeUserFacingError(error)),
                onRetry: () => ref.invalidate(fileBrowserControllerProvider),
              ),
            ),
        loading: () => const Scaffold(body: AppLoading()),
      ),
    );
  }
}

class _FileManagerShell extends ConsumerStatefulWidget {
  const _FileManagerShell({
    required this.state,
    required this.onBack,
    required this.mobileHomeOpen,
    required this.onOpenMobileSection,
    required this.onSelectMobileHomeSection,
    required this.onEnterMobileWorkspace,
  });

  final FileBrowserState state;
  final VoidCallback onBack;

  /// 移动首页态与其打开分区的回调。
  final bool mobileHomeOpen;
  final void Function(FileManagerSection) onOpenMobileSection;
  final void Function(FileManagerSection) onSelectMobileHomeSection;
  final VoidCallback onEnterMobileWorkspace;

  @override
  ConsumerState<_FileManagerShell> createState() => _FileManagerShellState();
}

class _FileManagerShellState extends ConsumerState<_FileManagerShell> {
  /// 窄屏贴底抽屉是否在场（防止 listen 重复弹层）。
  bool _inspectorSheetOpen = false;
  ModalRoute<dynamic>? _inspectorSheetRoute;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    ref.listen(
      fileBrowserControllerProvider.select(
        (async) => async.asData?.value.inspectedFileId,
      ),
      (previous, next) {
        if (!mounted) {
          return;
        }
        if (next == null) {
          _closeInspectorSheet();
          return;
        }
        if (!FilesInspectorAdaptive.sectionHasFileList(widget.state.section)) {
          return;
        }
        // 平板 v2（横屏 292px 常驻检查栏 + 竖屏右侧滑出检查抽屉）均由工作台自身承载，
        // 不再额外弹出遮挡式底部模态抽屉，消除竖屏同时弹双详情面板的问题。
        if (MobileShellScope.isTabletEmbedded(context)) {
          return;
        }
        if (!_inspectorSheetOpen) {
          unawaited(_showInspectorSheet(controller));
        }
      },
    );
    final content = PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        widget.onBack();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Builder(
          builder: (context) {
            if (MobileShellScope.isTabletEmbedded(context)) {
              return MobilePageSurface(
                exposeBackdrop: true,
                child: _FileTabletV2Workbench(
                  state: state,
                  onOpenSection: widget.onOpenMobileSection,
                ),
              );
            }
            final isTablet = ResponsiveBreakpoints.isTabletViewport(
              MediaQuery.sizeOf(context),
            );
            // 平板形态由页面自身按实际可用画布居中排版，不再套 HostedTouchCanvas 避免 1280+px 双重扣轨左偏。
            final canvas = HostedTouchCanvas(
              hosted: !isTablet,
              maxContentWidth: MobileLayoutTokens.chromeMaxWidth,
              child: Column(
                children: [
                  if (!widget.mobileHomeOpen) ...[
                    _MobileFolderHeader(
                      state: state,
                      controller: controller,
                      onBack: widget.onBack,
                    ),
                    if (state.section.isSampleFeaturePage)
                      _FeatureSectionHero(section: state.section)
                    else if (_isMobileFolderSection(state.section))
                      _MobileFolderSegments(state: state)
                    else
                      const SizedBox(height: 8),
                    if (_isMobileFolderSection(state.section) &&
                        (state.section == FileManagerSection.allFiles ||
                            state.section == FileManagerSection.sharedSpace) &&
                        state.breadcrumbs.isNotEmpty)
                      _MobileGoUpBar(
                        rootLabel:
                            state.section == FileManagerSection.sharedSpace ||
                                    state.spaceType == 'SHARED'
                                ? AppLocalizations.of(context).filesSharedSpace
                                : AppLocalizations.of(
                                  context,
                                ).filesHomeTabMyFiles,
                        breadcrumbs: state.breadcrumbs,
                        onTapRoot:
                            () => unawaited(
                              _runFileAction(context, controller.goToRoot),
                            ),
                        onTapBreadcrumb:
                            (index) => unawaited(
                              _runFileAction(
                                context,
                                () => controller.goToBreadcrumb(index),
                              ),
                            ),
                        parentName:
                            state.breadcrumbs.length > 1
                                ? state
                                    .breadcrumbs[state.breadcrumbs.length - 2]
                                    .name
                                : (state.section ==
                                            FileManagerSection.sharedSpace ||
                                        state.spaceType == 'SHARED'
                                    ? AppLocalizations.of(
                                      context,
                                    ).filesSharedSpace
                                    : AppLocalizations.of(
                                      context,
                                    ).filesHomeTabMyFiles),
                        onTap:
                            () => unawaited(
                              _runFileAction(
                                context,
                                () =>
                                    state.breadcrumbs.length > 1
                                        ? controller.goToBreadcrumb(
                                          state.breadcrumbs.length - 2,
                                        )
                                        : controller.goToRoot(),
                              ),
                            ),
                      ),
                    if (state.section == FileManagerSection.sharedSpace)
                      _MobileShareManageEntry(
                        onTap:
                            () => unawaited(
                              _runFileAction(
                                context,
                                () => controller.loadSection(
                                  FileManagerSection.myShares,
                                ),
                              ),
                            ),
                      ),
                  ],
                  if (state.lastActionError case final error?)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                      child: _FileActionStatusBar(
                        error: error,
                        onDismissError:
                            () =>
                                ref
                                    .read(
                                      fileBrowserControllerProvider.notifier,
                                    )
                                    .clearActionError(),
                      ),
                    ),
                  Expanded(
                    child:
                        widget.mobileHomeOpen
                            ? _FileMobileHome(
                              state: state,
                              onOpenSection: widget.onOpenMobileSection,
                              onSelectSection: widget.onSelectMobileHomeSection,
                              onEnterWorkspace: widget.onEnterMobileWorkspace,
                            )
                            : RefreshIndicator(
                              displacement: 40,
                              edgeOffset: 64,
                              strokeWidth: 2.5,
                              color: context.env.accent,
                              onRefresh: () async {
                                // 下拉刷新走原地（background）路径：正文若切到
                                // loading 占位，就会和下拉弧同时出现，同一件事
                                // 两个动画。已有内容原地换新即可。
                                await _runFileAction(
                                  context,
                                  () => controller.loadSection(
                                    state.section,
                                    background: true,
                                  ),
                                );
                              },
                              child: Padding(
                                // 托管态无自有底栏，仅按内容净距与底部安全区预留。
                                padding: EdgeInsets.fromLTRB(
                                  16,
                                  10,
                                  16,
                                  16 + MediaQuery.paddingOf(context).bottom,
                                ),
                                child: _AnimatedSectionBody(state: state),
                              ),
                            ),
                  ),
                ],
              ),
            );
            return widget.mobileHomeOpen
                ? canvas
                : MobilePageSurface(child: canvas);
          },
        ),
      ),
    );
    // 文件列表、表格与 Inspector 仍消费 FilesColors；托管态将该扩展整体
    // 重绑到环境配色，避免保留旧工位皮肤。
    return FilesWorkstationScope(
      child: MobileEnvironmentScope(
        child: Builder(
          builder:
              (scopeContext) => Theme(
                data: MobileEnvTheme.withFilesInEnv(scopeContext),
                child: content,
              ),
        ),
      ),
    );
  }

  /// 窄屏贴底抽屉：Inspector 的移动形态（Header/Footer 常驻、Body 滚动、
  /// 视口 85% 上限），关闭即清空检视态。
  Future<void> _showInspectorSheet(FileBrowserController controller) async {
    final context = this.context;
    _inspectorSheetOpen = true;
    // 面板经根导航器呈现，默认落在壳层 Theme 与 MobileShellScope 之外；
    // 在宿主上下文捕获环境后在面板子树内重放。
    final ambience = MobileSheetAmbience.capture(context);
    await showMobileModalSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      presentation: MobileSheetPresentation.sideDrawer,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        _inspectorSheetRoute = ModalRoute.of(sheetContext);
        final sideDrawer = isMobileSideDrawer(sheetContext);
        return MobileSheetSemantics(
          child: ambience.wrap(
            Consumer(
              builder: (context, sheetRef, _) {
                final state =
                    sheetRef.watch(fileBrowserControllerProvider).asData?.value;
                final node = state?.inspectedNode;
                if (node == null) {
                  return const SizedBox.shrink();
                }
                final favorites =
                    state!.section == FileManagerSection.favorites;
                final actions = _buildFileNodeActions(
                  context,
                  sheetRef,
                  sheetRef.read(fileBrowserControllerProvider.notifier),
                  recycle: state.section == FileManagerSection.recycleBin,
                  favorites: favorites,
                );
                final panel = MobileModalGlassShell(
                  child: Column(
                    mainAxisSize:
                        sideDrawer ? MainAxisSize.max : MainAxisSize.min,
                    children: [
                      Flexible(
                        child: FileInspectorPanel(
                          file: node,
                          actions: actions,
                          // 版本历史只在个人空间可用：回收站与共享空间不提供。
                          loadVersions:
                              (state.section == FileManagerSection.recycleBin ||
                                      state.spaceType == 'SHARED')
                                  ? null
                                  : (fileId) => sheetRef
                                      .read(
                                        fileBrowserControllerProvider.notifier,
                                      )
                                      .listFileVersions(fileId),
                          onClose: () => Navigator.of(sheetContext).pop(),
                        ),
                      ),
                    ],
                  ),
                );
                if (sideDrawer) {
                  return panel;
                }
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.85,
                    ),
                    child: panel,
                  ),
                );
              },
            ),
          ),
        );
      },
    ).whenComplete(() {
      // 抽屉退场动画期间页面可能被弹掉或切走：此处既写 State 字段又读 ref，
      // 未挂载时访问会抛 ref-after-unmount。
      if (!mounted) {
        return;
      }
      _inspectorSheetOpen = false;
      _inspectorSheetRoute = null;
      final current = ref.read(fileBrowserControllerProvider).asData?.value;
      if (current?.inspectedFileId != null) {
        ref.read(fileBrowserControllerProvider.notifier).clearInspection();
      }
    });
  }

  void _closeInspectorSheet() {
    if (!_inspectorSheetOpen || !mounted) {
      return;
    }
    _inspectorSheetOpen = false;
    final route = _inspectorSheetRoute;
    _inspectorSheetRoute = null;
    if (route != null && route.isActive) {
      if (route.isCurrent) {
        route.navigator?.pop();
      } else {
        route.navigator?.removeRoute(route);
      }
    }
  }
}

/// 将稳定操作标识映射为当前语言的展示文案。
String filesOperationLabel(AppLocalizations l10n, FileOperation operation) {
  return switch (operation) {
    FileOperation.refresh => l10n.filesOpRefresh,
    FileOperation.switchSpace => l10n.filesOpSwitchSpace,
    FileOperation.loadRecent => l10n.filesOpLoadRecent,
    FileOperation.loadFavorites => l10n.filesOpLoadFavorites,
    FileOperation.loadRecycleBin => l10n.filesOpLoadRecycleBin,
    FileOperation.loadShared => l10n.filesOpLoadShared,
    FileOperation.loadSharedSpace => l10n.filesOpLoadSharedSpace,
    FileOperation.openSharedFolder => l10n.filesOpOpenSharedFolder,
    FileOperation.navigateSharedUp => l10n.filesOpNavigateSharedUp,
    FileOperation.moveToSharedSpace => l10n.filesOpMoveToSharedSpace,
    FileOperation.moveToPersonalSpace => l10n.filesOpMoveToPersonalSpace,
    FileOperation.createSharedFolder => l10n.filesOpCreateSharedFolder,
    FileOperation.deleteSharedFile => l10n.filesOpDeleteSharedFile,
    FileOperation.loadMyShares => l10n.filesOpLoadMyShares,
    FileOperation.loadShareLinks => l10n.filesOpLoadShareLinks,
    FileOperation.loadStorageStats => l10n.filesOpLoadStorageStats,
    FileOperation.loadUploadQueue => l10n.filesOpLoadUploadQueue,
    FileOperation.loadExternalStorage => l10n.filesOpLoadExternalStorage,
    FileOperation.openFolder => l10n.filesOpOpenFolder,
    FileOperation.navigateToRoot => l10n.filesOpNavigateToRoot,
    FileOperation.changeDirectory => l10n.filesOpChangeDirectory,
    FileOperation.filterFileType => l10n.filesOpFilterFileType,
    FileOperation.createFolder => l10n.filesOpCreateFolder,
    FileOperation.rename => l10n.filesOpRename,
    FileOperation.copy => l10n.filesOpCopy,
    FileOperation.move => l10n.filesOpMove,
    FileOperation.moveToRecycleBin => l10n.filesOpMoveToRecycleBin,
    FileOperation.restore => l10n.filesOpRestore,
    FileOperation.purge => l10n.filesOpPurge,
    FileOperation.addFavorite => l10n.filesOpAddFavorite,
    FileOperation.removeFavorite => l10n.filesOpRemoveFavorite,
    FileOperation.batchMoveToRecycleBin => l10n.filesOpBatchMoveToRecycleBin,
    FileOperation.batchRestore => l10n.filesOpBatchRestore,
    FileOperation.batchPurge => l10n.filesOpBatchPurge,
    FileOperation.batchMove => l10n.filesOpBatchMove,
    FileOperation.batchAddFavorite => l10n.filesOpBatchAddFavorite,
    FileOperation.batchRemoveFavorite => l10n.filesOpBatchRemoveFavorite,
    FileOperation.createShareLink => l10n.filesOpCreateShareLink,
    FileOperation.revokeShare => l10n.filesOpRevokeShare,
    FileOperation.upload => l10n.filesOpUpload,
    FileOperation.createUploadSession => l10n.filesOpUpload,
    FileOperation.completeUploadSession => l10n.filesOpUpload,
    FileOperation.resumeUpload => l10n.filesOpResumeUpload,
    FileOperation.deleteUploadTask => l10n.filesOpDeleteUploadTask,
    FileOperation.deleteServerSession => l10n.filesOpDeleteUploadTask,
    FileOperation.addExternalStorage => l10n.filesOpAddExternalStorage,
    FileOperation.disableExternalStorage => l10n.filesOpDisableExternalStorage,
    FileOperation.deleteMount => l10n.filesOpDeleteMount,
    FileOperation.updateExternalStorage => l10n.filesOpUpdateExternalStorage,
    FileOperation.browseRemoteDirectory => l10n.filesOpBrowseRemoteDirectory,
    FileOperation.openRemoteSubdirectory => l10n.filesOpOpenRemoteSubdirectory,
    FileOperation.mkdirExternalStorage => l10n.filesOpMkdirExternalStorage,
    FileOperation.deleteExternalFile => l10n.filesOpDeleteExternalFile,
    FileOperation.renameExternalFile => l10n.filesOpRenameExternalFile,
    FileOperation.createImportTask => l10n.filesOpCreateImportTask,
    FileOperation.loadImportTasks => l10n.filesOpLoadImportTasks,
    FileOperation.cancelImportTask => l10n.filesOpCancelImportTask,
    FileOperation.deleteImportTask => l10n.filesOpDeleteImportTask,
    FileOperation.cameraUpload => l10n.filesOpUpload,
    FileOperation.importMedia => l10n.filesOpImportMedia,
    FileOperation.toggleFavorite => l10n.filesOpAddFavorite,
    FileOperation.deleteFile => l10n.filesOpDeleteFile,
    FileOperation.listVersions => l10n.filesOpListVersions,
    FileOperation.restoreVersion => l10n.filesOpRestoreVersion,
    FileOperation.saveVersion => l10n.filesOpSaveVersion,
  };
}

enum _FileMoreSectionGroup {
  files,
  sharing,
  transfer,
  storage;

  String labelOf(AppLocalizations l10n) {
    return switch (this) {
      _FileMoreSectionGroup.files => l10n.filesGroupFiles,
      _FileMoreSectionGroup.sharing => l10n.filesGroupSharing,
      _FileMoreSectionGroup.transfer => l10n.filesGroupTransfer,
      _FileMoreSectionGroup.storage => l10n.filesGroupStorage,
    };
  }
}

const _fileMoreSectionGroups =
    <_FileMoreSectionGroup, List<FileManagerSection>>{
      _FileMoreSectionGroup.files: [
        FileManagerSection.allFiles,
        FileManagerSection.recent,
        FileManagerSection.favorites,
        FileManagerSection.recycleBin,
      ],
      // shareManagement 已并入 myShares（页内“我的/全部”作用域切换）。
      _FileMoreSectionGroup.sharing: [
        FileManagerSection.sharedWithMe,
        FileManagerSection.myShares,
      ],
      _FileMoreSectionGroup.transfer: [FileManagerSection.uploadQueue],
      _FileMoreSectionGroup.storage: [
        FileManagerSection.externalStorage,
        FileManagerSection.importTasks,
      ],
    };

const _superAdminOnlySections = <FileManagerSection>{
  FileManagerSection.externalStorage,
  FileManagerSection.importTasks,
};

abstract final class FilesInspectorAdaptive {
  /// 仅文件列表分区提供检视：传输/分享/存储等子页没有可检视的
  /// FileNode，贴底抽屉只会挤占空间。
  static bool sectionHasFileList(FileManagerSection section) {
    return switch (section) {
      FileManagerSection.allFiles ||
      FileManagerSection.sharedSpace ||
      FileManagerSection.recent ||
      FileManagerSection.favorites ||
      FileManagerSection.recycleBin ||
      FileManagerSection.storageStats => true,
      _ => false,
    };
  }
}

extension FileManagerSectionMeta on FileManagerSection {
  String labelOf(AppLocalizations l10n) {
    return switch (this) {
      FileManagerSection.allFiles => l10n.filesAllFiles,
      FileManagerSection.recent => l10n.filesRecent,
      FileManagerSection.favorites => l10n.filesFavorites,
      FileManagerSection.recycleBin => l10n.filesRecycleBin,
      FileManagerSection.sharedSpace => l10n.filesSharedSpace,
      FileManagerSection.sharedWithMe => l10n.filesSharedWithMe,
      FileManagerSection.myShares => l10n.filesMyShares,
      FileManagerSection.shareManagement => l10n.filesShareManagement,
      FileManagerSection.storageStats => l10n.filesStorageStats,
      FileManagerSection.uploadQueue => l10n.filesUploadQueue,
      FileManagerSection.externalStorage => l10n.filesExternalStorage,
      FileManagerSection.importTasks => l10n.filesImportTasks,
    };
  }

  /// 样例 FeaturePage 承载的三个次级分区：页头给 `.feature-hero` 身份块，
  /// 而不是 FolderView 的三档分段。
  bool get isSampleFeaturePage {
    return switch (this) {
      FileManagerSection.recent ||
      FileManagerSection.favorites ||
      FileManagerSection.sharedWithMe => true,
      _ => false,
    };
  }

  /// `.feature-hero-icon` 舱内图标，与样例 featureMeta 各页给的那枚同源。
  /// 只在 [isSampleFeaturePage] 为真时读取。
  OmniIconsData get featureHeroIcon {
    return switch (this) {
      FileManagerSection.recent => OmniIcons.clock,
      FileManagerSection.favorites => OmniIcons.heart,
      FileManagerSection.sharedWithMe => OmniIcons.share,
      _ => OmniIcons.download,
    };
  }

  String descriptionOf(AppLocalizations l10n) {
    return switch (this) {
      FileManagerSection.allFiles => l10n.filesAllFilesDesc,
      FileManagerSection.recent => l10n.filesRecentDesc,
      FileManagerSection.favorites => l10n.filesFavoritesDesc,
      FileManagerSection.recycleBin => l10n.filesRecycleBinDesc,
      FileManagerSection.sharedSpace => l10n.filesSharedSpaceDesc,
      FileManagerSection.sharedWithMe => l10n.filesSharedWithMeDesc,
      FileManagerSection.myShares => l10n.filesMySharesDesc,
      FileManagerSection.shareManagement => l10n.filesShareManagementDesc,
      FileManagerSection.storageStats => l10n.filesStorageStatsDesc,
      FileManagerSection.uploadQueue => l10n.filesUploadQueueDesc,
      FileManagerSection.externalStorage => l10n.filesExternalStorageDesc,
      FileManagerSection.importTasks => l10n.filesImportTasksDesc,
    };
  }

  IconData get icon {
    return switch (this) {
      FileManagerSection.allFiles => Icons.folder_open_outlined,
      FileManagerSection.recent => Icons.history_rounded,
      FileManagerSection.favorites => Icons.star_border_rounded,
      FileManagerSection.recycleBin => Icons.delete_outline_rounded,
      FileManagerSection.sharedSpace => Icons.workspaces_outlined,
      FileManagerSection.sharedWithMe => Icons.group_outlined,
      FileManagerSection.myShares => Icons.ios_share_rounded,
      FileManagerSection.shareManagement => Icons.link_rounded,
      FileManagerSection.storageStats => Icons.pie_chart_outline_rounded,
      FileManagerSection.uploadQueue => Icons.cloud_upload_outlined,
      FileManagerSection.externalStorage => Icons.cloud_queue_rounded,
      FileManagerSection.importTasks => Icons.cloud_download_rounded,
    };
  }
}

extension FileBrowserFileCategoryMeta on FileBrowserFileCategory {
  String labelOf(AppLocalizations l10n) {
    return switch (this) {
      FileBrowserFileCategory.all => l10n.filesCategoryAll,
      FileBrowserFileCategory.folders => l10n.filesCategoryFolder,
      FileBrowserFileCategory.image => l10n.filesCategoryImage,
      FileBrowserFileCategory.video => l10n.filesCategoryVideo,
      FileBrowserFileCategory.audio => l10n.filesCategoryAudio,
      FileBrowserFileCategory.document => l10n.filesCategoryDocument,
      FileBrowserFileCategory.novel => l10n.filesCategoryNovel,
      FileBrowserFileCategory.comic => l10n.filesCategoryComic,
      FileBrowserFileCategory.archive => l10n.filesCategoryArchive,
      FileBrowserFileCategory.other => l10n.filesCategoryOther,
    };
  }

  IconData get icon {
    return switch (this) {
      FileBrowserFileCategory.all => Icons.all_inclusive_rounded,
      FileBrowserFileCategory.folders => Icons.folder_outlined,
      FileBrowserFileCategory.image => Icons.image_outlined,
      FileBrowserFileCategory.video => Icons.movie_outlined,
      FileBrowserFileCategory.audio => Icons.library_music_outlined,
      FileBrowserFileCategory.document => Icons.description_outlined,
      FileBrowserFileCategory.novel => Icons.menu_book_outlined,
      FileBrowserFileCategory.comic => Icons.auto_stories_outlined,
      FileBrowserFileCategory.archive => Icons.inventory_2_outlined,
      FileBrowserFileCategory.other => Icons.category_outlined,
    };
  }
}

/// 按目录标记、MIME 或文件扩展名匹配托管态文件图标。
OmniIconsData _fileGlyphForName(
  String name, {
  bool isDir = false,
  String? mimeType,
}) {
  if (isDir) {
    return OmniIcons.folder;
  }
  final mime = mimeType?.toLowerCase() ?? '';
  if (mime.startsWith('image/')) {
    return OmniIcons.image;
  }
  if (mime.startsWith('video/')) {
    return OmniIcons.film;
  }
  if (mime.startsWith('audio/')) {
    return OmniIcons.music;
  }
  final dot = name.lastIndexOf('.');
  final ext = dot >= 0 ? name.substring(dot + 1).toLowerCase() : '';
  return switch (ext) {
    'jpg' ||
    'jpeg' ||
    'png' ||
    'gif' ||
    'webp' ||
    'heic' ||
    'heif' ||
    'bmp' ||
    'svg' ||
    'avif' => OmniIcons.image,
    'mp4' ||
    'mov' ||
    'mkv' ||
    'avi' ||
    'webm' ||
    'm4v' ||
    'flv' ||
    'ts' ||
    'wmv' => OmniIcons.film,
    'mp3' ||
    'flac' ||
    'wav' ||
    'aac' ||
    'ogg' ||
    'm4a' ||
    'opus' ||
    'wma' => OmniIcons.music,
    'zip' || 'rar' || '7z' || 'tar' || 'gz' || 'bz2' || 'xz' => OmniIcons.grid,
    _ => OmniIcons.book,
  };
}

/// 外部存储 provider 枚举本地化展示。
String _externalProviderLabel(AppLocalizations l10n, String provider) {
  return switch (provider.toUpperCase()) {
    'S3' => l10n.filesS3Compatible,
    'WEBDAV' => 'WebDAV',
    'ONEDRIVE' => 'OneDrive',
    'GDRIVE' || 'GOOGLE_DRIVE' => 'Google Drive',
    'DROPBOX' => 'Dropbox',
    _ => provider,
  };
}

/// 导入外部文件，先弹出空间选择器。
Future<void> _importExternalBrowseItem(
  BuildContext context,
  FileBrowserController controller,
  String accountId,
  ExternalFileItem item,
) async {
  final l10n = AppLocalizations.of(context);

  final spaceSelection = await showSpaceSelectorSheet(context);
  if (spaceSelection == null) {
    return;
  }
  if (!context.mounted) {
    return;
  }

  final spaceType =
      spaceSelection == SpaceSelection.shared ? 'SHARED' : 'PERSONAL';

  await _confirmAndRun(
    context,
    title: l10n.filesImportConfirm,
    message:
        '${l10n.filesImportMessage(item.name)}\n'
        '${l10n.filesImportSizeGuardHint}',
    confirmLabel: l10n.filesImport,
    action:
        () => controller.createImportTask(
          accountId,
          item.path,
          sourceKind: item.isDir ? 'DIRECTORY' : 'FILE',
          spaceType: spaceType,
        ),
  );
}

/// OAuth 型外部存储提供商判定。
bool _isOAuthProvider(String provider) {
  final code = provider.toUpperCase();
  return code == 'ONEDRIVE' ||
      code == 'GDRIVE' ||
      code == 'GOOGLE_DRIVE' ||
      code == 'DROPBOX';
}

Future<void> _addExternalStorage({
  required BuildContext context,
  required WidgetRef ref,
  required FileBrowserController controller,
}) async {
  final account = await _showExternalStorageDialog(
    context: context,
    ref: ref,
    onSubmit: controller.createExternalStorage,
  );
  if (account == null || !context.mounted) {
    return;
  }
  if (_isOAuthProvider(account.provider)) {
    await _startOAuthAuthorize(context, ref, controller, account);
  }
}

Future<void> _startOAuthAuthorize(
  BuildContext context,
  WidgetRef ref,
  FileBrowserController controller,
  ExternalStorageAccount account,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    final url = await controller.startExternalOAuth(
      connectorCode: account.provider,
      accountId: account.id,
    );
    if (!context.mounted) {
      return;
    }
    // 授权在浏览器里完成，弹窗必须保留到用户确认后再刷新；提前 pop 只会
    // 在授权尚未落库时查一次旧状态，页面长期停在“未授权”。
    await showExternalOAuthAuthorizeDialog(
      context,
      l10n: l10n,
      url: url,
      onOpen:
          (dialogContext) => _openAuthorizationUrl(dialogContext, l10n, url),
      onCopy: (dialogContext) async {
        final copied = await copyTextToClipboard(url);
        if (!dialogContext.mounted) {
          return;
        }
        showOmniFeedback(
          dialogContext,
          copied ? l10n.twoFactorCopied : l10n.clipboardCopyFailed,
          severity:
              copied
                  ? OmniFeedbackSeverity.success
                  : OmniFeedbackSeverity.error,
        );
      },
    );
    if (context.mounted) {
      await controller.showExternalStorage();
    }
  } on Exception catch (error) {
    if (context.mounted) {
      showOmniFeedback(
        context,
        errorReason(error, AppLocalizations.of(context)),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }
}

/// 外部存储 OAuth 授权弹窗。
///
/// 打开/复制后不自动关闭：用户还要在浏览器完成授权，只有“我已完成授权”
/// 才结束弹窗并触发刷新。抽成公开函数便于 Widget 测试锁定关闭时机。
Future<void> showExternalOAuthAuthorizeDialog(
  BuildContext context, {
  required AppLocalizations l10n,
  required String url,
  required Future<void> Function(BuildContext dialogContext) onOpen,
  required Future<void> Function(BuildContext dialogContext) onCopy,
}) {
  return showFilesDialog<void>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          title: Text(l10n.filesAuthorizeAccount),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.filesAuthorizeHint),
              const SizedBox(height: 12),
              SelectableText(url),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.filesCancel),
            ),
            TextButton(
              onPressed: () => onCopy(dialogContext),
              child: Text(l10n.filesCopyLink),
            ),
            FilledButton.tonal(
              onPressed: () => onOpen(dialogContext),
              child: Text(l10n.filesOpen),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.filesOAuthCompleted),
            ),
          ],
        ),
  );
}

/// 打开授权地址：Web 用新标签，原生端拉起系统浏览器；失败后退回复制链接。
Future<void> _openAuthorizationUrl(
  BuildContext context,
  AppLocalizations l10n,
  String url,
) async {
  var opened = false;
  final uri = Uri.tryParse(url);
  // 只允许 http/https：服务端配置被篡改成自定义 scheme 时不交给系统处理。
  final schemeAllowed =
      uri != null && (uri.scheme == 'https' || uri.scheme == 'http');
  if (!schemeAllowed) {
    opened = false;
  } else if (kIsWeb) {
    opened = openDownloadUrl(url);
  } else {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      opened = false;
    }
  }
  if (opened || !context.mounted) {
    return;
  }
  final copied = await copyTextToClipboard(url);
  if (!context.mounted) {
    return;
  }
  showOmniFeedback(
    context,
    copied ? l10n.twoFactorCopied : l10n.clipboardCopyFailed,
    severity:
        copied ? OmniFeedbackSeverity.success : OmniFeedbackSeverity.error,
  );
}

/// 外部存储 OAuth 回调后的统一反馈：刷新账户列表并提示结果。
///
/// 回调来自后端 `/#/files?oauth=...`，只消费一次，页面重建不会重复弹提示。
void scheduleFileOAuthStatusFeedback({
  required BuildContext context,
  required WidgetRef ref,
  required String? status,
}) {
  if (status == null) {
    return;
  }
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    unawaited(
      ref.read(fileBrowserControllerProvider.notifier).showExternalStorage(),
    );
    showOmniFeedback(
      context,
      status == 'success'
          ? l10n.filesExternalOAuthSuccess
          : l10n.filesExternalOAuthFailed,
      severity:
          status == 'success'
              ? OmniFeedbackSeverity.success
              : OmniFeedbackSeverity.error,
    );
  });
}

String _derivedShareState(FileShareLink share) {
  final status = share.status.toUpperCase();
  if (share.disabledAt != null || status == 'REVOKED' || status == 'DISABLED') {
    return 'REVOKED';
  }
  if (status == 'EXPIRED' ||
      status == 'EXHAUSTED' ||
      (share.expiresAt != null && share.expiresAt!.isBefore(DateTime.now()))) {
    return 'EXPIRED';
  }
  return 'ACTIVE';
}

class _SharedWithMeWorkspace extends ConsumerStatefulWidget {
  const _SharedWithMeWorkspace({required this.state});

  final FileBrowserState state;

  @override
  ConsumerState<_SharedWithMeWorkspace> createState() =>
      _SharedWithMeWorkspaceState();
}

class _SharedWithMeWorkspaceState
    extends ConsumerState<_SharedWithMeWorkspace> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(fileBrowserControllerProvider.notifier).refreshForRealtime();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final meta = widget.state.sharedWithMeMeta;
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    return _HostedSharedWithMe(
      state: widget.state,
      // 「已加载」取真实在列条数：续载是追加语义，按页窗推算会虚报。
      loadedCount: widget.state.sharedWithMe.length,
      totalCount: meta.totalElements,
      onLoadNext: () => controller.loadMoreSharedWithMe(),
      onMore:
          (item) =>
              unawaited(_showSharedWithMeActions(context, controller, item)),
    );
  }
}

class _ShareWorkspace extends ConsumerWidget {
  const _ShareWorkspace({required this.shares, required this.state});

  final List<FileShareLink> shares;
  final FileBrowserState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _HostedSharesPage(
      l10n: l10n,
      shares: shares,
      loadedCount: shares.length,
      totalCount: state.sharesMeta.totalElements,
      onLoadNext: () {
        final controller = ref.read(fileBrowserControllerProvider.notifier);
        if (state.shareScopeAll) {
          controller.loadMoreShareLinks();
        } else {
          controller.loadMoreMyShares();
        }
      },
      onOpen:
          (share) => ShareLinkSheet.show(
            context,
            existingShare: share,
            file: FileNode(
              id: share.resourceId,
              parentId: null,
              name: share.resourceName,
              isFolder: share.resourceType.toUpperCase() == 'FOLDER',
              nodeType: share.resourceType,
              normalizedPath: share.resourceName,
              sizeBytes: 0,
              updatedAt: share.createdAt,
            ),
          ),
    );
  }
}

/// 与我共享条目操作面板：支持下载文件与转存到我的文件（统一走原型 ActionSheet `.m-rows` 风格）。
Future<void> _showSharedWithMeActions(
  BuildContext context,
  FileBrowserController controller,
  SharedFileItem item,
) async {
  final l10n = AppLocalizations.of(context);
  final file = item.file;
  await showMobileActionSheet(
    context,
    title: file.name,
    eyebrow: l10n.filesSharedWithMe,
    actions: [
      if (!file.isFolder)
        MobileActionItem(
          label: l10n.filesDownload,
          vector: OmniIcons.download,
          onTap: () => unawaited(_downloadFile(context, controller, file)),
        ),
      MobileActionItem(
        label: l10n.filesSaveToMyFiles,
        icon: Icons.drive_file_move_outlined,
        enabled: item.canTransfer,
        onTap: () => unawaited(_transferSharedItem(context, controller, item)),
      ),
    ],
  );
}

Future<void> _transferSharedItem(
  BuildContext context,
  FileBrowserController controller,
  SharedFileItem item,
) async {
  final l10n = AppLocalizations.of(context);
  final targetParentId = await showFilesFolderPickerDialog(context: context);
  if (!context.mounted || targetParentId == null) {
    return;
  }
  try {
    await controller.transferShare(
      item,
      targetParentId: targetParentId.isEmpty ? null : targetParentId,
    );
    if (!context.mounted) {
      return;
    }
    showOmniFeedback(
      context,
      l10n.filesSavedToMyFiles,
      severity: OmniFeedbackSeverity.success,
    );
  } on Object catch (error) {
    if (!context.mounted) {
      return;
    }
    showOmniFeedback(
      context,
      failureToast(l10n, l10n.filesSaveToMyFiles, error),
      severity: OmniFeedbackSeverity.error,
    );
  }
}

class _ExternalStorageWorkspace extends ConsumerWidget {
  const _ExternalStorageWorkspace({required this.state});

  final FileBrowserState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    final browsing = state.externalBrowseAccountId != null;
    if (!browsing) {
      return _HostedExternalStorage(
        state: state,
        onAdd:
            () => unawaited(
              _addExternalStorage(
                context: context,
                ref: ref,
                controller: controller,
              ),
            ),
        onOpenAccount:
            (accountId) => unawaited(
              _runFileAction(
                context,
                () => controller.browseExternalStorage(accountId),
              ),
            ),
      );
    }
    final accountId = state.externalBrowseAccountId!;
    final browsePath = state.externalBrowsePath ?? '/';
    final segments = browsePath
        .split('/')
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    return _HostedExternalBrowse(
      state: state,
      space: state.externalSpace,
      segments: segments,
      onEnterDirectory:
          (path) => unawaited(
            _runFileAction(
              context,
              () => controller.browseExternalSubdirectory(accountId, path),
            ),
          ),
      onGoUp:
          () => unawaited(
            _runFileAction(
              context,
              () => controller.browseExternalSubdirectory(
                accountId,
                segments.length <= 1
                    ? '/'
                    : '/${segments.take(segments.length - 1).join('/')}',
              ),
            ),
          ),
      onClose: controller.closeExternalBrowse,
      onImport:
          (item) => unawaited(
            _importExternalBrowseItem(context, controller, accountId, item),
          ),
      onLoadNext: () => unawaited(controller.loadMoreExternalBrowse()),
      onRetry:
          () => unawaited(
            _runFileAction(
              context,
              () =>
                  controller.browseExternalStorage(accountId, path: browsePath),
            ),
          ),
    );
  }
}

class _ImportTasksWorkspace extends ConsumerWidget {
  const _ImportTasksWorkspace({required this.state});

  final FileBrowserState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = state.importMeta;
    return _HostedImportTasks(
      state: state,
      // 「已加载」取真实在列条数：续载是追加语义，按页窗推算会虚报。
      loadedCount: state.importTasks.length,
      totalCount: meta.totalElements,
      onLoadNext:
          () => unawaited(
            ref
                .read(fileBrowserControllerProvider.notifier)
                .loadMoreImportTasks(),
          ),
    );
  }
}

/// 托管态我的分享：原型 `.feature-list`——计数眉标 + 发丝线行 + 状态丸。
///
/// 稿子的 file-shared 页签是 Links/People，本项目后端只有分享链接与其派生状态，
/// 因此不照抄页签，只给有效/已过期/已撤销的真实计数与逐条状态；编辑与撤销在
/// 点开的分享面板内完成。本组件自带纵向滚动视图（弹性物理效果），
/// 内部使用紧凑纵向列，不在横排取 stretch。
class _HostedSharesPage extends StatelessWidget {
  const _HostedSharesPage({
    required this.l10n,
    required this.shares,
    required this.loadedCount,
    required this.totalCount,
    required this.onLoadNext,
    required this.onOpen,
  });

  final AppLocalizations l10n;
  final List<FileShareLink> shares;
  final int loadedCount;
  final int totalCount;
  final VoidCallback onLoadNext;
  final void Function(FileShareLink share) onOpen;

  static MobileStatusTone _toneOf(String state) {
    return switch (state) {
      'REVOKED' => MobileStatusTone.danger,
      'EXPIRED' => MobileStatusTone.warning,
      _ => MobileStatusTone.calm,
    };
  }

  String _stateLabel(String state) {
    return switch (state) {
      'REVOKED' => l10n.filesShareRevoked,
      'EXPIRED' => l10n.filesShareExpired,
      _ => l10n.filesShareActive,
    };
  }

  String get _summaryText {
    int countOf(String state) =>
        shares.where((share) => _derivedShareState(share) == state).length;
    return '${l10n.filesMyShares} · '
        '${l10n.filesShareActive} ${countOf('ACTIVE')} · '
        '${l10n.filesShareExpired} ${countOf('EXPIRED')} · '
        '${l10n.filesShareRevoked} ${countOf('REVOKED')}';
  }

  String _expiryLabel(BuildContext context, FileShareLink share) {
    final expiresAt = share.expiresAt;
    if (expiresAt == null) {
      return l10n.filesSharePermanent;
    }
    return DateFormat(
      'yyyy-MM-dd',
      Localizations.localeOf(context).toString(),
    ).format(expiresAt);
  }

  @override
  Widget build(BuildContext context) {
    final hasMore = loadedCount < totalCount;
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HostedSectionMetaRow(
            text: _summaryText,
            action:
                hasMore
                    ? _HostedPillAction(
                      icon: Icons.expand_more_rounded,
                      label: l10n.filesUploadQueueLoadMore(
                        '$loadedCount',
                        '$totalCount',
                      ),
                      onTap: onLoadNext,
                    )
                    : null,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child:
                shares.isEmpty
                    ? EnvEmptyState(
                      icon: OmniIcons.share,
                      title: l10n.filesSharesEmptyTitle,
                      message: l10n.filesSharesEmptyMessage,
                    )
                    : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final share in shares)
                          _HostedInfoRow(
                            icon: Icons.link_rounded,
                            title: share.resourceName,
                            subtitle: _expiryLabel(context, share),
                            trailing: MobileStatusPill(
                              label: _stateLabel(_derivedShareState(share)),
                              tone: _toneOf(_derivedShareState(share)),
                            ),
                            onTap: () => onOpen(share),
                          ),
                      ],
                    ),
          ),
        ],
      ),
    );
  }
}
