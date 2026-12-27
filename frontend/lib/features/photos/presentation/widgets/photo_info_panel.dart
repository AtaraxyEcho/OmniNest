import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_dialogs.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_palette.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_hosted_chrome.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_info_inspector_sections.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_info_row.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_panel_host.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_stage_layout.dart';
import 'package:omninest/app/theme/severity_colors.dart';
import 'package:omninest/app/theme/feature/photos_chrome_colors.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';

export 'package:omninest/features/photos/presentation/widgets/photo_panel_host.dart'
    show photoInfoPanelWidth;

/// 照片信息面板：幻灯片与详情页共用的恒暗信息面板内容。
///
/// 宽屏为右侧 320 侧滑栏，紧凑宽度经 [PhotoPanelHost] 转为底部滑入面板。
/// 视觉规格：0A0A0A 面板底、PHOTO INFO 眉题 + 标题头部、
/// `buildPhotoInfoEntries` 平铺字段行（有值才渲染）、AI 识别 / 描述 /
/// 标签分区（数据存在时渲染）、底部 Like/Share 操作。
///
/// 收藏与标签等状态经详情 provider 读取，切换后面板立即回显。
class PhotoInfoPanel extends ConsumerWidget {
  const PhotoInfoPanel({required this.photo, required this.onShare, super.key});

  final PhotoItem photo;

  /// 底部 Share 按钮：由宿主关闭信息面板并打开分享侧栏。
  final VoidCallback onShare;

  static const Color _pillBackground = PhotosChromeColors.white12;
  static const Color _pillForeground = PhotosChromeColors.white99;

