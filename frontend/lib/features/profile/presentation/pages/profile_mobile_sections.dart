// 个人中心二级分区：安全与会话、通知偏好、服务器、关于。
//
// 与 profile_mobile_view.dart 同属 profile_page.dart 这一个 library，
// 因此直接复用其中的 _PmGroupLabel/_PmRow/_PmSwitch 等私有控件，
// 不需要把它们转正。
part of 'profile_page.dart';

/// 将服务端 ISO 时间格式化为可读相对时间；无法解析时原样兜底。
String _formatRelativeSessionTime(AppLocalizations l10n, String raw) {
  final parsed = DateTime.tryParse(raw.trim());
  if (parsed == null) {
    return raw;
  }
  final local = parsed.toLocal();
  final diff = DateTime.now().difference(local);
  if (diff.isNegative || diff.inMinutes < 1) {
    return l10n.videoJustNow;
  }
  if (diff.inHours < 1) {
    return l10n.videoMinutesAgo(diff.inMinutes);
  }
  if (diff.inDays < 1) {
    return l10n.videoHoursAgo(diff.inHours);
  }
  if (diff.inDays < 30) {
    return l10n.videoDaysAgo(diff.inDays);
  }
  String two(int part) => part.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

/// 安全：修改密码（独立内联表单卡）+ 两步验证与备份码 + 活跃会话列表（对齐原型 SecuritySec）。
class _PmSecuritySection extends ConsumerStatefulWidget {
  const _PmSecuritySection();

  @override
  ConsumerState<_PmSecuritySection> createState() => _PmSecuritySectionState();
}

class _PmSecuritySectionState extends ConsumerState<_PmSecuritySection> {
  final _curCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _submittingPw = false;

  @override
  void dispose() {
    _curCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  int _passwordStrength(String value) {
    if (value.isEmpty) return 0;
    var score = 0;
    if (value.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(value)) score++;
    if (RegExp(r'\d').hasMatch(value)) score++;
    if (RegExp(r'[^\w]').hasMatch(value)) score++;
    return score.clamp(0, 4);
  }

  Future<void> _submitPassword() async {
    final l10n = AppLocalizations.of(context);
    final cur = _curCtrl.text;
    final next = _newCtrl.text;
    final confirm = _confirmCtrl.text;
    if (cur.isEmpty || next.length < 8 || next != confirm || next == cur) {
      return;
    }
    setState(() => _submittingPw = true);
    try {
      await ref
          .read(profileCommandServiceProvider)
          .changePassword(oldPassword: cur, newPassword: next);
      if (!mounted) return;
      _curCtrl.clear();
      _newCtrl.clear();
      _confirmCtrl.clear();
      showOmniFeedback(
        context,
        l10n.changePasswordSuccess,
        severity: OmniFeedbackSeverity.success,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.changePasswordFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) {
        setState(() => _submittingPw = false);
      }
    }
  }

  /// 撤销是网络写操作：先弹二次确认，列表回写与反馈都要先确认本页仍在，
  /// 不在 Element 已停用后触碰 ref 与 ScaffoldMessenger。
  Future<void> _revoke(String sessionId) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.profileRevokeSessionConfirm,
      message: l10n.profileRevokeSessionMessage,
      confirmLabel: l10n.profileSessionsRevoke,
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    try {
      await ref.read(profileCommandServiceProvider).revokeSession(sessionId);
      if (!mounted) {
        return;
      }
      ref.invalidate(userSessionsProvider);
      showOmniFeedback(context, l10n.profileSessionRevoked);
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.profileSessionRevokeFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Widget _buildPasswordField(
    BuildContext context, {
    required String label,
    required TextEditingController controller,
    Widget? footer,
  }) {
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w600,
              color: env.inkMuted,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            obscureText: true,
            onChanged: (_) => setState(() {}),
            style: TextStyle(fontSize: AppTypography.bodyLarge, color: env.ink),
            decoration: InputDecoration(
              hintText: '••••••••',
              hintStyle: TextStyle(color: env.ink40),
              filled: true,
              fillColor:
                  env.brightness == Brightness.dark
                      ? Colors.black.withValues(alpha: 0.22)
                      : env.surfaceTint,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: env.line12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: env.line12),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: env.accentInk, width: 1.5),
              ),
            ),
          ),
          if (footer != null) ...[const SizedBox(height: 6), footer],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final sessions = ref.watch(userSessionsProvider);
    final sessionList = sessions.asData?.value ?? const <UserSession>[];
    final cur = _curCtrl.text;
    final next = _newCtrl.text;
    final confirm = _confirmCtrl.text;
    final strength = _passwordStrength(next);
    final sameAsCurrent = next.isNotEmpty && next == cur;
    final mismatch = confirm.isNotEmpty && next != confirm;
    final canSubmit =
        !_submittingPw &&
        cur.isNotEmpty &&
        next.length >= 8 &&
        strength >= 2 &&
        !sameAsCurrent &&
        next == confirm;
    final hPad = _pmSectionHPad(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        hPad,
        8,
        hPad,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        MobileSettingsGroupCard(
          title: l10n.profileRowChangePassword,
          showDividers: false,
          children: [
            _buildPasswordField(
              context,
              label: l10n.changePasswordOldPassword,
              controller: _curCtrl,
            ),
            _buildPasswordField(
              context,
              label: l10n.changePasswordNewPassword,
              controller: _newCtrl,
              footer:
                  next.isEmpty
                      ? null
                      : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              for (var i = 1; i <= 4; i++) ...[
                                Expanded(
                                  child: Container(
                                    height: 4,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(2),
                                      color:
                                          i <= strength
                                              ? (strength <= 1
                                                  ? env.statusDanger
                                                  : (strength == 2
                                                      ? env.statusWarning
                                                      : env.accent))
                                              : env.line15,
                                    ),
                                  ),
                                ),
                                if (i < 4) const SizedBox(width: 5),
                              ],
                            ],
                          ),
                          const SizedBox(height: 5),
                          Builder(
                            builder: (context) {
                              final isZh =
                                  Localizations.localeOf(
                                    context,
                                  ).languageCode ==
                                  'zh';
                              final levelLabel = switch (strength) {
                                <= 1 => isZh ? '密码强度：弱' : 'Strength: Weak',
                                2 => isZh ? '密码强度：中' : 'Strength: Fair',
                                3 => isZh ? '密码强度：强' : 'Strength: Good',
                                _ => isZh ? '密码强度：很强' : 'Strength: Strong',
                              };
                              final levelColor =
                                  strength <= 1
                                      ? env.statusDanger
                                      : (strength == 2
                                          ? env.statusWarning
                                          : env.accentInk);
                              return Text(
                                sameAsCurrent
                                    ? (isZh
                                        ? '新密码不能与当前密码相同'
                                        : 'New password must differ from current password')
                                    : next.length < 8
                                    ? l10n.changePasswordMinLength
                                    : levelLabel,
                                style: TextStyle(
                                  fontSize: AppTypography.labelSmall,
                                  color:
                                      sameAsCurrent
                                          ? env.statusDanger
                                          : next.length < 8
                                          ? env.inkMuted
                                          : levelColor,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
            ),
            _buildPasswordField(
              context,
              label: l10n.changePasswordConfirmNew,
              controller: _confirmCtrl,
              footer:
                  mismatch
                      ? Text(
                        l10n.changePasswordMismatch,
                        style: TextStyle(
                          fontSize: AppTypography.labelSmall,
                          color: env.statusDanger,
                        ),
                      )
                      : null,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: MobileBusyButton(
                label: l10n.profileChangePassword,
                primary: true,
                busy: _submittingPw,
                onPressed:
                    canSubmit ? () => unawaited(_submitPassword()) : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        MobileSettingsGroupCard(
          title: l10n.profileTwoFactorTitle,
          children: const [_PmTwoFactorRow()],
        ),
        const SizedBox(height: 22),
        if (sessions.isLoading)
          MobileSettingsGroupCard(
            title: l10n.profileRowSessions,
            padding: const EdgeInsets.all(16),
            showDividers: false,
            children: const [MobileSkeletonBlock(height: 56)],
          )
        else if (sessions.hasError)
          MobileSettingsGroupCard(
            title: l10n.profileRowSessions,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            showDividers: false,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    describeUserFacingError(
                      sessions.error!,
                      l10n: l10n,
                    ).displayMessage,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppTypography.labelSmall,
                      color: env.statusDanger,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => ref.invalidate(userSessionsProvider),
                    child: Text(
                      l10n.coreRetry,
                      style: TextStyle(color: env.accentInk),
                    ),
                  ),
                ],
              ),
            ],
          )
        else if (sessionList.isEmpty)
          MobileSettingsGroupCard(
            title: l10n.profileRowSessions,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            showDividers: false,
            children: [
              Center(
                child: Text(
                  l10n.profileSessionsEmpty,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: context.env.inkMuted,
                  ),
                ),
              ),
            ],
          )
        else
          MobileSettingsGroupCard(
            title: l10n.profileRowSessions,
            children: [
              for (final session in sessionList)
                _PmSessionRow(
                  session: session,
                  onRevoke:
                      session.current
                          ? null
                          : () => unawaited(_revoke(session.id)),
                ),
            ],
          ),
      ],
    );
  }
}

