part of 'admin_operations_pages.dart';

/// 会话详情弹窗：桌面皮肤走 `DesktopDialog`（可挂在自绘 Overlay 上），
/// 其余形态保留工位弹窗。独立成 part 只为把会话页留在源码行数棘轮内。
class _SessionDetailDialog extends StatelessWidget {
  const _SessionDetailDialog({required this.session});

  final AdminSessionItem session;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final revokeReason = session.revokeReason ?? '';
    final revokedWithReason = session.isRevoked && revokeReason.isNotEmpty;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DetailKeyValueRow(
          label: l10n.adminUsername,
          value: session.username ?? '-',
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionFieldDeviceId,
          value: session.deviceId ?? '-',
          mono: true,
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionDeviceName,
          value: session.deviceName ?? '-',
        ),
        _DetailKeyValueRow(
          label: l10n.adminFilterPlatform,
          value: session.clientPlatform,
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionIp,
          value: session.ipAddress,
          mono: true,
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionLoginTime,
          value: session.issuedAt,
          mono: true,
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionExpiresAt,
          value: session.expiresAt,
          mono: true,
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionLastActive,
          value: session.lastActiveAt,
          mono: true,
        ),
        _DetailKeyValueRow(
          label: l10n.adminRevokedLabel,
          value: session.revokedAt ?? '-',
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionRevokeReason,
          child:
              revokedWithReason
                  ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.error.withValues(alpha: 0.08),
                      border: Border.all(
                        color: scheme.error.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      revokeReason,
                      style: TextStyle(
                        fontFamily: AppTypography.monoFamily,
                        fontFamilyFallback: AppTypography.monoFamilyFallback,
                        fontSize: AppTypography.bodySmall,
                        height: 16 / 12,
                        color: scheme.onSurface,
                      ),
                    ),
                  )
                  : Text(
                    session.isRevoked ? revokeReason : '-',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
                  ),
        ),
      ],
    );

    // 桌面皮肤：用桌面弹层卡片（可挂在自绘 Overlay 上，无 ModalBarrier）；
    // 其余（移动/平板）保持工位弹窗形态，交给底部面板。
    if (DesktopSkin.maybeOf(context) != null) {
      return DesktopDialog(
        width: 500,
        title: l10n.adminSessionDetailTitle,
        eyebrow: session.clientPlatform,
        content: content,
        actions: [
          DesktopButton(
            label: l10n.coreClose,
            variant: DesktopButtonVariant.ghost,
            onPressed: () => closeDesktopModal(context),
          ),
        ],
      );
    }
    return WorkstationDialogFrame(
      title: l10n.adminSessionDetailTitle,
      headerLabel: session.clientPlatform,
      width: 500,
      body: content,
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.coreClose),
        ),
      ],
    );
  }
}
