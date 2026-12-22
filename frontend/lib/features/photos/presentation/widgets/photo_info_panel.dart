import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_dialogs.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_palette.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_hosted_chrome.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_info_row.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_panel_host.dart';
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
    final rows = buildPhotoInfoEntries(fresh, l10n, preferZh: preferZh);
    return Container(
      width: double.infinity,
      decoration: photoPanelContainerDecoration(context),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding:
              photosHostedForm(context)
                  ? const EdgeInsets.fromLTRB(24, 24, 24, 24)
                  : MediaQuery.sizeOf(context).width <
                      photoPanelCompactBreakpoint
                  ? const EdgeInsets.fromLTRB(24, 20, 24, 24)
                  : const EdgeInsets.fromLTRB(24, 64, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  right: photosHostedForm(context) ? 44 : 0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      photosHostedForm(context)
                          ? l10n.photosPhotoInfo.toUpperCase()
                          : l10n.photosPhotoInfo,
                      style:
                          photosHostedForm(context)
                              ? TextStyle(
                                color: context.env.accent,
                                fontSize: AppTypography.labelFloor,
                                letterSpacing: 1.4,
                                fontWeight: FontWeight.w700,
                              )
                              : _eyebrowStyle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      fresh.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontFamily:
                            photosHostedForm(context)
                                ? AppTypography.serifFamily
                                : null,
                        fontFamilyFallback:
                            photosHostedForm(context)
                                ? AppTypography.serifFamilyFallback
                                : null,
                        fontSize:
                            photosHostedForm(context)
                                ? (MediaQuery.sizeOf(context).width >= 700
                                    ? AppTypography.headlineMedium
                                    : AppTypography.headlineSmall)
                                : AppTypography.titleLarge,
                        fontWeight:
                            photosHostedForm(context)
                                ? FontWeight.w400
                                : FontWeight.w300,
                      ),
                    ),
                  ],
                ),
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
              else if (photosHostedForm(context))
                // 对齐原型 photos.css:164-171 `.mph-exif`：2 列 r14 圆角表面卡网格。
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 8.0;
                    final cardWidth = ((constraints.maxWidth - gap) / 2).clamp(
                      110.0,
                      double.infinity,
                    );
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final row in rows)
                          SizedBox(
                            width: cardWidth,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: context.env.surfaceTint,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: context.env.line07),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    row.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: context.env.inkMuted,
                                      fontSize: AppTypography.labelMicro,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    row.value,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: context.env.ink,
                                      fontSize: AppTypography.bodySmall,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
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
              if (!photosHostedForm(context)) ...[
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
            ],
          ),
        ),
      ),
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