/// 两步验证行：状态副题 + 启用开关 + 开启后的备份码查看与重新生成入口。
class _PmTwoFactorRow extends ConsumerStatefulWidget {
  const _PmTwoFactorRow();

  @override
  ConsumerState<_PmTwoFactorRow> createState() => _PmTwoFactorRowState();
}

class _PmTwoFactorRowState extends ConsumerState<_PmTwoFactorRow> {
  /// 向导是模态流程：结束后先确认本页仍在，再回写 Element 绑定的 ref。
  Future<void> _runWizard(bool enabled) async {
    if (enabled) {
      await ProfileTwoFactorCard.showDisableWizard(context);
    } else {
      await ProfileTwoFactorCard.showEnableWizard(context);
    }
    if (!mounted) {
      return;
    }
    ref.invalidate(profileTwoFactorStatusProvider);
    ref.invalidate(profileTwoFactorBackupCodesProvider);
  }

  Future<void> _openBackupCodes() async {
    final disableRequested = await ProfileTwoFactorCard.showBackupCodesSheet(
      context,
    );
    if (!mounted) {
      return;
    }
    if (disableRequested == true) {
      await ProfileTwoFactorCard.showDisableWizard(context);
      if (!mounted) {
        return;
      }
    }
    ref.invalidate(profileTwoFactorStatusProvider);
    ref.invalidate(profileTwoFactorBackupCodesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(profileTwoFactorStatusProvider);
    return status.when(
      loading:
          () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: MobileSkeletonBlock(height: 44),
          ),
      error:
          (_, _) => _PmRow(
            icon: Icons.verified_user_outlined,
            label: l10n.profileTwoFactorTitle,
            subtitle: l10n.profileTwoFactorLoadFailed,
            onTap: () => ref.invalidate(profileTwoFactorStatusProvider),
          ),
      data: (value) {
        final subtitle =
            value.enabled
                ? l10n.profileTwoFactorEnabled
                : (value.required
                    ? l10n.profileTwoFactorRequiredBadge
                    : l10n.profileTwoFactorDisabled);
        return Column(
          children: [
            _PmRow(
              icon: Icons.verified_user_outlined,
              label: l10n.profileTwoFactorTitle,
              subtitle: subtitle,
              showDivider: value.enabled,
              showChevron: value.required && !value.enabled,
              onTap:
                  (value.required && !value.enabled)
                      ? () => unawaited(_runWizard(false))
                      : null,
              trailing:
                  (value.required && !value.enabled)
                      ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: context.env.accentInk.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n.profileTwoFactorRequiredBadge,
                          style: TextStyle(
                            fontSize: AppTypography.labelNano,
                            fontWeight: FontWeight.w800,
                            color: context.env.accentInk,
                          ),
                        ),
                      )
                      : MobileEnvSwitch(
                        value: value.enabled,
                        onChanged: (_) => unawaited(_runWizard(value.enabled)),
                      ),
            ),
            if (value.enabled)
              _PmBackupCodesEntryRow(
                onTap: () => unawaited(_openBackupCodes()),
              ),
          ],
        );
      },
    );
  }
}

