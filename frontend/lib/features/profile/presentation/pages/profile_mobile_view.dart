part of 'profile_page.dart';

/// 个人中心托管移动形态（样例 ProfilePage）：模块横幅 + 分组行；
/// 全部二级视图均为环境皮肤原生移动形态（个人信息/外观/安全/会话/
/// 通知偏好/服务器/关于），不再复用桌面工位面板。
enum _MobileProfileSection {
  account,
  appearance,
  security,
  notifications,
  server,
  storage,
  services,
  weather,
  backdrop,
  about;

  static _MobileProfileSection parse(String? value) => switch (value) {
    'storage' => _MobileProfileSection.storage,
    'services' => _MobileProfileSection.services,
    'weather' => _MobileProfileSection.weather,
    'backdrop' => _MobileProfileSection.backdrop,
    'appearance' => _MobileProfileSection.appearance,
    'security' => _MobileProfileSection.security,
    'notifications' => _MobileProfileSection.notifications,
    'server' => _MobileProfileSection.server,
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
  bool _navigatingBack = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSection;
    if (initial != null && initial.isNotEmpty) {
      _section = _MobileProfileSection.parse(initial);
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
      setState(() {
        _navigatingBack = _section != null && next == null;
        _section = next;
      });
    }
  }

  void _openSection(_MobileProfileSection section) {
    setState(() {
      _navigatingBack = false;
      _section = section;
    });
  }

  void _returnToRoot() {
    setState(() {
      _navigatingBack = true;
      _section = null;
    });
  }

