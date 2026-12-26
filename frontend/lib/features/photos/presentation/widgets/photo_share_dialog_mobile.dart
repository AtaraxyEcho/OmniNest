part of 'photo_share_dialog.dart';

/// 移动端托管态分享管理底部面板（`MobileSheetSemantics` + `MobileSheetAmbience`）。
Future<(String, String)?> _showHostedPhotoShareSheet(
  BuildContext context, {
  required String title,
  required List<PhotoShareLink> remainingShares,
  required Future<void> Function(String shareId) onRevoke,
  Future<int> Function()? onRevokeAll,
  Future<String> Function(PhotoShareLink share)? shareUrlOf,
}) {
  var expiryOption = 'never';
  String? revokeError;
  var revokingAll = false;
  final revokingIds = <String>{};
  final ambience = MobileSheetAmbience.capture(context);

  return showMobileModalSheet<(String, String)>(
    context: context,
    backgroundColor: context.env.sheetSolid,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: mobileSheetBorderRadius(context),
    ),
    builder:
        (sheetContext) => MobileSheetSemantics(
          child: ambience.wrap(
            PhotoDialogTextField(
              builder:
                  (ctx, passwordController) => StatefulBuilder(
                    builder: (ctx, setSheetState) {
                      final l10n = AppLocalizations.of(ctx);
                      final env = ctx.env;
                      final viewInsets = MediaQuery.viewInsetsOf(ctx).bottom;
                      final safeBottom = MediaQuery.paddingOf(ctx).bottom;
                      return ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
                        ),
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            12,
                            20,
                            20 + safeBottom + viewInsets,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const MobileSheetDragHandle(
                                topMargin: 0,
                                bottomMargin: 8,
                              ),
                              MobileSheetTitleBar(
                                title: title,
                                padding: const EdgeInsets.fromLTRB(0, 0, 0, 14),
                              ),
                              TextField(
                                controller: passwordController,
                                obscureText: true,
                                style: TextStyle(
                                  color: env.ink,
                                  fontSize: AppTypography.bodyLarge,
                                ),
                                decoration: InputDecoration(
                                  hintText: l10n.photosSharePasswordHint,
                                  hintStyle: TextStyle(color: env.inkMuted),
                                  filled: true,
                                  fillColor: env.surfaceTint,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(color: env.line09),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(color: env.line09),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(
                                      color: env.accentInk,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                l10n.photosShareExpiry,
                                style: TextStyle(
                                  color: env.inkMuted,
                                  fontSize: AppTypography.bodySmall,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final option in const [
                                    '1d',
                                    '7d',
                                    '30d',
                                    'never',
                                  ])
                                    ChoiceChip(
                                      label: Text(
                                        _expiryLabel(ctx, option),
                                        style: TextStyle(
                                          color:
                                              expiryOption == option
                                                  ? env.accentInk
                                                  : env.ink,
                                          fontSize: AppTypography.labelSmall,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      selected: expiryOption == option,
                                      showCheckmark: false,
                                      backgroundColor: env.surfaceTint,
                                      selectedColor: env.accent.withValues(
                                        alpha: 0.18,
                                      ),
                                      side: BorderSide(
                                        color:
                                            expiryOption == option
                                                ? env.accentInk
                                                : env.line12,
                                      ),
                                      onSelected:
                                          (_) => setSheetState(
                                            () => expiryOption = option,
                                          ),
                                    ),
                                ],
                              ),
                              if (remainingShares.isNotEmpty) ...[
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        l10n.photosExistingShareLinks,
                                        style: TextStyle(
                                          color: env.inkMuted,
                                          fontSize: AppTypography.bodySmall,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (onRevokeAll != null)
                                      TextButton(
                                        onPressed:
                                            revokingAll
                                                ? null
                                                : () async {
                                                  final confirmed =
                                                      await showFrameConfirmDialog(
                                                        ctx,
                                                        title:
                                                            l10n.photosShareRevokeAllConfirmTitle,
                                                        body:
                                                            l10n.photosShareRevokeAllConfirmBody,
                                                        confirmLabel:
                                                            l10n.photosShareRevokeAll,
                                                        destructive: true,
                                                      );
                                                  if (!confirmed ||
                                                      !ctx.mounted) {
                                                    return;
                                                  }
                                                  setSheetState(
                                                    () => revokingAll = true,
                                                  );
                                                  try {
                                                    await onRevokeAll();
                                                  } on Exception catch (error) {
                                                    if (!ctx.mounted) return;
                                                    setSheetState(() {
                                                      revokingAll = false;
                                                      revokeError =
                                                          describeUserFacingError(
                                                            error,
                                                            l10n:
                                                                AppLocalizations.of(
                                                                  ctx,
                                                                ),
                                                          ).displayMessage;
                                                    });
                                                    return;
                                                  }
                                                  if (!ctx.mounted) return;
                                                  setSheetState(() {
                                                    revokingAll = false;
                                                    revokeError = null;
                                                    remainingShares.clear();
                                                  });
                                                },
                                        child: Text(
                                          l10n.photosShareRevokeAll,
                                          style: TextStyle(
                                            color: env.statusDanger,
                                            fontSize: AppTypography.labelSmall,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (revokeError != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    revokeError!,
                                    style: TextStyle(
                                      color: env.statusDanger,
                                      fontSize: AppTypography.labelSmall,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                for (final share in remainingShares)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                _shareStatusText(ctx, share),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color:
                                                      share.isExpired
                                                          ? env.inkMuted
                                                          : env.ink,
                                                  fontSize:
                                                      AppTypography.bodyMedium,
                                                ),
                                              ),
                                              Text(
                                                l10n.photosShareAccessCount(
                                                  share.accessCount,
                                                ),
                                                style: TextStyle(
                                                  color: env.inkMuted,
                                                  fontSize:
                                                      AppTypography.labelSmall,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (shareUrlOf != null)
                                          IconButton(
                                            tooltip: l10n.filesCopyLink,
                                            icon: Icon(
                                              Icons.link,
                                              size: 18,
                                              color: env.ink,
                                            ),
                                            onPressed: () async {
                                              final url = await shareUrlOf(
                                                share,
                                              );
                                              final copied =
                                                  await copyTextToClipboard(
                                                    url,
                                                  );
                                              if (!ctx.mounted) return;
                                              showOmniFeedback(
                                                ctx,
                                                copied
                                                    ? l10n.filesCopiedClipboard
                                                    : url,
                                                severity:
                                                    OmniFeedbackSeverity
                                                        .success,
                                              );
                                            },
                                          ),
                                        IconButton(
                                          tooltip: l10n.coreDelete,
                                          icon: Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                            color: env.statusDanger,
                                          ),
                                          onPressed:
                                              revokingIds.contains(share.id)
                                                  ? null
                                                  : () async {
                                                    setSheetState(
                                                      () => revokingIds.add(
                                                        share.id,
                                                      ),
                                                    );
                                                    try {
                                                      await onRevoke(share.id);
                                                    } on Exception catch (
                                                      error
                                                    ) {
                                                      if (!ctx.mounted) return;
                                                      setSheetState(() {
                                                        revokingIds.remove(
                                                          share.id,
                                                        );
                                                        revokeError =
                                                            describeUserFacingError(
                                                              error,
                                                              l10n:
                                                                  AppLocalizations.of(
                                                                    ctx,
                                                                  ),
                                                            ).displayMessage;
                                                      });
                                                      return;
                                                    }
                                                    if (!ctx.mounted) return;
                                                    setSheetState(() {
                                                      revokingIds.remove(
                                                        share.id,
                                                      );
                                                      revokeError = null;
                                                      remainingShares
                                                          .removeWhere(
                                                            (item) =>
                                                                item.id ==
                                                                share.id,
                                                          );
                                                    });
                                                  },
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: Text(
                                      l10n.photosCancel,
                                      style: TextStyle(color: env.inkMuted),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: env.accent,
                                      foregroundColor: env.onAccentDeep,
                                    ),
                                    onPressed:
                                        () => Navigator.pop(ctx, (
                                          passwordController.text.trim(),
                                          expiryOption,
                                        )),
                                    child: Text(l10n.photosCreateLink),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
            ),
          ),
        ),
  );
}
