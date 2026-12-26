import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/widgets/desktop_section_bar.dart';
import 'package:omninest/core/widgets/desktop_chrome_only.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/theme/feature/reader_colors.dart';
import 'package:omninest/app/theme/mobile_env_theme.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/widgets/brand_logo.dart';
import 'package:omninest/core/widgets/font_scale_control.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/user_avatar_menu.dart';
import 'package:omninest/core/widgets/workbench_top_bar.dart';
import 'package:omninest/core/widgets/workstation_portal_link.dart';
import 'package:omninest/features/notifications/notification_ui.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_empty_state.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_library_import_action.dart';

/// 阅读模块页面目标，对应模块内一级导航与路由
enum ReaderPageTarget { library, bookshelf, stats, admin }

extension ReaderPageTargetX on ReaderPageTarget {
  /// 对应的模块内路由
  String get location => switch (this) {
    ReaderPageTarget.library => '/reader',
    ReaderPageTarget.bookshelf => '/reader/bookshelf',
    ReaderPageTarget.stats => '/reader/stats',
    ReaderPageTarget.admin => '/reader/admin',
  };

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    ReaderPageTarget.library => l10n.readerNavLibrary,
    ReaderPageTarget.bookshelf => l10n.readerNavBookshelf,
    ReaderPageTarget.stats => l10n.readerNavStats,
    ReaderPageTarget.admin => l10n.readerNavManage,
  };

  IconData get icon => switch (this) {
    ReaderPageTarget.library => Icons.import_contacts_outlined,
    ReaderPageTarget.bookshelf => Icons.auto_stories_outlined,
    ReaderPageTarget.stats => Icons.bar_chart_rounded,
    ReaderPageTarget.admin => Icons.admin_panel_settings_outlined,
  };

  IconData get selectedIcon => switch (this) {
    ReaderPageTarget.library => Icons.import_contacts_rounded,
    ReaderPageTarget.bookshelf => Icons.auto_stories_rounded,
    ReaderPageTarget.stats => Icons.bar_chart_rounded,
    ReaderPageTarget.admin => Icons.admin_panel_settings_rounded,
  };
}

enum ReaderHostedView { reading, library, bookshelf }

/// 托管阅读分支的一级视图切换；与四空间壳层同级路由使用 go，保留单一分支栈。
class ReaderHostedViewTabs extends ConsumerWidget {
  const ReaderHostedViewTabs({required this.selected, super.key});

  final ReaderHostedView selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Align(
        alignment: Alignment.centerLeft,
        child: MobileSegmentedControl<ReaderHostedView>(
          values: ReaderHostedView.values,
          selected: selected,
          shrinkToFit: true,
          labelBuilder:
              (view) => switch (view) {
                ReaderHostedView.reading => l10n.desktopReaderOverview,
                ReaderHostedView.library => l10n.readerNavLibrary,
                ReaderHostedView.bookshelf => l10n.readerNavBookshelf,
              },
          onSelected: (view) {
            switch (view) {
              case ReaderHostedView.reading:
                ref
                    .read(readerCenterControllerProvider.notifier)
                    .resetLibraryFilters();
                context.go('/reader');
              case ReaderHostedView.library:
                context.go('/reader?view=library');
              case ReaderHostedView.bookshelf:
                context.go('/reader/bookshelf');
            }
          },
        ),
      ),
    );
  }
}

/// 阅读模块页面骨架，1:1 参照样例 App.tsx：
/// 44px 顶栏（返回门户 + 「OmniNest › 阅读」衬线面包屑 + 字号/通知/头像）、
/// 208px 左侧栏（≥1024，激活项前景色反白）、56px 底导航（非托管 <1024）。
/// 移动端托管态（全局壳已占顶栏与底栏）隐藏模块 chrome，
/// 分区改为内容区顶部的横排页签行（ReaderHostedSectionTabs）。
class ReaderPageScaffold extends ConsumerStatefulWidget {
  const ReaderPageScaffold({
    required this.target,
    required this.child,
    this.childOwnScroll = false,
    this.onRefresh,
    this.header,
    this.headerPadding,
    this.enablePopGuard = true,
    this.hostedSurface = false,
    this.hostedBackgroundColor,
    super.key,
  });

  final ReaderPageTarget target;

  /// 页面内容（默认非滚动容器，由骨架负责滚动）。
  final Widget child;

  /// 页面自带滚动体（如详情页 Sliver 虚拟化列表）时置 true：
  /// 骨架不再用 SingleChildScrollView 包裹，滚动、物理与内边距由页面自管；
  /// 下拉刷新仍由骨架的 RefreshIndicator 承接。
  final bool childOwnScroll;