  String _sectionTitle(AppLocalizations l10n, _MobileProfileSection section) =>
      switch (section) {
        _MobileProfileSection.account => l10n.profileRowAccountInfo,
        _MobileProfileSection.appearance => l10n.profileRowTheme,
        _MobileProfileSection.security => l10n.profileGroupSecurity,
        _MobileProfileSection.notifications => l10n.profileRowNotifications,
        _MobileProfileSection.server => l10n.profileRowServer,
        _MobileProfileSection.storage => l10n.desktopStorage,
        _MobileProfileSection.services => l10n.desktopConnectedServices,
        _MobileProfileSection.weather => l10n.weatherSettingsTitle,
        _MobileProfileSection.backdrop => l10n.desktopBackdropLibrary,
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
    final email = user?.email ?? l10n.profileEmailNotSet;
    final role = user?.role ?? 'MEMBER';
    final avatarUrl = user?.avatarUrl;
    final roleLabel = switch (role) {
      'SUPER_ADMIN' => l10n.profileRoleSuperAdmin,
      'ADMIN' => l10n.profileRoleAdmin,
      _ => l10n.profileRoleMember,
    };
    final activeKey = ValueKey<String>(_section?.name ?? 'root');
    final headerTitle =
        _section == null ? displayName : _sectionTitle(l10n, _section!);
    final headerSubtitle =
        _section == null ? '$email · $roleLabel' : displayName;
    return ModuleEntryRefreshListener(
      modulePath: '/profile',
      onRefresh: _invalidateCachedFeeds,
      child: PopScope(
        // 账户子视图（资料/通知/2FA/会话…）是页内状态不是路由：一次侧滑先关
        // 子视图，再一次才离开账户页。判据与页头返回钮同一条。
        canPop: _section == null,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          _returnToRoot();
        },
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 650),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MobileModuleHeader(
                      title: headerTitle,
                      subtitle: headerSubtitle,
                      onBack: () {
                        if (_section != null) {
                          _returnToRoot();
                          return;
                        }
                        Navigator.of(context).maybePop();
                      },
                      actions: [
                        _ProfileAvatarChip(
                          avatarUrl: avatarUrl,
                          name: displayName,
                          semanticLabel: l10n.profileRowAccountInfo,
                          onTap:
                              () => _openSection(_MobileProfileSection.account),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                    Expanded(
                      child: ClipRect(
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
                          layoutBuilder: excludeExitingSemanticsStack,
                          transitionBuilder: (child, animation) {
                            final isIncoming = child.key == activeKey;
                            final dx =
                                isIncoming
                                    ? (_navigatingBack ? -0.12 : 0.12)
                                    : (_navigatingBack ? 0.12 : -0.12);
                            return FadeTransition(
                              opacity: animation,
                              alwaysIncludeSemantics: true,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: Offset(dx, 0),
                                  end: Offset.zero,
                                ).animate(
                                  CurvedAnimation(
                                    parent: animation,
                                    curve: MotionToken.curve,
                                  ),
                                ),
                                child: child,
                              ),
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
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 分组行列表（样例 notif-toggle-row 结构 + 分组眉标）。
  Widget _buildGroupList(BuildContext context, AppLocalizations l10n) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        _PmGroupLabel(l10n.profileGroupAppearance),
        _PmRow(
          icon: Icons.palette_outlined,
          label: l10n.profileRowTheme,
          subtitle: l10n.profileSectionAppearanceSubtitle,
          onTap: () => _openSection(_MobileProfileSection.appearance),
        ),
        _PmRow(
          icon: Icons.wallpaper_rounded,
          label: l10n.desktopBackdropLibrary,
          subtitle: l10n.desktopBackdropPresentation,
          onTap: () => _openSection(_MobileProfileSection.backdrop),
        ),
        _PmRow(
          icon: Icons.cloud_outlined,
          label: l10n.weatherSettingsTitle,
          subtitle: l10n.weatherSettingsSubtitle,
          onTap: () => _openSection(_MobileProfileSection.weather),
        ),
        _PmGroupLabel(l10n.profileGroupSecurity),
        _PmRow(
          icon: Icons.person_outline_rounded,
          label: l10n.profileRowAccountInfo,
          subtitle: l10n.profileAccountSubtitle,
          onTap: () => _openSection(_MobileProfileSection.account),
        ),
        _PmRow(
          icon: Icons.shield_outlined,
          label: l10n.profileRowSecurity,
          subtitle: l10n.profileSectionSecuritySubtitle,
          onTap: () => _openSection(_MobileProfileSection.security),
        ),
        _PmRow(
          icon: Icons.notifications_outlined,
          label: l10n.profileRowNotifications,
          subtitle: l10n.profileSectionNotificationsSubtitle,
          onTap: () => _openSection(_MobileProfileSection.notifications),
        ),
        _PmGroupLabel(l10n.profileGroupServer),
        _PmRow(
          icon: Icons.dns_outlined,
          label: l10n.profileRowServer,
          subtitle: l10n.profileSectionServerSubtitle,
          onTap: () => _openSection(_MobileProfileSection.server),
        ),
        _PmRow(
          icon: Icons.storage_rounded,
          label: l10n.desktopStorage,
          subtitle: l10n.desktopStorageCloudTitle,
          onTap: () => _openSection(_MobileProfileSection.storage),
        ),
        _PmRow(
          icon: Icons.link_rounded,
          label: l10n.desktopConnectedServices,
          subtitle: l10n.musicPlatformLoginTitle,
          onTap: () => _openSection(_MobileProfileSection.services),
        ),
        _PmGroupLabel(l10n.profileGroupAbout),
        _PmRow(
          icon: Icons.info_outline_rounded,
          label: l10n.profileRowAbout,
          subtitle: l10n.profileSectionAboutSubtitle,
          onTap: () => _openSection(_MobileProfileSection.about),
        ),
        const SizedBox(height: 28),
        _PmSignOutButton(
          onTap: () => unawaited(_confirmSignOut(context, ref, l10n)),
        ),
        const SizedBox(height: 18),
        Center(
          child: Text(
            l10n.profileFooterTag,
            style: TextStyle(
              fontSize: AppTypography.labelNano,
              color: context.env.inkFaint,
            ),
          ),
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
      _MobileProfileSection.security => const _PmSecuritySection(),
      _MobileProfileSection.notifications => const _PmNotificationsSection(),
      _MobileProfileSection.server => const _PmServerSection(),
      _MobileProfileSection.storage => const _PmStorageSection(),
      _MobileProfileSection.services => const _PmServicesSection(),
      _MobileProfileSection.weather => const _PmWeatherSection(),
      _MobileProfileSection.backdrop => const _PmBackdropSection(),
      _MobileProfileSection.about => const _PmAboutSection(),
    };
  }
}

// ── 通用件 ─────────────────────────────────────────────────────────────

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

/// 设置行（样例 `.notif-toggle-row`）：图标舱 + 标题/副题 + 尾部槽
/// （chevron/开关/自定义），尺寸与字号按该类的最终声明取值。
class _PmRow extends StatelessWidget {
  const _PmRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final color = context.env.accentInk;
    // InkWell 自带 onTap 语义节点，行内标题/副题文本即读屏标签，
    // 这里不再叠加 Semantics，避免同一行出现两个可聚焦节点。
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.env.line07)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.env.settingIconBg,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: AppTypography.labelSmall,
                        fontWeight: FontWeight.w600,
                        color: context.env.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.labelNano,
                        color: context.env.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 10),
                trailing!,
              ] else if (onTap != null)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: context.env.inkFaint,
                ),
            ],
          ),
        ),
      ),
    );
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

/// 退出登录（样例 sign-out：整宽描边钮）。
class _PmSignOutButton extends StatelessWidget {
  const _PmSignOutButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: context.env.statusDanger,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: context.env.statusDanger.withValues(alpha: 0.22),
          ),
        ),
      ),
      child: Text(
        AppLocalizations.of(context).coreSignOut,
        style: const TextStyle(
          fontSize: AppTypography.labelMedium,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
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

/// 酸绿主按钮（样例 accent-square-btn）。
class _PmPrimaryButton extends StatelessWidget {
  const _PmPrimaryButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: context.env.accent,
        foregroundColor: context.env.onAccent,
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
