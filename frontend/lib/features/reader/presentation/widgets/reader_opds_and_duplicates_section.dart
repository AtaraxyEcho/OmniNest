import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/app/theme/feature/reader_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/network/api_url_resolver.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/reader/application/reader_opds_providers.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';

/// OPDS 1.2 / 2.0 外部阅读器接入与独立令牌管理面板（三端共用）。
class ReaderOpdsTokensSection extends ConsumerStatefulWidget {
  const ReaderOpdsTokensSection({this.isDesktop = false, super.key});

  final bool isDesktop;

  @override
  ConsumerState<ReaderOpdsTokensSection> createState() =>
      _ReaderOpdsTokensSectionState();
}

class _ReaderOpdsTokensSectionState
    extends ConsumerState<ReaderOpdsTokensSection> {
  bool _busy = false;

  void _notify(String message, {bool isError = false}) {
    if (!mounted) return;
    if (widget.isDesktop) {
      showDesktopToast(
        context,
        message,
        kind: isError ? DesktopToastKind.error : DesktopToastKind.success,
      );
    } else {
      showReaderSnackBar(context, message);
    }
  }

  String _fullEndpoint(String path) {
    final env = ref.read(appEnvironmentProvider);
    final apiBaseUrl = (env?.apiBaseUrl ?? '').trim();
    if (apiBaseUrl.isNotEmpty) {
      final resolved = resolveServerApiUrl(apiBaseUrl, path);
      final parsed = Uri.tryParse(resolved);
      if (parsed != null && parsed.hasScheme) {
        return resolved;
      }
    }
    final webBase = (env?.effectiveWebBaseUrl ?? '').trim().replaceAll(
      RegExp(r'/+$'),
      '',
    );
    final parsedWebBase = Uri.tryParse(webBase);
    if (parsedWebBase != null && parsedWebBase.hasScheme) {
      final normalizedPath = path.startsWith('/') ? path : '/$path';
      return '$webBase$normalizedPath';
    }
    return path;
  }

  Future<void> _copyText(String text, String label) async {
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    _notify(l10n.readerOpdsCopiedFeedback(label));
  }

  Future<void> _openCreateTokenDialog() async {
    final l10n = AppLocalizations.of(context);
    final labelCtrl = TextEditingController();
    final daysCtrl = TextEditingController(text: '365');
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(l10n.readerOpdsDialogCreateTitle),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420, minWidth: 280),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.readerOpdsDialogCreateDesc,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: labelCtrl,
                    autofocus: true,
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: l10n.readerOpdsClientLabel,
                      hintText: l10n.readerOpdsClientHint,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: daysCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.readerOpdsValidDaysLabel,
                      hintText: '365',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(l10n.coreCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(l10n.readerOpdsGenerateToken),
              ),
            ],
          ),
    );
    final label = labelCtrl.text.trim();
    final days = int.tryParse(daysCtrl.text.trim());
    labelCtrl.dispose();
    daysCtrl.dispose();
    if (confirmed != true || label.isEmpty || !mounted) return;

    setState(() => _busy = true);
    try {
      final created = await ref
          .read(readerOpdsOverviewProvider.notifier)
          .createToken(label: label, expiresInDays: days);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: Text(l10n.readerOpdsTokenCreatedTitle),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460, minWidth: 280),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.readerOpdsTokenCreatedDesc,
                      style: TextStyle(
                        fontSize: AppTypography.bodySmall,
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color:
                            Theme.of(ctx).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: SelectableText(
                        created.rawToken,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: AppTypography.bodySmall,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton.icon(
                  onPressed:
                      () => unawaited(
                        _copyText(created.rawToken, l10n.readerOpdsTokenLabel),
                      ),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(l10n.readerOpdsCopyToken),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(l10n.readerOpdsTokenSavedAck),
                ),
              ],
            ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      _notify(userFacingErrorText(error, l10n: l10n), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revokeToken(ReaderOpdsToken token) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(readerOpdsOverviewProvider.notifier).revokeToken(token.id);
      _notify(l10n.readerOpdsRevokedFeedback(token.label));
    } on Object catch (error) {
      if (!mounted) return;
      _notify(userFacingErrorText(error, l10n: l10n), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final overviewAsync = ref.watch(readerOpdsOverviewProvider);
    final overview = overviewAsync.asData?.value ?? const ReaderOpdsOverview();
    final skin = widget.isDesktop ? DesktopSkin.of(context) : null;
    final hosted = !widget.isDesktop && MobileShellScope.isHosted(context);
    final ink =
        skin?.text ??
        (hosted ? context.env.ink : context.readerColors.onSurface);
    final muted =
        skin?.text3 ??
        (hosted ? context.env.inkMuted : context.readerColors.onSurfaceVariant);
    final line =
        skin?.line ??
        (hosted ? context.env.line13 : context.readerColors.outlineVariant);
    final accent =
        skin?.accent ??
        (hosted ? context.env.accentInk : context.readerColors.reading);
    final v12Url = _fullEndpoint(overview.opdsV12Path);
    final v20Url = _fullEndpoint(overview.opdsV20Path);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (widget.isDesktop)
              DesktopEyebrow(l10n.readerOpdsSectionTitle)
            else
              Text(
                l10n.readerOpdsSectionTitle,
                style: TextStyle(
                  color: muted,
                  fontSize: AppTypography.labelMicro,
                  letterSpacing: 1.8,
                  fontWeight: FontWeight.w600,
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: (overview.enabled ? accent : muted).withValues(
                      alpha: 0.14,
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    overview.enabled
                        ? l10n.readerOpdsEnabledBadge
                        : l10n.readerOpdsDisabledBadge,
                    style: TextStyle(
                      color: overview.enabled ? accent : muted,
                      fontSize: AppTypography.labelMicro,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (widget.isDesktop)
                  DesktopButton(
                    label: l10n.readerOpdsGenerateToken,
                    icon: DesktopIcons.plus,
                    variant: DesktopButtonVariant.soft,
                    onPressed: _busy ? null : _openCreateTokenDialog,
                  )
                else
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _openCreateTokenDialog,
                    icon: const Icon(Icons.key_rounded, size: 15),
                    label: Text(l10n.readerOpdsGenerateToken),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _OpdsEndpointRow(
          label: l10n.readerOpdsEndpoint12Label,
          url: v12Url,
          copyTooltip: l10n.readerOpdsCopyUrlTooltip,
          ink: ink,
          muted: muted,
          line: line,
          onCopy:
              () => unawaited(
                _copyText(v12Url, l10n.readerOpdsEndpoint12CopyLabel),
              ),
        ),
        const SizedBox(height: 8),
        _OpdsEndpointRow(
          label: l10n.readerOpdsEndpoint20Label,
          url: v20Url,
          copyTooltip: l10n.readerOpdsCopyUrlTooltip,
          ink: ink,
          muted: muted,
          line: line,
          onCopy:
              () => unawaited(
                _copyText(v20Url, l10n.readerOpdsEndpoint20CopyLabel),
              ),
        ),
        const SizedBox(height: 14),
        if (overview.tokens.isEmpty)
          Text(
            l10n.readerOpdsEmptyTokens,
            style:
                widget.isDesktop
                    ? DesktopType.dense(muted)
                    : TextStyle(
                      color: muted,
                      fontSize: AppTypography.bodySmall,
                    ),
          )
        else
          for (var i = 0; i < overview.tokens.length; i++) ...[
            if (i > 0) Divider(height: 1, color: line),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          overview.tokens[i].label,
                          style: TextStyle(
                            color: ink,
                            fontSize: AppTypography.bodyMedium,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.readerOpdsTokenPrefixMeta(
                            overview.tokens[i].tokenPrefix,
                            overview.tokens[i].lastUsedAt != null
                                ? l10n.readerOpdsLastUsedAt(
                                  _shortDate(overview.tokens[i].lastUsedAt!),
                                )
                                : l10n.readerOpdsNeverUsed,
                          ),
                          style: TextStyle(
                            color: muted,
                            fontSize: AppTypography.labelSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed:
                        _busy ? null : () => _revokeToken(overview.tokens[i]),
                    child: Text(
                      l10n.readerOpdsRevokeAction,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
      ],
    );
  }
}

class _OpdsEndpointRow extends StatelessWidget {
  const _OpdsEndpointRow({
    required this.label,
    required this.url,
    required this.copyTooltip,
    required this.ink,
    required this.muted,
    required this.line,
    required this.onCopy,
  });

  final String label;
  final String url;
  final String copyTooltip;
  final Color ink;
  final Color muted;
  final Color line;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: muted,
                    fontSize: AppTypography.labelMicro,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: ink,
                    fontFamily: 'monospace',
                    fontSize: AppTypography.labelSmall,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: copyTooltip,
            visualDensity: VisualDensity.compact,
            onPressed: onCopy,
            icon: Icon(Icons.copy_rounded, size: 16, color: muted),
          ),
        ],
      ),
    );
  }
}

/// 跨格式/语义疑似重复书审计与合并清理面板（三端共用）。
class ReaderDuplicatesSection extends ConsumerStatefulWidget {
  const ReaderDuplicatesSection({this.isDesktop = false, super.key});

  final bool isDesktop;

  @override
  ConsumerState<ReaderDuplicatesSection> createState() =>
      _ReaderDuplicatesSectionState();
}

class _ReaderDuplicatesSectionState
    extends ConsumerState<ReaderDuplicatesSection> {
  final Map<String, String> _selectedKeepByGroup = <String, String>{};
  bool _migrateNotes = true;
  bool _deleteSourceFiles = false;
  String? _mergingGroupKey;

  void _notify(String message, {bool isError = false}) {
    if (!mounted) return;
    if (widget.isDesktop) {
      showDesktopToast(
        context,
        message,
        kind: isError ? DesktopToastKind.error : DesktopToastKind.success,
      );
    } else {
      showReaderSnackBar(context, message);
    }
  }

  Future<void> _mergeGroup(ReaderDuplicateGroup group) async {
    if (_mergingGroupKey != null || group.items.length < 2) return;
    final l10n = AppLocalizations.of(context);
    final keepId =
        _selectedKeepByGroup[group.groupKey] ?? group.items.first.itemId;
    final removeIds = group.items
        .map((e) => e.itemId)
        .where((id) => id != keepId)
        .toList(growable: false);
    if (removeIds.isEmpty) return;

    if (_deleteSourceFiles) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: Text(l10n.readerDuplicatesConfirmDeleteTitle),
              content: Text(
                l10n.readerDuplicatesConfirmDeleteBody(removeIds.length),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(l10n.coreCancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text(l10n.readerDuplicatesConfirmDeleteAction),
                ),
              ],
            ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _mergingGroupKey = group.groupKey);
    try {
      final result = await ref
          .read(readerDuplicatesProvider.notifier)
          .merge(
            keepItemId: keepId,
            removeItemIds: removeIds,
            migrateAnnotationsAndBookmarks: _migrateNotes,
            deleteSourceFiles: _deleteSourceFiles,
          );
      _notify(
        l10n.readerDuplicatesMergedFeedback(
          result.removedItemIds.length,
          result.migratedAnnotations,
          result.migratedBookmarks,
          result.migratedCollections,
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      _notify(userFacingErrorText(error, l10n: l10n), isError: true);
    } finally {
      if (mounted) setState(() => _mergingGroupKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final groupsAsync = ref.watch(readerDuplicatesProvider);
    final groups = groupsAsync.asData?.value ?? const <ReaderDuplicateGroup>[];
    final skin = widget.isDesktop ? DesktopSkin.of(context) : null;
    final hosted = !widget.isDesktop && MobileShellScope.isHosted(context);
    final ink =
        skin?.text ??
        (hosted ? context.env.ink : context.readerColors.onSurface);
    final muted =
        skin?.text3 ??
        (hosted ? context.env.inkMuted : context.readerColors.onSurfaceVariant);
    final line =
        skin?.line ??
        (hosted ? context.env.line13 : context.readerColors.outlineVariant);
    final accent =
        skin?.accent ??
        (hosted ? context.env.accentInk : context.readerColors.reading);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child:
                  widget.isDesktop
                      ? DesktopEyebrow(
                        l10n.readerDuplicatesTitle(groups.length),
                      )
                      : Text(
                        l10n.readerDuplicatesTitle(groups.length),
                        style: TextStyle(
                          color: muted,
                          fontSize: AppTypography.labelMicro,
                          letterSpacing: 1.8,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
            ),
            if (widget.isDesktop)
              DesktopButton(
                label: l10n.readerDuplicatesRescan,
                icon: DesktopIcons.retry,
                variant: DesktopButtonVariant.ghost,
                onPressed: () => ref.invalidate(readerDuplicatesProvider),
              )
            else
              TextButton.icon(
                onPressed: () => ref.invalidate(readerDuplicatesProvider),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(l10n.readerDuplicatesRescan),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: _migrateNotes,
                  onChanged: (v) => setState(() => _migrateNotes = v ?? true),
                ),
                Text(
                  l10n.readerDuplicatesMigrateNotes,
                  style: TextStyle(
                    color: ink,
                    fontSize: AppTypography.bodySmall,
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: _deleteSourceFiles,
                  onChanged:
                      (v) => setState(() => _deleteSourceFiles = v ?? false),
                ),
                Text(
                  l10n.readerDuplicatesDeleteSources,
                  style: TextStyle(
                    color: muted,
                    fontSize: AppTypography.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (groups.isEmpty)
          Text(
            l10n.readerDuplicatesEmpty,
            style:
                widget.isDesktop
                    ? DesktopType.dense(muted)
                    : TextStyle(
                      color: muted,
                      fontSize: AppTypography.bodySmall,
                    ),
          )
        else
          for (final group in groups)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          group.matchReason == 'ISBN'
                              ? l10n.readerDuplicatesMatchIsbn
                              : l10n.readerDuplicatesMatchTitleAuthor,
                          style: TextStyle(
                            color: accent,
                            fontSize: AppTypography.labelMicro,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          group.displayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ink,
                            fontSize: AppTypography.bodyMedium,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      FilledButton.tonal(
                        onPressed:
                            _mergingGroupKey != null
                                ? null
                                : () => unawaited(_mergeGroup(group)),
                        child: Text(
                          _mergingGroupKey == group.groupKey
                              ? l10n.readerDuplicatesMerging
                              : l10n.readerDuplicatesKeepAndMerge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final candidate in group.items)
                    _DuplicateCandidateRow(
                      candidate: candidate,
                      selectedKeep:
                          (_selectedKeepByGroup[group.groupKey] ??
                              group.items.first.itemId) ==
                          candidate.itemId,
                      ink: ink,
                      muted: muted,
                      accent: accent,
                      onSelect:
                          () => setState(
                            () =>
                                _selectedKeepByGroup[group.groupKey] =
                                    candidate.itemId,
                          ),
                    ),
                ],
              ),
            ),
      ],
    );
  }
}

class _DuplicateCandidateRow extends StatelessWidget {
  const _DuplicateCandidateRow({
    required this.candidate,
    required this.selectedKeep,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.onSelect,
  });

  final ReaderDuplicateCandidate candidate;
  final bool selectedKeep;
  final Color ink;
  final Color muted;
  final Color accent;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sizeMb =
        candidate.fileSizeBytes > 0
            ? '${(candidate.fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
            : '—';
    final displayPercent =
        candidate.progressPercent <= 1.0
            ? (candidate.progressPercent * 100).round()
            : candidate.progressPercent.round();
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onSelect,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            Icon(
              selectedKeep
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 18,
              color: selectedKeep ? accent : muted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${candidate.title}  [${candidate.itemType}]',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: ink,
                  fontSize: AppTypography.bodySmall,
                  fontWeight: selectedKeep ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              l10n.readerDuplicatesCandidateMeta(
                sizeMb,
                displayPercent,
                candidate.annotationCount,
                candidate.bookmarkCount,
              ),
              style: TextStyle(
                color: muted,
                fontSize: AppTypography.labelMicro,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _shortDate(DateTime date) {
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '${date.year}-$m-$d';
}