/// 移动端 2FA 备份码查看与重生入口行。
class _PmBackupCodesEntryRow extends ConsumerWidget {
  const _PmBackupCodesEntryRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final backupStatus = ref.watch(profileTwoFactorBackupCodesProvider);
    final subtitle = backupStatus.when(
      loading: () => l10n.profileTwoFactorRegenerateAction,
      error: (_, _) => l10n.profileTwoFactorLoadFailed,
      data:
          (codes) => l10n.profileTwoFactorBackupRemaining(
            '${codes.remainingCount}',
            '${codes.totalCount}',
          ),
    );
    return _PmRow(
      icon: Icons.key_outlined,
      label: l10n.twoFactorEnrollBackupTitle,
      subtitle: subtitle,
      showDivider: false,
      onTap: onTap,
    );
  }
}

/// 会话行：设备名/平台 + IP·相对最近活跃时间 + 当前徽标或下线钮。
class _PmSessionRow extends StatelessWidget {
  const _PmSessionRow({required this.session, required this.onRevoke});

  final UserSession session;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title =
        session.deviceName?.isNotEmpty == true
            ? session.deviceName!
            : session.clientPlatform;
    final relativeTime = _formatRelativeSessionTime(l10n, session.lastActiveAt);
    final subtitle = '${session.clientPlatform} · $relativeTime';
    final env = context.env;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w600,
                          color: env.ink,
                        ),
                      ),
                    ),
                    if (session.current) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: env.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          l10n.profileSessionsCurrent,
                          style: TextStyle(
                            fontSize: AppTypography.labelNano,
                            fontWeight: FontWeight.w700,
                            color: env.onAccent,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: env.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (onRevoke != null) ...[
            const SizedBox(width: 10),
            MobilePressable(
              onTap: onRevoke,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: env.surfaceTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: env.line09),
                ),
                child: Text(
                  l10n.profileSessionsRevoke,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 通知偏好：总开关 + 声音/预览 + 类型开关（总开关关闭时灰显禁用下属项）。
class _PmNotificationsSection extends ConsumerStatefulWidget {
  const _PmNotificationsSection();

  @override
  ConsumerState<_PmNotificationsSection> createState() =>
      _PmNotificationsSectionState();
}

class _PmNotificationsSectionState
    extends ConsumerState<_PmNotificationsSection> {
  /// 控制器在失败时已把 state 回滚，这里只补失败反馈；
  /// 反馈要落回 ScaffoldMessenger，因此必须先确认本页仍在。
  Future<void> _save(NotificationPreferences next) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(notificationPreferencesProvider.notifier).save(next);
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.profileNotificationSaveFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final preferences = ref.watch(notificationPreferencesProvider);
    final types = ref.watch(notificationTypesProvider);
    final hPad = _pmSectionHPad(context);
    return preferences.when(
      loading:
          () => ListView(
            padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 24),
            children: const [
              MobileSkeletonBlock(height: 52),
              SizedBox(height: 12),
              MobileSkeletonBlock(height: 52),
              SizedBox(height: 12),
              MobileSkeletonBlock(height: 52),
            ],
          ),
      error:
          (error, _) => ListView(
            padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 24),
            children: [
              MobileSettingsGroupCard(
                title: l10n.profileNotificationSettings,
                padding: const EdgeInsets.all(18),
                showDividers: false,
                children: [
                  Text(
                    describeUserFacingError(error, l10n: l10n).displayMessage,
                    style: TextStyle(
                      fontSize: AppTypography.labelSmall,
                      color: context.env.statusDanger,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _PmSecondaryButton(
                    label: l10n.coreRetry,
                    onPressed:
                        () => ref.invalidate(notificationPreferencesProvider),
                  ),
                ],
              ),
            ],
          ),
      data: (prefs) {
        return ListView(
          padding: EdgeInsets.fromLTRB(
            hPad,
            8,
            hPad,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            MobileSettingsGroupCard(
              title: l10n.profileNotificationSettings,
              children: [
                _PmRow(
                  icon: Icons.notifications_active_outlined,
                  label: l10n.profileNotificationMasterSwitch,
                  subtitle: l10n.profileNotificationMasterSwitchHint,
                  showChevron: false,
                  showDivider: false,
                  trailing: _PmSwitch(
                    value: prefs.enabled,
                    onChanged:
                        (value) =>
                            unawaited(_save(prefs.copyWith(enabled: value))),
                  ),
                ),
                IgnorePointer(
                  ignoring: !prefs.enabled,
                  child: Opacity(
                    opacity: prefs.enabled ? 1 : 0.48,
                    alwaysIncludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _PmRow(
                          icon: Icons.music_note_outlined,
                          label: l10n.profileNotificationSound,
                          subtitle: l10n.profileNotificationSoundHint,
                          showChevron: false,
                          trailing: _PmSwitch(
                            value: prefs.sound,
                            onChanged:
                                (value) => unawaited(
                                  _save(prefs.copyWith(sound: value)),
                                ),
                          ),
                        ),
                        _PmRow(
                          icon: Icons.visibility_outlined,
                          label: l10n.profileNotificationPreview,
                          subtitle: l10n.profileNotificationPreviewHint,
                          showChevron: false,
                          trailing: _PmSwitch(
                            value: prefs.showPreview,
                            onChanged:
                                (value) => unawaited(
                                  _save(prefs.copyWith(showPreview: value)),
                                ),
                          ),
                        ),
                        _PmRow(
                          icon: Icons.campaign_outlined,
                          label: l10n.notificationForegroundToastToggle,
                          subtitle:
                              l10n.notificationForegroundToastToggleSubtitle,
                          showChevron: false,
                          trailing: _PmSwitch(
                            value: prefs.foregroundBanner,
                            onChanged:
                                (value) => unawaited(
                                  _save(
                                    prefs.copyWith(foregroundBanner: value),
                                  ),
                                ),
                          ),
                        ),
                        _PmRow(
                          icon: Icons.mail_outline_rounded,
                          label: l10n.profileNotificationEmail,
                          subtitle: l10n.profileNotificationEmailHint,
                          showChevron: false,
                          showDivider: false,
                          trailing: _PmSwitch(
                            value: prefs.emailNotification,
                            onChanged:
                                (value) => unawaited(
                                  _save(
                                    prefs.copyWith(emailNotification: value),
                                  ),
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            IgnorePointer(
              ignoring: !prefs.enabled,
              child: Opacity(
                opacity: prefs.enabled ? 1 : 0.48,
                alwaysIncludeSemantics: true,
                child: types.when(
                  loading:
                      () => const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: MobileSkeletonBlock(height: 56),
                      ),
                  error:
                      (_, _) => MobileSettingsGroupCard(
                        title: l10n.profileRowNotifications,
                        padding: const EdgeInsets.all(16),
                        showDividers: false,
                        children: [
                          Text(
                            l10n.profileNotificationTypesLoadFailed,
                            style: TextStyle(
                              fontSize: AppTypography.labelMicro,
                              color: context.env.inkMuted,
                            ),
                          ),
                        ],
                      ),
                  data:
                      (list) => MobileSettingsGroupCard(
                        title: l10n.profileRowNotifications,
                        children: [
                          for (final type in list)
                            _PmRow(
                              icon: Icons.campaign_outlined,
                              label: notificationTypeLabel(type.typeCode, l10n),
                              subtitle:
                                  notificationTypeDescription(
                                    type.typeCode,
                                    l10n,
                                  ) ??
                                  type.description ??
                                  type.typeCode,
                              showChevron: false,
                              showDivider: false,
                              trailing: _PmSwitch(
                                value: prefs.types[type.typeCode] ?? true,
                                onChanged:
                                    (value) => unawaited(
                                      _save(
                                        prefs.copyWith(
                                          types: {
                                            ...prefs.types,
                                            type.typeCode: value,
                                          },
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
          ],
        );
      },
    );
  }
}

/// 更换服务器：与桌面端同一流程 —— 确认后先清会话与已保存的服务端地址再进设置页。
/// 只跳转不清理会把旧凭据留在本机，新地址登录失败时也无从判断是旧配置还是新配置。
Future<void> _confirmAndChangeServer(
  BuildContext context,
  WidgetRef ref,
  AppLocalizations l10n,
) async {
  final confirmed = await showMobileConfirmSheet(
    context,
    title: l10n.serverPanelChangeTitle,
    message: l10n.serverPanelChangeBody,
    confirmLabel: l10n.serverPanelChangeConfirm,
    destructive: true,
  );
  if (!confirmed || !context.mounted) {
    return;
  }
  // 清除会话会触发路由重定向并卸载当前页面，server 通知器必须提前取好，
  // 否则 await 之后再 read 会在已卸载的 WidgetRef 上抛 StateError。
  final serverNotifier = ref.read(serverConfigProvider.notifier);
  await ref.read(authSessionProvider.notifier).clearSession();
  await serverNotifier.clear();
  if (!context.mounted) {
    return;
  }
  context.go('/server-setup?switch=1');
}

/// 头像圆片（有图用图，无图取两位首字母）。
class _ProfileAvatarChip extends StatelessWidget {
  const _ProfileAvatarChip({
    required this.avatarUrl,
    required this.name,
    this.size = 40,
  });

  final String? avatarUrl;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl;
    final trimmed = name.trim();
    final initials =
        trimmed.isNotEmpty
            ? trimmed.characters.take(2).toString().toUpperCase()
            : '?';
    final body = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.env.avatarBg,
        shape: BoxShape.circle,
      ),
      child:
          url != null && url.isNotEmpty
              ? ClipOval(
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  cacheWidth: quantizedDecodeWidth(
                    logicalWidth: size,
                    devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                  ),
                  cacheHeight: quantizedDecodeWidth(
                    logicalWidth: size,
                    devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                  ),
                  errorBuilder:
                      (_, _, _) => Center(
                        child: Text(
                          initials,
                          style: TextStyle(
                            fontSize:
                                size * 0.33, // ignore: font_size_whitelist
                            fontWeight: FontWeight.w700,
                            color: context.env.avatarFg,
                          ),
                        ),
                      ),
                ),
              )
              : Center(
                child: Text(
                  initials,
                  style: TextStyle(
                    fontSize: size * 0.33, // ignore: font_size_whitelist
                    fontWeight: FontWeight.w700,
                    color: context.env.avatarFg,
                  ),
                ),
              ),
    );
    return body;
  }
}
