import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/photos/domain/photo_share_link.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_dialogs.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_palette.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_common_widgets.dart';
import 'package:omninest/app/theme/severity_colors.dart';

/// 照片/相册分享管理对话框：密码 + 有效期 + 现有链接管理（Frame 极简风格）。
///
/// 返回 (密码, 有效期选项)；取消返回 null。密码留空表示显式创建无密码链接。
/// 创建与撤销由调用方通过回调执行；撤销成功后就地移除该行并保持对话框打开，
/// 由调用方在对话框关闭后重新拉取列表刷新自身状态。
Future<(String, String)?> showPhotoShareDialog(
  BuildContext context, {
  required String title,
  required List<PhotoShareLink> shares,
  required Future<void> Function(String shareId) onRevoke,
  Future<int> Function()? onRevokeAll,
  Future<String> Function(PhotoShareLink share)? shareUrlOf,
}) async {
  String expiryOption = 'never';
  final remainingShares = [...shares];
  String? revokeError;
  var revokingAll = false;
  final revokingIds = <String>{};
  final desktopSkin = DesktopSkin.maybeOf(context);
  if (desktopSkin != null) {
    return showDesktopDialog<(String, String)>(
      context,
      builder:
          (ctx) => PhotoDialogTextField(
            builder:
                (ctx, passwordController) => StatefulBuilder(
                  builder: (ctx, setDialogState) {
                    final skin = DesktopSkin.of(ctx);
                    final l10n = AppLocalizations.of(ctx);
                    return DesktopDialog(
                      width: 460,
                      title: title,
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: passwordController,
                            obscureText: true,
                            style: DesktopType.dense(skin.text),
                            decoration: InputDecoration(
                              hintText: l10n.photosSharePasswordHint,
                              hintStyle: DesktopType.dense(skin.text3),
                              filled: true,
                              fillColor: skin.raise,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: skin.line),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: skin.line),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: skin.accent),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            l10n.photosShareExpiry,
                            style: DesktopType.caption(skin.text2),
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
                                DesktopButton(
                                  label: _expiryLabel(ctx, option),
                                  variant:
                                      expiryOption == option
                                          ? DesktopButtonVariant.primary
                                          : DesktopButtonVariant.soft,
                                  onPressed:
                                      () => setDialogState(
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
                                    style: DesktopType.caption(skin.text2),
                                  ),
                                ),
                                if (onRevokeAll != null)
                                  DesktopButton(
                                    label: l10n.photosShareRevokeAll,
                                    variant: DesktopButtonVariant.ghost,
                                    onPressed:
                                        revokingAll
                                            ? null
                                            : () async {
                                              final confirmed = await showDesktopConfirm(
                                                ctx,
                                                title:
                                                    l10n.photosShareRevokeAllConfirmTitle,
                                                message:
                                                    l10n.photosShareRevokeAllConfirmBody,
                                                confirmLabel:
                                                    l10n.photosShareRevokeAll,
                                                destructive: true,
                                              );
                                              if (!confirmed || !ctx.mounted) {
                                                return;
                                              }
                                              setDialogState(
                                                () => revokingAll = true,
                                              );
                                              try {
                                                await onRevokeAll();
                                              } on Exception catch (error) {
                                                if (!ctx.mounted) return;
                                                setDialogState(() {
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
                                              setDialogState(() {
                                                revokingAll = false;
                                                revokeError = null;
                                                remainingShares.clear();
                                              });
                                            },
                                  ),
                              ],
                            ),
                            if (revokeError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                revokeError!,
                                style: DesktopType.caption(skin.bad),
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
                                            style: DesktopType.dense(
                                              share.isExpired
                                                  ? skin.text3
                                                  : skin.text,
                                            ),
                                          ),
                                          Text(
                                            l10n.photosShareAccessCount(
                                              share.accessCount,
                                            ),
                                            style: DesktopType.caption(
                                              skin.text3,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (shareUrlOf != null)
                                      DesktopIconButton(
                                        tooltip: l10n.filesCopyLink,
                                        icon: DesktopIcons.link,
                                        onPressed: () async {
                                          final url = await shareUrlOf(share);
                                          final copied =
                                              await copyTextToClipboard(url);
                                          if (!ctx.mounted) return;
                                          showOmniFeedback(
                                            ctx,
                                            copied
                                                ? l10n.filesCopiedClipboard
                                                : url,
                                            severity:
                                                OmniFeedbackSeverity.success,
                                          );
                                        },
                                      ),
                                    DesktopIconButton(
                                      tooltip: l10n.coreDelete,
                                      icon: DesktopIcons.trash,
                                      onPressed:
                                          revokingIds.contains(share.id)
                                              ? null
                                              : () async {
                                                setDialogState(
                                                  () =>
                                                      revokingIds.add(share.id),
                                                );
                                                try {
                                                  await onRevoke(share.id);
                                                } on Exception catch (error) {
                                                  if (!ctx.mounted) return;
                                                  setDialogState(() {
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
                                                setDialogState(() {
                                                  revokingIds.remove(share.id);
                                                  revokeError = null;
                                                  remainingShares.removeWhere(
                                                    (item) =>
                                                        item.id == share.id,
                                                  );
                                                });
                                              },
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ],
                      ),
                      actions: [
                        DesktopButton(
                          label: l10n.photosCancel,
                          variant: DesktopButtonVariant.ghost,
                          onPressed: () => closeDesktopModal(ctx),
                        ),
                        DesktopButton(
                          label: l10n.photosCreateLink,
                          variant: DesktopButtonVariant.primary,
                          onPressed:
                              () => closeDesktopModal(ctx, (
                                passwordController.text.trim(),
                                expiryOption,
                              )),
                        ),
                      ],
                    );
                  },
                ),
          ),
    );
  }

  if (MobileShellScope.isHosted(context)) {
    return _showHostedPhotoShareSheet(
      context,
      title: title,
      remainingShares: remainingShares,
      onRevoke: onRevoke,
      onRevokeAll: onRevokeAll,
      shareUrlOf: shareUrlOf,
    );
  }

  return showWorkstationDialog<(String, String)>(
    context: context,
    builder:
        (ctx) => PhotoDialogTextField(
          builder:
              (ctx, passwordController) => StatefulBuilder(
                builder:
                    (ctx, setDialogState) => AlertDialog(
                      backgroundColor: ctx.frameColors.searchFill,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      title: Text(
                        title,
                        style: TextStyle(
                          fontFamily: FramePalette.serifFamily,
                          fontFamilyFallback: FramePalette.serifFallback,
                          color: ctx.frameColors.ink,
                          fontSize: AppTypography.titleLarge,
                        ),
                      ),
                      content: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: SizedBox(
                          width: 400,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 密码字段
                              TextField(
                                controller: passwordController,
                                obscureText: true,
                                style: TextStyle(
                                  color: ctx.frameColors.ink,
                                  fontSize: AppTypography.bodyLarge,
                                ),
                                decoration: InputDecoration(
                                  hintText:
                                      AppLocalizations.of(
                                        context,
                                      ).photosSharePasswordHint,
                                  hintStyle: TextStyle(
                                    color: ctx.frameColors.muted,
                                  ),
                                  filled: true,
                                  fillColor: ctx.frameColors.hover,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide.none,
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(
                                      color: ctx.frameColors.border,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(
                                      color: ctx.frameColors.accent,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              // 有效期
                              Text(
                                AppLocalizations.of(context).photosShareExpiry,
                                style: TextStyle(
                                  color: ctx.frameColors.sub,
                                  fontSize: AppTypography.bodySmall,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (final option in const [
                                    '1d',
                                    '7d',
                                    '30d',
                                    'never',
                                  ])
                                    _ExpiryChip(
                                      label: _expiryLabel(context, option),
                                      selected: expiryOption == option,
                                      onTap:
                                          () => setDialogState(
                                            () => expiryOption = option,
                                          ),
                                    ),
                                ],
                              ),
                              // 现有链接
                              if (remainingShares.isNotEmpty) ...[
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        AppLocalizations.of(
                                          ctx,
                                        ).photosExistingShareLinks,
                                        style: TextStyle(
                                          color: ctx.frameColors.sub,
                                          fontSize: AppTypography.bodySmall,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    // 一键清空：撤销该内容全部有效链接（二次确认）。
                                    if (onRevokeAll != null)
                                      TextButton(
                                        onPressed:
                                            revokingAll
                                                ? null
                                                : () async {
                                                  final confirmed =
                                                      await showFrameConfirmDialog(
                                                        context,
                                                        title:
                                                            AppLocalizations.of(
                                                              context,
                                                            ).photosShareRevokeAllConfirmTitle,
                                                        body:
                                                            AppLocalizations.of(
                                                              context,
                                                            ).photosShareRevokeAllConfirmBody,
                                                        confirmLabel:
                                                            AppLocalizations.of(
                                                              context,
                                                            ).photosShareRevokeAll,
                                                        destructive: true,
                                                      );
                                                  if (!confirmed ||
                                                      !ctx.mounted) {
                                                    return;
                                                  }
                                                  setDialogState(
                                                    () => revokingAll = true,
                                                  );
                                                  try {
                                                    await onRevokeAll();
                                                  } on Exception catch (error) {
                                                    if (!ctx.mounted) return;
                                                    setDialogState(() {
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
                                                  setDialogState(() {
                                                    revokingAll = false;
                                                    revokeError = null;
                                                    remainingShares.clear();
                                                  });
                                                },
                                        child: Text(
                                          AppLocalizations.of(
                                            ctx,
                                          ).photosShareRevokeAll,
                                          style: TextStyle(
                                            color: SeverityColors.danger,
                                            fontSize: AppTypography.labelSmall,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (revokeError != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    revokeError!,
                                    style: TextStyle(
                                      color: SeverityColors.danger,
                                      fontSize: AppTypography.labelSmall,
                                    ),
                                  ),
                                ],
                                ...remainingShares.map(
                                  (share) => Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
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
                                                          ? ctx
                                                              .frameColors
                                                              .muted
                                                          : ctx.frameColors.ink,
                                                  fontSize:
                                                      AppTypography.bodyMedium,
                                                ),
                                              ),
                                              Text(
                                                AppLocalizations.of(
                                                  ctx,
                                                ).photosShareAccessCount(
                                                  share.accessCount,
                                                ),
                                                style: TextStyle(
                                                  color: ctx.frameColors.muted,
                                                  fontSize:
                                                      AppTypography.labelSmall,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (shareUrlOf != null)
                                          IconButton(
                                            tooltip:
                                                AppLocalizations.of(
                                                  ctx,
                                                ).filesCopyLink,
                                            icon: const Icon(
                                              Icons.link,
                                              size: 18,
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
                                              // 令牌只在创建响应里回传明文，列表行不带
                                              // 可用地址；这里用调用方解析的基址重建。
                                              showOmniFeedback(
                                                ctx,
                                                copied
                                                    ? AppLocalizations.of(
                                                      ctx,
                                                    ).filesCopiedClipboard
                                                    : url,
                                                severity:
                                                    OmniFeedbackSeverity
                                                        .success,
                                              );
                                            },
                                          ),
                                        IconButton(
                                          tooltip:
                                              AppLocalizations.of(
                                                ctx,
                                              ).coreDelete,
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                            color: SeverityColors.danger,
                                          ),
                                          onPressed:
                                              revokingIds.contains(share.id)
                                                  ? null
                                                  : () async {
                                                    setDialogState(
                                                      () => revokingIds.add(
                                                        share.id,
                                                      ),
                                                    );
                                                    try {
                                                      await onRevoke(share.id);
                                                    } on Exception catch (
                                                      error
                                                    ) {
                                                      // 删除失败：在对话框内联提示并
                                                      // 保留该行，用户可重试或取消。
                                                      if (!ctx.mounted) return;
                                                      setDialogState(() {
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
                                                    // 删除成功：就地移除该行并清除
                                                    // 旧错误，保持对话框打开。
                                                    setDialogState(() {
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
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            AppLocalizations.of(context).photosCancel,
                            style: TextStyle(color: ctx.frameColors.sub),
                          ),
                        ),
                        FrameDialogActionButton(
                          label: AppLocalizations.of(context).photosCreateLink,
                          onPressed:
                              () => Navigator.pop(ctx, (
                                passwordController.text.trim(),
                                expiryOption,
                              )),
                        ),
                      ],
                    ),
              ),
        ),
  );
}

String _expiryLabel(BuildContext context, String option) {
  final l10n = AppLocalizations.of(context);
  return switch (option) {
    '1d' => l10n.photosShareExpiry1d,
    '7d' => l10n.photosShareExpiry7d,
    '30d' => l10n.photosShareExpiry30d,
    _ => l10n.photosShareExpiryNever,
  };
}

/// 链接行的主文案。后端列表不回传令牌原文（仅存哈希），
/// 以有效期状态区分各条链接，过期链接置灰提示。
String _shareStatusText(BuildContext context, PhotoShareLink share) {
  final l10n = AppLocalizations.of(context);
  if (share.isExpired) {
    return l10n.photosShareLinkExpired;
  }
  final expiresAt = share.expiresAt;
  if (expiresAt == null) {
    return l10n.photosShareLinkNoExpiry;
  }
  final month = expiresAt.month.toString().padLeft(2, '0');
  final day = expiresAt.day.toString().padLeft(2, '0');
  return l10n.photosShareLinkExpiresOn('${expiresAt.year}-$month-$day');
}

class _ExpiryChip extends StatelessWidget {
  const _ExpiryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.frameColors;
    return Material(
      color: selected ? colors.accent.withValues(alpha: 0.12) : colors.hover,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? colors.accent : colors.border),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? colors.accent : colors.sub,
              fontSize: AppTypography.bodySmall,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

/// 把对话框选择的有效期换算为绝对过期时间。
DateTime? resolveShareExpiry(String expiryOption) {
  if (expiryOption == '1d') {
    return DateTime.now().add(const Duration(days: 1));
  }
  if (expiryOption == '7d') {
    return DateTime.now().add(const Duration(days: 7));
  }
  if (expiryOption == '30d') {
    return DateTime.now().add(const Duration(days: 30));
  }
  return null;
}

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