  final Future<void> Function()? onRefresh;

  /// 固定页头（置于内容滚动区上方，对应参考设计 sticky header）
  final Widget? header;

  /// 页头内边距；默认随书库等页头缩进，全宽页头（详情返回条）传 EdgeInsets.zero
  final EdgeInsetsGeometry? headerPadding;

  /// 是否拦截系统返回（模块主页面 true）；详情等推入页传 false 以保留自然返回
  final bool enablePopGuard;

  /// 托管态是否自铺一层样例纸面玻璃底（`.book-detail` 的 module-overlay 档）。
  /// 空间主页留 false 直接坐在环境上；从别处 push 进来的子页必须为 true，
  /// 否则壳层仍停在来源空间，其 chrome 与环境档会从透明页底透出来。
  final bool hostedSurface;

  /// 托管态页面专属底色；内容空间用半透明色覆盖环境层，其余子页仍透出环境。
  final Color? hostedBackgroundColor;

  /// 内容滚动区内边距。
  ///
  /// 托管态对齐样例 content-scroll（8px 20px 0）+ 收尾余量；非托管（桌面）
  /// 维持工位缩进。页面自带滚动体（`childOwnScroll`）时必须自行套用同一份
  /// 取值，否则两种滚动形态的内边距会漂移。
  static EdgeInsets contentPaddingOf(BuildContext context) {
    if (MobileShellScope.isHosted(context)) {
      final shellInsets = MobileShellScope.overlayInsetsOf(context);
      final mediaPad = MediaQuery.paddingOf(context);
      final size = MediaQuery.sizeOf(context);
      final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
      final tabletEmbedded = MobileShellScope.isTabletEmbedded(context);
      if (tabletEmbedded) {
        // 平板 v2 内嵌空间统一使用 --tb-gutter（clamp(24, 3vw, 36)），topPad 为 0
        // 让内容画布全高铺展并穿过悬浮 TabletTopbar 控件背后。
        final gutter = TabletV2Tokens.gutterFor(size.width);
        return EdgeInsets.fromLTRB(
          gutter,
          0.0,
          gutter + mediaPad.right,
          shellInsets.bottom > 0 ? shellInsets.bottom : 28.0,
        );
      }
      final double sidePad;
      if (isTablet) {
        // 非内嵌子页（统计/书架等根路由无左侧 72px 轨）：居中 1120px 宽列，边距 clamp(28, 4vw, 52)。
        final colPad = (size.width * 0.04).clamp(28.0, 52.0);
        sidePad =
            ((size.width - 1120.0) / 2.0).clamp(0.0, double.infinity) + colPad;
      } else {
        sidePad = 20.0;
      }
      final topPad =
          shellInsets.top > 0
              ? MobileContentTopFade.scrollTopPadding(context, isHome: false)
              : 8.0;
      return EdgeInsets.fromLTRB(
        isTablet ? sidePad : sidePad + mediaPad.left,
        topPad,
        isTablet ? sidePad + mediaPad.right : sidePad + mediaPad.right,
        shellInsets.bottom > 0 ? shellInsets.bottom + 24 : 24,
      );
    }
    final wide = MediaQuery.sizeOf(context).width >= 1024;
    return EdgeInsets.fromLTRB(wide ? 32 : 24, 24, wide ? 32 : 24, 40);
  }

  @override
  ConsumerState<ReaderPageScaffold> createState() => _ReaderPageScaffoldState();
}

