part of 'admin_mobile_lite_page.dart';

enum _AdminAuditFilter { all, failed }

class _AdminLiteSecurityTab extends ConsumerStatefulWidget {
  const _AdminLiteSecurityTab({required this.horizontalPad});

  final double horizontalPad;

  @override
  ConsumerState<_AdminLiteSecurityTab> createState() =>
      _AdminLiteSecurityTabState();
}

class _AdminLiteSecurityTabState extends ConsumerState<_AdminLiteSecurityTab> {
  _AdminAuditFilter _auditFilter = _AdminAuditFilter.all;

  Future<void> _revokeSession(
    BuildContext context,
    AdminSessionItem session,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.profileRevokeSessionConfirm,
      message: l10n.profileRevokeSessionMessage,
      confirmLabel: l10n.profileSessionsRevoke,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(adminOperationsActionsProvider).revokeSession(session.id);
      if (!context.mounted) return;
      ref.invalidate(adminSessionsProvider);
      OmniHaptic.success();
      showOmniFeedback(
        context,
        l10n.profileSessionsRevoke,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!context.mounted) return;
      OmniHaptic.warn();
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.profileSessionsRevoke, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _revokeOtherSessions(
    BuildContext context,
    List<AdminSessionItem> others,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.adminRevokeOtherSessions,
      message: l10n.profileRevokeSessionMessage,
      confirmLabel: l10n.profileSessionsRevoke,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref
          .read(adminOperationsActionsProvider)
          .batchRevokeSessions(others.map((s) => s.id));
      if (!context.mounted) return;
      ref.invalidate(adminSessionsProvider);
      OmniHaptic.success();
      showOmniFeedback(
        context,
        l10n.adminRevokeOtherSessions,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!context.mounted) return;
      OmniHaptic.warn();
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.adminRevokeOtherSessions, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _openSessionDetail(
    BuildContext context,
    AdminSessionItem session,
  ) async {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isRevoked = session.revokedAt != null;
    final name =
        session.username?.isNotEmpty == true
            ? session.username!
            : session.userId;
    final statusBadge = _AdminStatusBadge(
      label:
          isRevoked
              ? l10n.adminSessionStatusRevoked
              : l10n.adminSessionStatusActive,
      tone: isRevoked ? env.statusDanger : SeverityColors.good,
    );
    await _showAdminDetailModal(
      context,
      title: name,
      subtitle: session.deviceName ?? session.clientPlatform,
      badge: statusBadge,
      fields: [
        (
          label: l10n.adminSessionDeviceName,
          value: session.deviceName ?? session.clientPlatform,
          mono: false,
          tone: null,
        ),
        if (session.deviceId?.trim().isNotEmpty == true)
          (
            label: l10n.adminSessionFieldDeviceId,
            value: session.deviceId!.trim(),
            mono: true,
            tone: null,
          ),
        (
          label: l10n.adminLoginClientColumn,
          value: session.clientPlatform,
          mono: true,
          tone: null,
        ),
        (
          label: l10n.adminSessionIp,
          value: session.ipAddress,
          mono: true,
          tone: null,
        ),
        if (session.issuedAt.isNotEmpty)
          (
            label: l10n.adminSessionLoginTime,
            value: _formatAdminTimestamp(session.issuedAt),
            mono: true,
            tone: null,
          ),
        if (session.lastActiveAt.isNotEmpty)
          (
            label: l10n.adminSessionLastActive,
            value: _formatAdminTimestamp(session.lastActiveAt),
            mono: true,
            tone: null,
          ),
        if (session.expiresAt.isNotEmpty)
          (
            label: l10n.adminSessionExpiresAt,
            value: _formatAdminTimestamp(session.expiresAt),
            mono: true,
            tone: null,
          ),
        if (session.revokeReason?.trim().isNotEmpty == true)
          (
            label: l10n.adminSessionRevokeReason,
            value: session.revokeReason!.trim(),
            mono: false,
            tone: env.statusDanger,
          ),
      ],
      actions: [
        if (!isRevoked && !session.current)
          _AdminPillButton(
            label: l10n.profileSessionsRevoke,
            tone: _AdminPillButtonTone.danger,
            compact: false,
            onTap: () {
              Navigator.of(context, rootNavigator: true).pop();
              unawaited(_revokeSession(context, session));
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final sessionsAsync = ref.watch(adminSessionsProvider);
    final auditAsync = ref.watch(adminLoginAuditProvider);
    final bottomPad = 28 + MediaQuery.paddingOf(context).bottom;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(adminSessionsProvider);
        ref.invalidate(adminLoginAuditProvider);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final twoCol = constraints.maxWidth >= 900;
          final sessionsCard = _buildSessionsCard(
            context,
            l10n: l10n,
            tb: tb,
            env: env,
            sessionsAsync: sessionsAsync,
          );
          final auditCard = _buildAuditCard(
            context,
            l10n: l10n,
            tb: tb,
            env: env,
            auditAsync: auditAsync,
          );
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              widget.horizontalPad,
              4,
              widget.horizontalPad,
              bottomPad,
            ),
            children: [
              if (twoCol)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: sessionsCard),
                    const SizedBox(width: 16),
                    Expanded(child: auditCard),
                  ],
                )
              else ...[
                sessionsCard,
                const SizedBox(height: 16),
                auditCard,
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildSessionsCard(
    BuildContext context, {
    required AppLocalizations l10n,
    required TabletV2Tokens tb,
    required MobileEnvPalette env,
    required AsyncValue<AdminSessionManagementView> sessionsAsync,
  }) {
    return sessionsAsync.when(
      loading: () => const MobileSkeletonBlock(height: 160),
      error:
          (error, _) => MobileErrorState(
            title: l10n.errorOperationFailed,
            body: describeUserFacingError(error, l10n: l10n).message,
            retryLabel: l10n.coreRetry,
            onRetry: () => ref.invalidate(adminSessionsProvider),
          ),
      data: (view) {
        final activeSessions = view.items
            .where((s) => s.revokedAt == null)
            .toList(growable: false);
        final otherActive = activeSessions
            .where((s) => !s.current)
            .toList(growable: false);
        final showRevokeOthers =
            otherActive.isNotEmpty && activeSessions.any((s) => s.current);

        return _AdminPanelCard(
          title: l10n.profileRowSessions,
          subtitle:
              '${activeSessions.length} ${l10n.adminSessionStatusActive} · '
              '${view.items.length} ${l10n.desktopFilterAll}',
          trailing:
              showRevokeOthers
                  ? _AdminPillButton(
                    label: l10n.adminRevokeOtherSessions,
                    tone: _AdminPillButtonTone.danger,
                    onTap:
                        () => unawaited(
                          _revokeOtherSessions(context, otherActive),
                        ),
                  )
                  : null,
          children:
              view.items.isEmpty
                  ? [
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        l10n.profileSessionsEmpty,
                        style: TextStyle(
                          color: tb.panelMuted,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                    ),
                  ]
                  : [
                    for (var i = 0; i < view.items.take(16).length; i++)
                      _buildSessionRow(
                        context,
                        index: i,
                        session: view.items[i],
                        l10n: l10n,
                        tb: tb,
                        env: env,
                      ),
                  ],
        );
      },
    );
  }

  Widget _buildSessionRow(
    BuildContext context, {
    required int index,
    required AdminSessionItem session,
    required AppLocalizations l10n,
    required TabletV2Tokens tb,
    required MobileEnvPalette env,
  }) {
    final name =
        session.username?.isNotEmpty == true
            ? session.username!
            : session.userId;
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
    final isRevoked = session.revokedAt != null;
    final tint = TabletV2Tokens.castMonogramTint(index, isLight: tb.isLight);
    final meta = <String>[
      session.deviceName ?? session.clientPlatform,
      if (session.ipAddress.trim().isNotEmpty) session.ipAddress.trim(),
      if (session.lastActiveAt.isNotEmpty)
        _formatAdminTimestamp(session.lastActiveAt),
    ].join(' · ');

    return MobilePressable(
      onTap: () => unawaited(_openSessionDetail(context, session)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [tint.start, tint.end],
                ),
                border: Border.all(color: tint.border),
              ),
              child: Text(
                initial,
                style: TextStyle(
                  color: tint.ink,
                  fontSize: AppTypography.bodySmall,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tb.panelInk,
                            fontSize: AppTypography.bodyLarge,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (session.current && !isRevoked) ...[
                        const SizedBox(width: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: tb.btnAccent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            l10n.profileSessionsCurrent,
                            style: TextStyle(
                              color: tb.btnAccentInk,
                              fontSize: AppTypography.labelNano,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tb.panelMuted,
                      fontSize: AppTypography.labelSmall,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (isRevoked)
              _AdminStatusBadge(
                label: l10n.adminSessionStatusRevoked,
                tone: tb.panelMuted,
                showDot: false,
              )
            else if (!session.current)
              _AdminPillButton(
                label: l10n.profileSessionsRevoke,
                tone: _AdminPillButtonTone.ghost,
                onTap: () => unawaited(_revokeSession(context, session)),
              )
            else
              _AdminStatusBadge(
                label: l10n.adminSessionStatusActive,
                tone: SeverityColors.good,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuditCard(
    BuildContext context, {
    required AppLocalizations l10n,
    required TabletV2Tokens tb,
    required MobileEnvPalette env,
    required AsyncValue<AdminLoginAuditView> auditAsync,
  }) {
    final filterTrailing = _AdminSlidingPillBar(
      height: 36,
      selectedIndex: _AdminAuditFilter.values.indexOf(_auditFilter),
      onSelected:
          (index) =>
              setState(() => _auditFilter = _AdminAuditFilter.values[index]),
      items: [
        _AdminSlidingPillItem(label: l10n.readerSegmentAll),
        _AdminSlidingPillItem(label: l10n.adminTasksFailed, danger: true),
      ],
    );

    return auditAsync.when(
      loading: () => const MobileSkeletonBlock(height: 160),
      error:
          (error, _) => MobileErrorState(
            title: l10n.errorOperationFailed,
            body: describeUserFacingError(error, l10n: l10n).message,
            retryLabel: l10n.coreRetry,
            onRetry: () => ref.invalidate(adminLoginAuditProvider),
          ),
      data: (view) {
        final items =
            _auditFilter == _AdminAuditFilter.failed
                ? view.items
                    .where((e) => e.loginResult.toUpperCase() != 'SUCCESS')
                    .take(20)
                    .toList(growable: false)
                : view.items.take(20).toList(growable: false);

        return _AdminPanelCard(
          title: l10n.adminLoginLog,
          trailing: filterTrailing,
          children:
              items.isEmpty
                  ? [
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        l10n.adminNoLoginLogs,
                        style: TextStyle(
                          color: tb.panelMuted,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                    ),
                  ]
                  : [
                    for (final entry in items)
                      _buildAuditRow(
                        context,
                        entry: entry,
                        l10n: l10n,
                        tb: tb,
                        env: env,
                      ),
                  ],
        );
      },
    );
  }

  Widget _buildAuditRow(
    BuildContext context, {
    required AdminLoginAuditItem entry,
    required AppLocalizations l10n,
    required TabletV2Tokens tb,
    required MobileEnvPalette env,
  }) {
    final result = entry.loginResult.trim().toUpperCase();
    final ok = result == 'SUCCESS';
    final pendingMfa = result == 'MFA_REQUIRED' || result == 'PENDING_2FA';
    final tone =
        ok
            ? SeverityColors.good
            : (pendingMfa ? env.statusWarning : env.statusDanger);
    final resultLabel = switch (result) {
      'SUCCESS' => l10n.adminLoginSuccess,
      'MFA_REQUIRED' || 'PENDING_2FA' => l10n.adminLoginPendingTwoFactor,
      _ => l10n.adminLoginFailed,
    };
    final metaParts = <String>[
      if (entry.clientPlatform.trim().isNotEmpty) entry.clientPlatform.trim(),
      if (entry.ipAddress.trim().isNotEmpty) entry.ipAddress.trim(),
      if (entry.createdAt.isNotEmpty) _formatAdminTimestamp(entry.createdAt),
    ];
    final failureReason = entry.failureReason?.trim() ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              ok ? Icons.check_rounded : Icons.error_outline_rounded,
              size: 16,
              color: tone,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tb.panelInk,
                    fontSize: AppTypography.bodyLarge,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  metaParts.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tb.panelMuted,
                    fontSize: AppTypography.labelSmall,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (!ok && failureReason.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    failureReason,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: env.statusDanger,
                      fontSize: AppTypography.labelNano,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          _AdminStatusBadge(label: resultLabel, tone: tone, showDot: false),
        ],
      ),
    );
  }
}
