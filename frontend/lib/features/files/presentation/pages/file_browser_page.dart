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

part 'files_operation_l10n.dart';
part 'file_browser_page_workspace.dart';
part 'file_browser_page_upload.dart';
part 'file_browser_page_sharing.dart';
part 'file_browser_page_external.dart';
part 'file_browser_page_batch.dart';
part 'file_browser_page_share_workspaces.dart';
part 'file_browser_page_upload_queue.dart';
part 'file_browser_page_transfer_workspaces.dart';
part 'file_browser_page_folder_picker.dart';
part 'file_browser_page_dialogs.dart';
part 'file_browser_page_mobile_actions.dart';
part 'file_browser_page_mobile_home.dart';
part 'file_mobile_folder_view.dart';
part 'file_mobile_section_views.dart';
part 'file_mobile_upload_queue.dart';
part 'file_mobile_shares_page.dart';
part 'file_browser_page_storage_stats.dart';
part 'file_browser_page_meta.dart';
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
        (current.section == FileManagerSection.allFiles ||
            current.section == FileManagerSection.sharedSpace) &&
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
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: context.env.modalScrim,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        final isTablet = isMobileTabletModal(sheetContext);
        final sheetRadius =
            isTablet
                ? BorderRadius.circular(32)
                : const BorderRadius.vertical(top: Radius.circular(28));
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
                return ClipRRect(
                  borderRadius: sheetRadius,
                  child: Container(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.85,
                    ),
                    margin: EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(context).bottom,
                    ),
                    decoration: BoxDecoration(
                      // 托管态环境重绑后的 surfaceContainer 是玻璃半透明，
                      // 贴底抽屉需实底（样例 glass-sheet #171E1C）。
                      color: context.env.sheetSolid,
                      borderRadius: sheetRadius,
                      border:
                          isTablet
                              ? Border.all(color: context.env.line13)
                              : Border(
                                top: BorderSide(color: context.env.line13),
                              ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: FileInspectorPanel(
                            file: node,
                            actions: actions,
                            // 版本历史只在个人空间可用：回收站与共享空间不提供。
                            loadVersions:
                                (state.section ==
                                            FileManagerSection.recycleBin ||
                                        state.spaceType == 'SHARED')
                                    ? null
                                    : (fileId) => sheetRef
                                        .read(
                                          fileBrowserControllerProvider
                                              .notifier,
                                        )
                                        .listFileVersions(fileId),
                            onClose: () => Navigator.of(sheetContext).pop(),
                          ),
                        ),
                      ],
                    ),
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
    Navigator.of(context, rootNavigator: true).pop();
  }
}
