part of 'profile_page.dart';

/// 个人中心托管移动形态（对齐移动 Settings 原型）：模块横幅 + 分组行；
/// 全部二级视图均为环境皮肤原生移动形态（个人信息/外观/安全/会话/
/// 通知偏好/服务器/关于），不再复用桌面工位面板。
enum _MobileProfileSection {
  account,
  appearance,
  backdrop,
  weather,
  security,
  notifications,
  storage,
  services,
  about;

  /// 解析深链参数，保留独立天气设置分区（对齐原型 Settings.tsx:28-76）。
  static _MobileProfileSection parse(String? value) => switch (value) {
    'storage' => _MobileProfileSection.storage,
    'services' => _MobileProfileSection.services,
    'weather' => _MobileProfileSection.weather,
    'backdrop' => _MobileProfileSection.backdrop,
    'appearance' => _MobileProfileSection.appearance,
    'security' => _MobileProfileSection.security,
    'notifications' => _MobileProfileSection.notifications,
    'server' => _MobileProfileSection.account,
    'about' => _MobileProfileSection.about,
    _ => _MobileProfileSection.account,
  };
}

class ProfileMobileView extends ConsumerStatefulWidget {
  const ProfileMobileView({super.key, this.initialSection});

  final String? initialSection;

  @override
  ConsumerState<ProfileMobileView> createState() => _ProfileMobileViewState();
}

class _ProfileMobileViewState extends ConsumerState<ProfileMobileView> {
  _MobileProfileSection? _section;
  final ScrollController _nestedScrollController = ScrollController();
  final ScrollController _railScrollController = ScrollController();