class _ReaderPageScaffoldState extends ConsumerState<ReaderPageScaffold> {
  void _goFallback() {
    context.go(
      widget.target == ReaderPageTarget.library
          ? '/portal'
          : ReaderPageTarget.library.location,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authSessionProvider).value?.user;
    // 个人内容管理：成员及以上可导入与维护自己的阅读条目
    final canManage = user?.permissions.contains('media:write') ?? false;
    if (widget.target == ReaderPageTarget.admin && !canManage) {
      return const _ReaderAdminForbidden();
    }

    final rc = context.readerColors;
    final targets = [
      ReaderPageTarget.library,
      ReaderPageTarget.bookshelf,
      ReaderPageTarget.stats,
      if (canManage) ReaderPageTarget.admin,
    ];

    final contentArea = _ReaderPageScrollArea(
      onRefresh: widget.onRefresh,
      header: widget.header,
      headerPadding: widget.headerPadding,
      childOwnScroll: widget.childOwnScroll,
      child: widget.child,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // 托管态由应用壳提供顶栏与底栏：隐藏模块 chrome，分区改为页内页签行。
        final hosted = MobileShellScope.isHosted(context);
        final desktopHosted = DesktopShellScope.isHosted(context);
        final isWide = constraints.maxWidth >= 1024;
        Widget tree = PopScope(
          canPop: !widget.enablePopGuard,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            _goFallback();
          },
          child: Scaffold(
            // 托管态：移动壳层环境隔离——纸感调色板整体重绑为环境暗色
            // 玻璃族，壳底透明由环境层绘制；非托管（桌面）维持纸感实底。
            backgroundColor:
                hosted
                    ? (widget.hostedBackgroundColor ?? Colors.transparent)
                    : rc.surface,
            body: Builder(
              builder: (bodyContext) {
                final bodyColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!hosted && !desktopHosted)
                      _ReaderModuleTopBar(target: widget.target, user: user),
                    // 桌面统一壳：分区从侧栏收进页内分段条。
                    if (desktopHosted)
                      DesktopSectionBar<ReaderPageTarget>(
                        options: targets,
                        value: widget.target,
                        labelOf:
                            (target) => target.localizedLabel(
                              AppLocalizations.of(context),
                            ),
                        onChanged: (target) => context.go(target.location),
                      ),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isWide && !hosted && !desktopHosted)
                            _ReaderSidebar(
                              current: widget.target,
                              targets: targets,
                            ),
                          Expanded(child: contentArea),
                        ],
                      ),
                    ),
                  ],
                );
                if (hosted &&
                    widget.hostedSurface &&
                    widget.hostedBackgroundColor == null) {
                  return MobilePageSurface(child: bodyColumn);
                }
                return bodyColumn;
              },
            ),
            bottomNavigationBar:
                !hosted && !isWide
                    ? _ReaderModuleBottomNav(
                      current: widget.target,
                      targets: targets,
                    )
                    : null,
          ),
        );
        if (hosted) {
          return Theme(
            data: MobileEnvTheme.withReaderInEnv(context),
            child: tree,
          );
        }
        return tree;
      },
    );
  }
}

/// 模块顶栏：与其他模块一致的 WorkbenchTopBar 结构，
/// 左侧为返回门户与「OmniNest › 阅读」衬线面包屑，右侧控件自然尺寸内联排布。
class _ReaderModuleTopBar extends ConsumerWidget {
  const _ReaderModuleTopBar({required this.target, required this.user});

  final ReaderPageTarget target;
  final UserProfile? user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rc = context.readerColors;
    final l10n = AppLocalizations.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 1024;
    return WorkbenchTopBar(
      surfaceColor: rc.surface,
      borderColor: rc.outlineVariant,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: wide ? 20 : 16),
        child: Row(
          children: [
            DesktopChromeOnly(
              child: WorkstationPortalLink(onTap: () => context.go('/portal')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 三端统一品牌入口：衬线面包屑以 logo 领起（窄幅省略，
                  // 与「门户」返回钮共存时保留完整文字层级）。
                  if (wide) ...[
                    DesktopChromeOnly(
                      child: const BrandLogo(size: 20, radius: 6),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      'OmniNest',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: rc.onSurface,
                        fontSize: AppTypography.bodyLarge,
                        height: 1.2,
                        fontFamily: kReaderSerifFamily,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 12,
                    color: rc.outlineVariant,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      l10n.mobileNavReader,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: rc.onSurfaceVariant,
                        fontSize: AppTypography.bodyLarge,
                        height: 1.2,
                        fontFamily: kReaderSerifFamily,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const ReaderLibraryImportAction(),
            const SizedBox(width: 12),
            DesktopChromeOnly(
              child: FontScaleControl(size: 20, color: rc.onSurfaceVariant),
            ),
            const SizedBox(width: 12),
            DesktopChromeOnly(
              child: NotificationIcon(size: 20, color: rc.onSurfaceVariant),
            ),
            const SizedBox(width: 12),
            DesktopChromeOnly(child: const UserAvatarMenu()),
          ],
        ),
      ),
    );
  }
}

/// 桌面左侧栏（w-52）：导航项激活为前景色反白。
class _ReaderSidebar extends StatelessWidget {
  const _ReaderSidebar({required this.current, required this.targets});

  final ReaderPageTarget current;
  final List<ReaderPageTarget> targets;