  /// 眉题/分区标题样式。
  static const TextStyle _eyebrowStyle = TextStyle(
    color: PhotosChromeColors.white30,
    fontSize: AppTypography.labelSmall,
    letterSpacing: 0.14,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    // 收藏/标签等字段以详情 provider 的最新数据为准，切换后立即回显。
    final fresh =
        ref.watch(photoDetailProvider(photo.id)).asData?.value ?? photo;
    final hosted = photosHostedForm(context);
    if (hosted) {
      return _buildHostedInspector(
        context,
        ref,
        fresh: fresh,
        l10n: l10n,
        preferZh: preferZh,
      );
    }
    final rows = buildPhotoInfoEntries(fresh, l10n, preferZh: preferZh);
    return Container(
      width: double.infinity,
      decoration: photoPanelContainerDecoration(context),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding:
              MediaQuery.sizeOf(context).width < photoPanelCompactBreakpoint
                  ? const EdgeInsets.fromLTRB(24, 20, 24, 24)
                  : const EdgeInsets.fromLTRB(24, 64, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.photosPhotoInfo, style: _eyebrowStyle),
                  const SizedBox(height: 4),
                  Text(
                    fresh.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: AppTypography.titleLarge,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (rows.isEmpty)
                Text(
                  '—',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.35),
                    fontSize: AppTypography.bodySmall,
                  ),
                )
              else
                for (final row in rows)
                  PhotoInfoRow(label: row.label, value: row.value),
              ..._buildAiSection(context, fresh),
              ..._buildDescriptionSection(context, fresh),
              _buildTagSection(context, ref, fresh),
              if (fresh.edited) ...[
                const SizedBox(height: 20),
                TextButton.icon(
                  onPressed:
                      () => unawaited(
                        _confirmRevertOriginal(context, ref, fresh),
                      ),
                  icon: const Icon(
                    Icons.restore_rounded,
                    size: 16,
                    color: PhotosChromeColors.white59,
                  ),
                  label: Text(
                    l10n.photosRevertOriginal,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: AppTypography.bodySmall,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: PhotoPanelActionButton(
                      icon:
                          fresh.favorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                      iconColor:
                          fresh.favorite
                              ? SeverityColors.dangerSoft
                              : Colors.white.withValues(alpha: 0.80),
                      label:
                          fresh.favorite
                              ? AppLocalizations.of(context).photosUnfavorite
                              : AppLocalizations.of(context).photosFavorite,
                      onTap: () => _toggleFavorite(context, ref, fresh),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PhotoPanelActionButton(
                      icon: Icons.share_rounded,
                      label: l10n.photosSharePhoto,
                      onTap: onShare,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 托管平板 / 移动端检查器面板：固定头部 + 语义分组元数据 + 底部快捷动作栏，
  /// 既保证长 EXIF 滚动时顶栏与关闭钮不重叠，又让字段稀疏的照片保持饱满平衡。
  Widget _buildHostedInspector(
    BuildContext context,
    WidgetRef ref, {
    required PhotoItem fresh,
    required AppLocalizations l10n,
    required bool preferZh,
  }) {
    final size = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
    final tabletSideDrawer = isTablet && isPhotoTabletSideDrawerLayout(size);
    final subtitle = buildPhotoInspectorSubtitle(fresh, preferZh: preferZh);
    final header = Padding(
      padding: EdgeInsets.fromLTRB(20, tabletSideDrawer ? 18 : 22, 58, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.photosPhotoInfo.toUpperCase(),
            style: TextStyle(
              color: context.env.accent,
              fontSize: AppTypography.labelNano,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            fresh.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontFamily: AppTypography.serifFamily,
              fontFamilyFallback: AppTypography.serifFamilyFallback,
              fontSize: AppTypography.titleLarge,
              height: 1.18,
              fontWeight: FontWeight.w400,
            ),
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: PhotosChromeColors.white59,
                fontSize: AppTypography.labelMicro,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );

    final scrollBody = SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PhotoInspectorMetadataSections(photo: fresh),
          ..._buildAiSection(context, fresh),
          ..._buildDescriptionSection(context, fresh),
          _buildHostedTagSection(context, ref, fresh, preferZh: preferZh),
          if (fresh.edited) ...[
            const SizedBox(height: 16),
            _InspectorFooterButton(
              icon: OmniIcons.undo,
              label: l10n.photosRevertOriginal,
              onTap:
                  () => unawaited(_confirmRevertOriginal(context, ref, fresh)),
            ),
          ],
        ],
      ),
    );

    final footer =
        tabletSideDrawer
            ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Divider(
                  height: 1,
                  color: PhotosChromeColors.tabletDrawerDivider,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: _InspectorFooterButton(
                          icon: OmniIcons.heart,
                          filledIcon: fresh.favorite,
                          iconColor:
                              fresh.favorite
                                  ? PhotosChromeColors.likedCoral
                                  : PhotosChromeColors.whiteE6,
                          label:
                              fresh.favorite
                                  ? l10n.photosUnfavorite
                                  : l10n.photosFavorite,
                          highlighted: fresh.favorite,
                          onTap: () => _toggleFavorite(context, ref, fresh),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _InspectorFooterButton(
                          icon: OmniIcons.share,
                          label: l10n.photosSharePhoto,
                          onTap: onShare,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
            : null;

    return Container(
      width: double.infinity,
      decoration: photoPanelContainerDecoration(context),
      child: SafeArea(
        top: false,
        bottom: !tabletSideDrawer,
        child: Column(
          mainAxisSize: tabletSideDrawer ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const Divider(
              height: 1,
              color: PhotosChromeColors.tabletDrawerDivider,
            ),
            if (tabletSideDrawer)
              Expanded(child: scrollBody)
            else
              Flexible(child: scrollBody),
            if (footer != null) footer,
          ],
        ),
      ),
    );
  }

  Widget _buildHostedTagSection(
    BuildContext context,
    WidgetRef ref,
    PhotoItem fresh, {
    required bool preferZh,
  }) {
    final l10n = AppLocalizations.of(context);
    final accent = context.env.accent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.photosTag,
                style: const TextStyle(
                  color: PhotosChromeColors.white59,
                  fontSize: AppTypography.labelMicro,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            Material(
              color: accent.withValues(alpha: 0.14),
              shape: StadiumBorder(
                side: BorderSide(color: accent.withValues(alpha: 0.32)),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => _showAddTagDialog(context, ref, fresh.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 14, color: accent),
                      const SizedBox(width: 3),
                      Text(
                        l10n.photosAddTag,
                        style: TextStyle(
                          color: accent,
                          fontSize: AppTypography.labelMicro,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (fresh.tags.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: PhotosChromeColors.tabletDrawerCardFill,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: PhotosChromeColors.tabletDrawerCardBorder,
              ),
            ),
            child: Text(
              preferZh
                  ? '暂无标签，点击右上角添加便于检索'
                  : 'No tags yet. Add one for quick search.',
              style: const TextStyle(
                color: PhotosChromeColors.white59,
                fontSize: AppTypography.labelSmall,
              ),
            ),
          )
        else
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final tag in fresh.tags)
                _InfoPill(
                  text: _localizedPhotoAiCategory(context, tag),
                  background: PhotosChromeColors.white12,
                  foreground: PhotosChromeColors.whiteEB,
                  onRemoved: () async {
                    try {
                      await ref
                          .read(photoCenterControllerProvider.notifier)
                          .removeTag(fresh.id, tag);
                      if (!context.mounted) return;
                      ref.invalidate(photoDetailProvider(fresh.id));
                    } on Exception catch (error) {
                      if (!context.mounted) return;
                      showOmniFeedback(
                        context,
                        failureToast(l10n, l10n.photosDeleteTagFailed, error),
                        severity: OmniFeedbackSeverity.error,
                      );
                    }
                  },
                ),
            ],
          ),
      ],
    );
  }

  Future<void> _confirmRevertOriginal(
    BuildContext context,
    WidgetRef ref,
    PhotoItem fresh,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showFrameConfirmDialog(
      context,
      title: l10n.photosRevertOriginalTitle,
      body: l10n.photosRevertOriginalBody,
      confirmLabel: l10n.photosRevertOriginal,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .revertToOriginal(fresh.id);
      if (!context.mounted) return;
      ref.invalidate(photoDetailProvider(fresh.id));
      showOmniFeedback(
        context,
        l10n.photosRevertOriginalDone,
        severity: OmniFeedbackSeverity.success,
      );
    } on Exception catch (error) {
      if (!context.mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.photosOperationFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 切换收藏；成功后刷新详情数据，面板经 provider watch 自动回显。
  ///
  /// 无 activity:write 的角色：按钮保留但点击明确提示无权限。
  Future<void> _toggleFavorite(
    BuildContext context,
    WidgetRef ref,
    PhotoItem fresh,
  ) async {
    if (!ref.read(userCapabilitiesProvider).canManageOwnActivity) {
      if (!context.mounted) return;
      showOmniFeedback(
        context,
        AppLocalizations.of(context).errorForbidden,
        severity: OmniFeedbackSeverity.error,
      );
      return;
    }
    final wasFavorite = fresh.favorite;
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .toggleFavorite(fresh.id, currentFavorite: fresh.favorite);
      if (!context.mounted) return;
      showOmniFeedback(
        context,
        wasFavorite
            ? AppLocalizations.of(context).favoriteRemoved
            : AppLocalizations.of(context).favoriteAdded,
        severity: OmniFeedbackSeverity.success,
      );
      ref.invalidate(photoDetailProvider(fresh.id));
    } on Exception catch (error) {
      if (!context.mounted) return;
      showOmniFeedback(
        context,
        failureToast(
          AppLocalizations.of(context),
          AppLocalizations.of(context).photosOperationFailed,
          error,
        ),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// AI 识别分区：按命名空间分组的识别标签胶囊与图中文字。
  List<Widget> _buildAiSection(BuildContext context, PhotoItem fresh) {
    final analysis = fresh.contentAnalysis;
    final hasLabels = analysis?.labels.isNotEmpty == true;
    final hasOcr = analysis?.hasOcrText == true;
    if (!hasLabels && !hasOcr) {
      return const [];
    }
    final l10n = AppLocalizations.of(context);
    return [
      const SizedBox(height: 24),
      Text(l10n.photosAIRecognition, style: _eyebrowStyle),
      if (hasLabels) ...[
        const SizedBox(height: 12),
        for (final entry in analysis!.labelsByNamespace.entries) ...[
          Text(
            _localizedPhotoAnalysisNamespace(context, entry.key),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final label in entry.value)
                _InfoPill(
                  text: _localizedPhotoContentLabel(context, label.code),
                  background: _pillBackground,
                  foreground: _pillForeground,
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ],
      if (hasOcr) ...[
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              l10n.photosOcrText,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.45),
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w700,
              ),
            ),
            IconButton(
              icon: const Icon(
                Icons.copy_rounded,
                size: 16,
                color: PhotosChromeColors.white59,
              ),
              tooltip: l10n.photosCopyOcrText,
              visualDensity: VisualDensity.compact,
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: analysis!.ocrText!),
                );
                if (!context.mounted) return;
                showOmniFeedback(
                  context,
                  l10n.photosOcrTextCopied,
                  severity: OmniFeedbackSeverity.success,
                );
              },
            ),
          ],
        ),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxHeight: 160),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SingleChildScrollView(
            child: SelectableText(
              analysis!.ocrText!,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.82),
                fontSize: AppTypography.bodySmall,
                height: 1.45,
              ),
            ),
          ),
        ),
      ],
    ];
  }

  /// 描述分区：照片备注文本。
  List<Widget> _buildDescriptionSection(BuildContext context, PhotoItem fresh) {
    final description = fresh.description;
    if (description == null || description.isEmpty) {
      return const [];
    }
    return [
      const SizedBox(height: 24),
      Text(
        AppLocalizations.of(context).photosDescription,
        style: _eyebrowStyle,
      ),
      const SizedBox(height: 8),
      Text(
        description,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.75),
          fontSize: AppTypography.bodyMedium,
          height: 18 / 13,
        ),
      ),
    ];
  }

  /// 标签分区：可移除的用户标签胶囊与添加入口。
  Widget _buildTagSection(
    BuildContext context,
    WidgetRef ref,
    PhotoItem fresh,
  ) {
    final colors = context.frameColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Text(AppLocalizations.of(context).photosTag, style: _eyebrowStyle),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final tag in fresh.tags)
              _InfoPill(
                text: _localizedPhotoAiCategory(context, tag),
                background: _pillBackground,
                foreground: _pillForeground,
                onRemoved: () async {
                  try {
                    await ref
                        .read(photoCenterControllerProvider.notifier)
                        .removeTag(fresh.id, tag);
                    if (!context.mounted) return;
                    ref.invalidate(photoDetailProvider(fresh.id));
                  } on Exception catch (error) {
                    if (!context.mounted) return;
                    showOmniFeedback(
                      context,
                      failureToast(
                        AppLocalizations.of(context),
                        AppLocalizations.of(context).photosDeleteTagFailed,
                        error,
                      ),
                      severity: OmniFeedbackSeverity.error,
                    );
                  }
                },
              ),
            _InfoPill(
              text: AppLocalizations.of(context).photosAddTag,
              background: (photosHostedForm(context)
                      ? context.env.accent
                      : colors.accent)
                  .withValues(alpha: 0.14),
              foreground:
                  photosHostedForm(context)
                      ? context.env.accent
                      : colors.accent,
              icon: Icons.add,
              onRemoved: () => _showAddTagDialog(context, ref, fresh.id),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _showAddTagDialog(
    BuildContext context,
    WidgetRef ref,
    String photoId,
  ) async {
    final l10n = AppLocalizations.of(context);
    final tag = await showFramePromptDialog(
      context,
      title: l10n.photosAddTag,
      hint: l10n.photosTagNameInput,
      confirmLabel: l10n.photosAdd,
    );
    if (tag != null && tag.isNotEmpty && context.mounted) {
      try {
        await ref
            .read(photoCenterControllerProvider.notifier)
            .addTag(photoId, tag);
        if (!context.mounted) return;
        ref.invalidate(photoDetailProvider(photoId));
      } on Exception catch (error) {
        if (!context.mounted) return;
        showOmniFeedback(
          context,
          failureToast(l10n, l10n.photosAddTagFailed, error),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }
}

/// 平板检查器底部操作胶囊钮（收藏 / 分享 / 恢复原图共用）。
class _InspectorFooterButton extends StatelessWidget {
  const _InspectorFooterButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filledIcon = false,
    this.iconColor,
    this.highlighted = false,
  });

  final OmniIconsData icon;
  final String label;
  final VoidCallback onTap;
  final bool filledIcon;
  final Color? iconColor;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final fg = iconColor ?? PhotosChromeColors.whiteE6;
    return Material(
      color:
          highlighted
              ? PhotosChromeColors.likedCoral.withValues(alpha: 0.14)
              : PhotosChromeColors.tabletDrawerCardFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color:
              highlighted
                  ? PhotosChromeColors.likedCoral.withValues(alpha: 0.34)
                  : PhotosChromeColors.tabletDrawerCardBorder,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 40,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OmniIcon(icon: icon, size: 16, filled: filledIcon, color: fg),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: PhotosChromeColors.whiteEB,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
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

/// 设计稿标签胶囊：全圆角、半透明白底、可带关闭或加号动作（恒暗配色）。
class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.text,
    required this.background,
    required this.foreground,
    this.icon,
    this.onRemoved,
  });

  final String text;
  final Color background;
  final Color foreground;
  final IconData? icon;
  final VoidCallback? onRemoved;

  @override
  Widget build(BuildContext context) {
    final action = onRemoved;
    return Material(
      color: background,
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: action,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: foreground),
                const SizedBox(width: 4),
              ],
              Text(
                text,
                style: TextStyle(
                  color: foreground,
                  fontSize: AppTypography.bodySmall,
                ),
              ),
              if (action != null && icon == null) ...[
                const SizedBox(width: 4),
                Icon(Icons.close_rounded, size: 14, color: foreground),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _localizedPhotoAiCategory(BuildContext context, String category) {
  final l10n = AppLocalizations.of(context);
  return switch (category) {
    'Person' => l10n.photosAiCategoryPerson,
    'Cat' => l10n.photosAiCategoryCat,
    'Dog' => l10n.photosAiCategoryDog,
    'Animal' => l10n.photosAiCategoryAnimal,
    'Nature' || 'Landscape' => l10n.photosAiCategoryNature,
    'Architecture' => l10n.photosAiCategoryArchitecture,
    'Indoor' => l10n.photosAiCategoryIndoor,
    'Food' => l10n.photosAiCategoryFood,
    'Vehicle' => l10n.photosAiCategoryVehicle,
    'Plant' => l10n.photosAiCategoryPlant,
    'Sport' => l10n.photosAiCategorySport,
    'Night' => l10n.photosAiCategoryNight,
    'Art' => l10n.photosAiCategoryArt,
    'Document' => l10n.photosAiCategoryDocument,
    _ => category,
  };
}

String _localizedPhotoContentLabel(BuildContext context, String code) {
  return _localizedPhotoAiCategory(context, switch (code) {
    'person' => 'Person',
    'cat' => 'Cat',
    'dog' => 'Dog',
    'bird' => 'Animal',
    'horse' ||
    'sheep' ||
    'cow' ||
    'elephant' ||
    'bear' ||
    'zebra' ||
    'giraffe' => 'Animal',
    'nature' ||
    'beach' ||
    'mountain' ||
    'forest' ||
    'lake' ||
    'ocean' ||
    'river' => 'Nature',
    'indoor' ||
    'office' ||
    'restaurant' ||
    'kitchen' ||
    'bedroom' ||
    'classroom' => 'Indoor',
    'vehicle' => 'Vehicle',
    'food' => 'Food',
    'plant' => 'Plant',
    'document' || 'screenshot' => 'Document',
    'illustration' || 'anime' || 'artwork' => 'Art',
    _ => code,
  });
}

String _localizedPhotoAnalysisNamespace(
  BuildContext context,
  String namespace,
) {
  final l10n = AppLocalizations.of(context);
  return switch (namespace) {
    'SUBJECT' => l10n.photosAnalysisSubject,
    'SCENE' => l10n.photosAnalysisScene,
    'STYLE' => l10n.photosAnalysisStyle,
    _ => l10n.photosAIRecognition,
  };
}