  bool _openedDirectSection = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSection;
    if (initial != null && initial.isNotEmpty) {
      _section = _MobileProfileSection.parse(initial);
      _openedDirectSection = true;
    }
  }

  @override
  void dispose() {
    _nestedScrollController.dispose();
    _railScrollController.dispose();
    super.dispose();
  }

  /// 切换设置主列表与子分区时复位外层滚动偏移，避免子页首行落到悬浮顶栏下方。
  void _resetScrollToTop() {
    if (_nestedScrollController.hasClients) {
      _nestedScrollController.jumpTo(0);
    }
  }

  @override
  void didUpdateWidget(ProfileMobileView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSection != widget.initialSection) {
      final next =
          widget.initialSection?.isNotEmpty == true
              ? _MobileProfileSection.parse(widget.initialSection)
              : null;
      _resetScrollToTop();
      setState(() {
        _section = next;
        _openedDirectSection = next != null;
      });
    }
  }

  void _openSection(_MobileProfileSection section) {
    _resetScrollToTop();
    setState(() {
      _section = section;
      _openedDirectSection = false;
    });
  }

  void _returnToRoot() {
    _resetScrollToTop();
    setState(() {
      _section = null;
      _openedDirectSection = false;
    });
  }

  String _sectionTitle(AppLocalizations l10n, _MobileProfileSection section) =>
      switch (section) {
        _MobileProfileSection.account => l10n.profileRowAccountInfo,
        _MobileProfileSection.appearance => l10n.profileRowTheme,
        _MobileProfileSection.backdrop => l10n.desktopBackdropLibrary,
        _MobileProfileSection.weather => l10n.weatherSettingsTitle,
        _MobileProfileSection.security => l10n.profileGroupSecurity,
        _MobileProfileSection.notifications => l10n.profileRowNotifications,
        _MobileProfileSection.storage => l10n.desktopStorage,
        _MobileProfileSection.services => l10n.desktopConnectedServices,
        _MobileProfileSection.about => l10n.profileRowAbout,
      };

  /// 进入账户空间时作废两份 keepAlive 数据源：会话列表与通知类型字典。
  ///
  /// 外观/语言/字号偏好不在此列，它们已由 preference_sync_handler 的推送路径
  /// 同步，再挂一次进入刷新就是重复控制；两步验证状态是 autoDispose，分区打开
  /// 时自会取新。这里只作废、不主动发请求：账户子视图是页内状态，未被监听时
  /// invalidate 仅清缓存，等下一次打开分区再取新值。
  void _invalidateCachedFeeds() {
    ref.invalidate(userSessionsProvider);
    ref.invalidate(notificationTypesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final user = ref.watch(authSessionProvider).value?.user;
    final displayName =
        user?.displayName ?? user?.username ?? l10n.profileUnknownUser;
    final role = user?.role ?? 'MEMBER';
    final roleLabel = switch (role) {
      'SUPER_ADMIN' => l10n.profileRoleSuperAdmin,
      'ADMIN' => l10n.profileRoleAdmin,
      _ => l10n.profileRoleMember,
    };
    final size = MediaQuery.sizeOf(context);
    // 对齐原型 settings.css & useLayout.ts：仅平板（短边 >= 700）开启 `.m-set-wide` 双栏布局。
    final twoPane = ResponsiveBreakpoints.isTabletViewport(size);
    final effectiveSection =
        twoPane ? (_section ?? _MobileProfileSection.appearance) : _section;
    final activeKey = ValueKey<String>(effectiveSection?.name ?? 'root');
    final headerTitle =
        !twoPane && effectiveSection != null
            ? _sectionTitle(l10n, effectiveSection)
            : l10n.desktopNavSettings;
    final headerSubtitle = '$displayName · $roleLabel';
    return ModuleEntryRefreshListener(
      modulePath: '/profile',
      onRefresh: _invalidateCachedFeeds,
      child: PopScope(
        // 对齐原型 Settings.tsx:46-48：经深链直达（direct: true，如账户资料/天气设置）
        // 时返回直接关闭设置层；从设置主列表点入子分区时先退回主列表。
        canPop: twoPane || _section == null || _openedDirectSection,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          _returnToRoot();
        },
        child: Builder(
          builder: (context) {
            final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
            final tabletPad = (size.width * 0.04).clamp(28.0, 52.0);
            final scaffoldBody = Scaffold(
              backgroundColor:
                  isTablet
                      ? TabletV2Tokens.of(context).pageBg
                      : Colors.transparent,
              body: MobileOverlayScaffold(
                title: headerTitle,
                subtitle: headerSubtitle,
                scrollResetKey: effectiveSection,
                headerHorizontalPadding:
                    twoPane
                        ? ((size.width - 1120.0) / 2.0 + tabletPad).clamp(
                          tabletPad,
                          400.0,
                        )
                        : null,
                onBack: () {
                  if (!twoPane && _section != null && !_openedDirectSection) {
                    _returnToRoot();
                    return;
                  }
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/portal');
                  }
                },
                bodyBuilder:
                    (context, topInset) => Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: twoPane ? 1120 : 650,
                        ),
                        child:
                            twoPane
                                // 平板双栏不再套 NestedScrollView：左右两栏各自在 topInset 下方独立滚动，
                                // 滚动右栏详情时左侧身份栏与分区导航始终稳定锚定，不被顶栏遮挡。
                                ? Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    tabletPad,
                                    topInset + 14,
                                    tabletPad,
                                    0,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      SizedBox(
                                        width: 272,
                                        child: _buildGroupList(
                                          context,
                                          l10n,
                                          selectedSection: effectiveSection,
                                        ),
                                      ),
                                      const SizedBox(width: 24),
                                      Expanded(
                                        child: KeyedSubtree(
                                          key: activeKey,
                                          child: _buildSectionBody(
                                            context,
                                            l10n,
                                            effectiveSection!,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                                : NestedScrollView(
                                  controller: _nestedScrollController,
                                  headerSliverBuilder:
                                      (context, _) => [
                                        SliverToBoxAdapter(
                                          child: SizedBox(height: topInset),
                                        ),
                                      ],
                                  body: ClipRect(
                                    child: AnimatedSwitcher(
                                      duration: MotionToken.reduced(
                                        context,
                                        MotionToken.pageSwitch,
                                      ),
                                      reverseDuration: MotionToken.reduced(
                                        context,
                                        MotionToken.fast,
                                      ),
                                      switchInCurve: MotionToken.curve,
                                      switchOutCurve: MotionToken.curveIn,
                                      layoutBuilder:
                                          excludeExitingSemanticsStack,
                                      transitionBuilder: (child, animation) {
                                        return FadeTransition(
                                          opacity: animation,
                                          alwaysIncludeSemantics: true,
                                          child: child,
                                        );
                                      },
                                      child: KeyedSubtree(
                                        key: activeKey,
                                        child:
                                            _section == null
                                                ? _buildGroupList(context, l10n)
                                                : _buildSectionBody(
                                                  context,
                                                  l10n,
                                                  _section!,
                                                ),
                                      ),
                                    ),
                                  ),
                                ),
                      ),
                    ),
              ),
            );
            return isTablet
                ? BackdropVisualScope(
                  data: BackdropVisualData.inactive,
                  child: scaffoldBody,
                )
                : MobilePageSurface(child: scaffoldBody);
          },
        ),
      ),
    );
  }

  /// 设置主列表（严格对齐原型 `Settings.tsx:34-45`：无框 `.m-set-id` 身份栏 +
  /// 单张 `.m-card` 内 8 项纯标题导航行 + 第二张 `.m-card` 仅含「退出登录」行）。
  Widget _buildGroupList(
    BuildContext context,
    AppLocalizations l10n, {
    _MobileProfileSection? selectedSection,
  }) {
    final user = ref.watch(authSessionProvider).value?.user;
    final displayName =
        user?.displayName ?? user?.username ?? l10n.profileUnknownUser;
    final username = user?.username ?? '';
    final role = user?.role ?? 'MEMBER';
    final roleLabel = switch (role) {
      'SUPER_ADMIN' => l10n.profileRoleSuperAdmin,
      'ADMIN' => l10n.profileRoleAdmin,
      _ => l10n.profileRoleMember,
    };
    final isWide = selectedSection != null;
    // 平板双栏态下左轨必须独立持有 ScrollController 且关闭 primary，避免与右栏共同抢占
    // NestedScrollView 的单一 PrimaryScrollController。
    return ListView(
      controller: isWide ? _railScrollController : null,
      primary: isWide ? false : null,
      padding: EdgeInsets.fromLTRB(
        isWide ? 0 : 20,
        8,
        isWide ? 0 : 20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _PmIdentityCard(
          avatarUrl: user?.avatarUrl,
          displayName: displayName,
          username: username,
          roleLabel: roleLabel,
        ),
        MobileSettingsGroupCard(
          showDividers: !isWide,
          padding:
              isWide
                  ? const EdgeInsets.symmetric(vertical: 6)
                  : EdgeInsets.zero,
          children: [
            _PmRow(
              icon: Icons.person_outline_rounded,
              label: l10n.profileRowAccountInfo,
              selected: selectedSection == _MobileProfileSection.account,
              sidebarRail: isWide,
              showChevron: !isWide,
              showDivider: false,
              onTap: () => _openSection(_MobileProfileSection.account),
            ),
            _PmRow(
              icon: Icons.palette_outlined,
              label: l10n.desktopAppearance,
              selected:
                  selectedSection == _MobileProfileSection.appearance ||
                  selectedSection == _MobileProfileSection.weather,
              sidebarRail: isWide,
              showChevron: !isWide,
              showDivider: false,
              onTap: () => _openSection(_MobileProfileSection.appearance),
            ),
            _PmRow(
              icon: Icons.wallpaper_rounded,
              label: l10n.desktopBackdropLibrary,
              selected: selectedSection == _MobileProfileSection.backdrop,
              sidebarRail: isWide,
              trailing: const _PmBackdropLiveDot(),
              showChevron: !isWide,
              showDivider: false,
              onTap: () => _openSection(_MobileProfileSection.backdrop),
            ),
            _PmRow(
              icon: Icons.notifications_outlined,
              label: l10n.notificationTitle,
              selected: selectedSection == _MobileProfileSection.notifications,
              sidebarRail: isWide,
              showChevron: !isWide,
              showDivider: false,
              onTap: () => _openSection(_MobileProfileSection.notifications),
            ),
            _PmRow(
              icon: Icons.shield_outlined,
              label: l10n.profileGroupSecurity,
              selected: selectedSection == _MobileProfileSection.security,
              sidebarRail: isWide,
              showChevron: !isWide,
              showDivider: false,
              onTap: () => _openSection(_MobileProfileSection.security),
            ),
            _PmRow(
              icon: Icons.storage_rounded,
              label: l10n.desktopStorage,
              selected: selectedSection == _MobileProfileSection.storage,
              sidebarRail: isWide,
              showChevron: !isWide,
              showDivider: false,
              onTap: () => _openSection(_MobileProfileSection.storage),
            ),
            _PmRow(
              icon: Icons.link_rounded,
              label: l10n.desktopConnectedServices,
              selected: selectedSection == _MobileProfileSection.services,
              sidebarRail: isWide,
              showChevron: !isWide,
              showDivider: false,
              onTap: () => _openSection(_MobileProfileSection.services),
            ),
            _PmRow(
              icon: Icons.info_outline_rounded,
              label: l10n.profileRowAbout,
              selected: selectedSection == _MobileProfileSection.about,
              sidebarRail: isWide,
              showChevron: !isWide,
              showDivider: false,
              onTap: () => _openSection(_MobileProfileSection.about),
            ),
          ],
        ),
        const SizedBox(height: 16),
        MobileSettingsGroupCard(
          showDividers: false,
          padding:
              isWide
                  ? const EdgeInsets.symmetric(vertical: 4)
                  : EdgeInsets.zero,
          children: [
            _PmRow(
              icon: Icons.logout_rounded,
              label: l10n.coreSignOut,
              sidebarRail: isWide,
              danger: true,
              showChevron: false,
              showDivider: false,
              onTap: () => unawaited(_confirmSignOut(context, ref, l10n)),
            ),
          ],
        ),
      ],
    );
  }

  /// 退出登录是破坏性操作：与桌面端一样需要二次确认，误触不该直接踢出账号。
  Future<void> _confirmSignOut(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.coreSignOutConfirmTitle,
      message: l10n.coreSignOutConfirmMessage,
      confirmLabel: l10n.coreSignOut,
      destructive: true,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    await ref.read(authSessionProvider.notifier).clearSession();
  }

  Widget _buildSectionBody(
    BuildContext context,
    AppLocalizations l10n,
    _MobileProfileSection section,
  ) {
    return switch (section) {
      _MobileProfileSection.account => const _PmAccountSection(),
      _MobileProfileSection.appearance => const _PmAppearanceSection(),
      _MobileProfileSection.backdrop => const _PmBackdropSection(),
      _MobileProfileSection.weather => const _PmWeatherSection(),
      _MobileProfileSection.security => const _PmSecuritySection(),
      _MobileProfileSection.notifications => const _PmNotificationsSection(),
      _MobileProfileSection.storage => const _PmStorageSection(),
      _MobileProfileSection.services => const _PmServicesSection(),
      _MobileProfileSection.about => const _PmAboutSection(),
    };
  }
}