  @override
  Widget build(BuildContext context) {
    final rc = context.readerColors;
    final mainTargets =
        targets.where((t) => t != ReaderPageTarget.admin).toList();
    final adminTargets =
        targets.where((t) => t == ReaderPageTarget.admin).toList();
    return Container(
      width: AppControlTokens.sidebarWidth,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: rc.outlineVariant)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final target in mainTargets)
            _SidebarNavItem(
              target: target,
              selected: target == current,
              onTap: () => context.go(target.location),
            ),
          const Spacer(),
          if (adminTargets.isNotEmpty) ...[
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: rc.outlineVariant)),
              ),
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final target in adminTargets)
                    _SidebarNavItem(
                      target: target,
                      selected: target == current,
                      onTap: () => context.go(target.location),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.target,
    required this.selected,
    required this.onTap,
  });

  final ReaderPageTarget target;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rc = context.readerColors;
    final l10n = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2),
      hoverColor: rc.surfaceContainerHigh,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? rc.sidebarSelectedBg : Colors.transparent,
          borderRadius: BorderRadius.circular(2),
        ),
        child: Row(
          children: [
            Icon(
              selected ? target.selectedIcon : target.icon,
              size: 18,
              color: selected ? rc.sidebarSelectedFg : rc.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Text(
              target.localizedLabel(l10n),
              style: TextStyle(
                fontSize: AppTypography.bodyMedium,
                height: 1.2,
                color: selected ? rc.sidebarSelectedFg : rc.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 窄屏底导航（h-14）：图标 + 10px 标签，激活前景色。
class _ReaderModuleBottomNav extends StatelessWidget {
  const _ReaderModuleBottomNav({required this.current, required this.targets});

  final ReaderPageTarget current;
  final List<ReaderPageTarget> targets;

  @override
  Widget build(BuildContext context) {
    final rc = context.readerColors;
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        color: rc.surface,
        border: Border(top: BorderSide(color: rc.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              for (final target in targets)
                Expanded(
                  child: InkWell(
                    onTap: () => context.go(target.location),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          target == current ? target.selectedIcon : target.icon,
                          size: 18,
                          color:
                              target == current
                                  ? rc.onSurface
                                  : rc.onSurfaceVariant,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          target.localizedLabel(l10n),
                          style: TextStyle(
                            // ignore: font_size_whitelist
                            fontSize: 10,
                            height: 1.2,
                            color:
                                target == current
                                    ? rc.onSurface
                                    : rc.onSurfaceVariant,
                          ),
                        ),
                      ],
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

/// 页面内容滚动容器：横向内边距对齐样例（px-6 / lg:px-8），窄屏带下拉刷新。
class _ReaderPageScrollArea extends StatelessWidget {
  const _ReaderPageScrollArea({
    required this.child,
    this.childOwnScroll = false,
    this.header,
    this.headerPadding,
    this.onRefresh,
  });

  final Widget child;

  /// true 时不再包裹 SingleChildScrollView（页面自带滚动体）。
  final bool childOwnScroll;

  final Widget? header;
  final EdgeInsetsGeometry? headerPadding;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final rc = context.readerColors;
    final wide = MediaQuery.sizeOf(context).width >= 1024;
    final pagePadding = ReaderPageScaffold.contentPaddingOf(context);
    final hosted = MobileShellScope.isHosted(context);
    final shellTop =
        hosted ? MobileShellScope.overlayInsetsOf(context).top : 0.0;
    final Widget scroll;
    if (childOwnScroll) {
      scroll = child;
    } else {
      scroll = SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: pagePadding,
        child: child,
      );
    }
    final maskedScroll = MobileContentTopFade(
      enabled: hosted && header == null && shellTop > 0,
      child: scroll,
    );
    final effectiveHeaderPadding =
        headerPadding ??
        EdgeInsets.fromLTRB(wide ? 32 : 24, 24, wide ? 32 : 0, 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null)
          Padding(
            padding:
                shellTop > 0
                    ? effectiveHeaderPadding.add(EdgeInsets.only(top: shellTop))
                    : effectiveHeaderPadding,
            child: header!,
          ),
        Expanded(
          child: RefreshIndicator(
            strokeWidth: 2.5,
            color: rc.reading,
            onRefresh: onRefresh ?? () async {},
            child: maskedScroll,
          ),
        ),
      ],
    );
  }
}

/// 管理页无权限兜底视图（页签对非管理员隐藏，直接访问路由时展示）。
class _ReaderAdminForbidden extends StatelessWidget {
  const _ReaderAdminForbidden();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: context.readerColors.surface,
      body: Center(
        child: ReaderEmptyState(
          title: l10n.readerMetadataManagement,
          subtitle: l10n.readerManageHint,
          icon: Icons.admin_panel_settings_outlined,
        ),
      ),
    );
  }
}

/// 等宽数字（列表编号、百分比等）。
class ReaderTabularFigures extends StatelessWidget {
  const ReaderTabularFigures({
    required this.text,
    this.color,
    this.fontSize,
    super.key,
  });

  final String text;
  final Color? color;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: color ?? context.readerColors.onSurfaceVariant,
        fontSize: fontSize ?? 12,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