// ── 通用件 ─────────────────────────────────────────────────────────────

/// 平板双栏右栏已由父级施加外边距，子分区自身不再叠加 20px 内缩，避免与顶栏错位。
double _pmSectionHPad(BuildContext context) =>
    ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context))
        ? 0.0
        : 20.0;

/// 分组眉标（样例 `.notif-group`）。
class _PmGroupLabel extends StatelessWidget {
  const _PmGroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 4),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: AppTypography.labelNano,
          // 样例浅态第 5 层给 `.notif-group` 的 line-height: 1.45 在两极性都成立
          // （暗态没有任何规则声明行高），字号则两态都是 9px。
          height: 1.45,
          letterSpacing: 1.5,
          fontWeight: FontWeight.w700,
          color: context.env.groupLabelInk,
        ),
      ),
    );
  }
}

/// 设置顶部身份卡（原型 `.m-set-id`：无框 56px 头像 + 17px 粗体昵称 + 12px 身份副题）。
class _PmIdentityCard extends StatelessWidget {
  const _PmIdentityCard({
    required this.avatarUrl,
    required this.displayName,
    required this.username,
    required this.roleLabel,
  });

  final String? avatarUrl;
  final String displayName;
  final String username;
  final String roleLabel;

  String _initials(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first.characters.first}${parts.last.characters.first}'
          .toUpperCase();
    }
    return trimmed.characters.take(2).toString().toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final meta = username.isNotEmpty ? '@$username · $roleLabel' : roleLabel;
    // 对齐原型 `settings.css:6-7` `.m-set-id`：无框 56px 头像 + 17px 粗体昵称 + 12px 身份副题。
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 16),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: env.avatarBg,
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child:
                avatarUrl != null && avatarUrl!.isNotEmpty
                    ? Image.network(
                      avatarUrl!,
                      fit: BoxFit.cover,
                      width: 56,
                      height: 56,
                      cacheWidth:
                          (56 * MediaQuery.devicePixelRatioOf(context)).round(),
                      cacheHeight:
                          (56 * MediaQuery.devicePixelRatioOf(context)).round(),
                      errorBuilder:
                          (_, _, _) => Text(
                            _initials(displayName),
                            style: TextStyle(
                              fontSize: AppTypography.titleLarge,
                              fontWeight: FontWeight.w700,
                              color: env.avatarFg,
                            ),
                          ),
                    )
                    : Text(
                      _initials(displayName),
                      style: TextStyle(
                        fontSize: AppTypography.titleLarge,
                        fontWeight: FontWeight.w700,
                        color: env.avatarFg,
                      ),
                    ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.titleMedium,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: env.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodySmall,
                    color: env.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 设置行（对齐原型 `settings.css:16-26` `.m-set-row`）：
/// 34×34 圆角 11 图标舱 + 14px 标题（可选 12px 副题）+ 尾部槽 + 可选 chevron。
class _PmRow extends StatelessWidget {
  const _PmRow({
    required this.icon,
    required this.label,
    this.subtitle = '',
    this.onTap,
    this.trailing,
    this.selected = false,
    this.sidebarRail = false,
    this.danger = false,
    this.showChevron = true,
    this.showDivider = true,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool selected;
  final bool sidebarRail;
  final bool danger;
  final bool showChevron;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final tb = TabletV2Tokens.of(context);
    final fg =
        danger ? env.statusDanger : (sidebarRail ? tb.panelInk : env.ink);
    final iconBg =
        sidebarRail && selected
            ? tb.btnAccent
            : (danger
                ? env.statusDanger.withValues(alpha: 0.12)
                : env.ink.withValues(alpha: 0.08));
    final iconFg = sidebarRail && selected ? tb.btnAccentInk : fg;

    if (sidebarRail) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: MotionToken.reduced(context, MotionToken.fast),
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? tb.selFill : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: MotionToken.reduced(context, MotionToken.fast),
                    width: 3,
                    height: selected ? 18 : 0,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: tb.progAccent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: _buildPmRowIcon(icon, iconFg),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.titleSmall,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color:
                            danger
                                ? env.statusDanger
                                : (selected ? tb.panelInk : tb.panelInk2),
                      ),
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? env.surfaceTint : null,
          border:
              !showDivider
                  ? null
                  : Border(bottom: BorderSide(color: env.line07)),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(11),
              ),
              child: _buildPmRowIcon(icon, fg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: AppTypography.titleSmall,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.bodySmall,
                        color: env.inkMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            if (showChevron && onTap != null && !danger) ...[
              const SizedBox(width: 8),
              OmniIcon(icon: OmniIcons.chevron, size: 16, color: env.inkMuted),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPmRowIcon(IconData icon, Color color) {
    final vector = switch (icon) {
      Icons.palette_outlined => OmniIcons.sparkle,
      Icons.wallpaper_rounded => OmniIcons.image,
      Icons.person_outline_rounded => OmniIcons.user,
      Icons.shield_outlined || Icons.verified_user_outlined => OmniIcons.shield,
      Icons.notifications_outlined ||
      Icons.notifications_active_outlined => OmniIcons.bell,
      Icons.storage_rounded => OmniIcons.cloud,
      Icons.wb_sunny_outlined => OmniIcons.sun,
      Icons.link_rounded => OmniIcons.link,
      Icons.info_outline_rounded => OmniIcons.info,
      Icons.password_rounded || Icons.key_outlined => OmniIcons.key,
      Icons.density_medium_rounded => OmniIcons.list,
      Icons.motion_photos_off_outlined => OmniIcons.sparkle,
      Icons.vibration_rounded => OmniIcons.bell,
      Icons.logout_rounded => OmniIcons.logout,
      Icons.library_music_outlined ||
      Icons.music_note_outlined => OmniIcons.music,
      Icons.visibility_outlined => OmniIcons.eye,
      _ => null,
    };
    if (vector != null) {
      return OmniIcon(icon: vector, size: 18, color: color);
    }
    return Icon(icon, size: 18, color: color);
  }
}

/// 酸绿小开关（样例 env-switch 的共享件薄封装）。
class _PmSwitch extends StatelessWidget {
  const _PmSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MobileEnvSwitch(value: value, onChanged: onChanged);
  }
}

/// 环境描边次按钮，用于不改变主任务层级的设置动作。
class _PmSecondaryButton extends StatelessWidget {
  const _PmSecondaryButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: context.env.ink,
        minimumSize: const Size.fromHeight(44),
        side: BorderSide(color: context.env.line12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: AppTypography.labelSmall,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// 酸绿主按钮（样例 accent-square-btn；禁用态压低背景与前景对比度保持清晰可读）。
class _PmPrimaryButton extends StatelessWidget {
  const _PmPrimaryButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: env.accent,
        foregroundColor: env.onAccent,
        disabledBackgroundColor: env.accent.withValues(alpha: 0.28),
        disabledForegroundColor: env.onAccent.withValues(alpha: 0.55),
        minimumSize: const Size.fromHeight(46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: AppTypography.labelMedium,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 动态壁纸启用时在 Backdrop 行尾显示酸绿状态灯。
class _PmBackdropLiveDot extends ConsumerWidget {
  const _PmBackdropLiveDot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 仅在壁纸控制器已初始化时读取状态，避免在隔离测试中隐式触发本地数据库创建。
    if (!ref.exists(appBackdropControllerProvider)) {
      return const SizedBox.shrink();
    }
    final backdropState =
        ref.watch(appBackdropControllerProvider).asData?.value;
    final enabled = backdropState?.settings.enabled == true;
    if (!enabled) {
      return const SizedBox.shrink();
    }
    return Container(
      width: 8,
      height: 8,
      margin: const EdgeInsets.only(right: 4),
      decoration: BoxDecoration(
        color: context.env.accent,
        shape: BoxShape.circle,
      ),
    );
  }
}
