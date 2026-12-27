import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/photos/domain/photo_album.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_dialogs.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_thumb_image.dart';

/// 移动端/平板端共用的「选择相册」精致模态选择器：
/// - 平板端走居中浮岛磨砂弹窗（`MobileSheetPresentation.dialog`），不骑压底栏与胶片条；
/// - 手机端保持柔和底部抽屉（`bottomSheet`），单手可达；
/// - 顶部「新建相册」高辨识度卡片 + 已有相册封面列表 / 平静空态卡片，完整兼顾 Glass 与 Solid 材质。
Future<String?> showPhotoAlbumPickerSheet(
  BuildContext context, {
  required List<PhotoAlbum> albums,
  required int photoCount,
  required Future<PhotoAlbum> Function({
    required String name,
    String? description,
  })
  onCreateAlbum,
  bool forceDark = false,
}) {
  final ambience = MobileSheetAmbience.capture(context);
  final l10n = AppLocalizations.of(context);
  return showMobileModalSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: false,
    sheetSize: MobileSheetSize.standard,
    presentation: MobileSheetPresentation.dialog,
    constraints: const BoxConstraints(maxWidth: 460),
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final isTabletModal = isMobileTabletModal(sheetContext);
      final isZh = Localizations.localeOf(sheetContext).languageCode == 'zh';
      final maxH =
          MediaQuery.sizeOf(sheetContext).height *
          (isTabletModal ? 0.76 : 0.72);
      return MobileSheetSemantics(
        child: ambience.wrap(
          MobileModalGlassShell(
            forceDark: forceDark,
            child: Builder(
              builder: (innerCtx) {
                final solid = LowPerfScope.isSolidSurface(innerCtx);
                final env =
                    forceDark
                        ? (solid
                            ? MobileEnvPalette.darkSolid
                            : MobileEnvPalette.dark)
                        : innerCtx.env;
                final cardFill =
                    solid
                        ? env.surfaceRaised
                        : env.ink.withValues(
                          alpha:
                              env.brightness == Brightness.dark ? 0.05 : 0.04,
                        );
                final cardBorder = env.line10;
                final countEyebrow =
                    isZh
                        ? '$photoCount 张照片'
                        : '$photoCount ${photoCount == 1 ? 'photo' : 'photos'}';
                final createHint =
                    isZh ? '创建新相册并立即加入' : 'Create a new album and add now';
                final existingHeader =
                    isZh
                        ? '已有相册 · ${albums.length}'
                        : 'EXISTING ALBUMS · ${albums.length}';

                return SafeArea(
                  top: false,
                  bottom: !isTabletModal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maxH),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        isTabletModal ? 18 : 10,
                        20,
                        isTabletModal ? 20 : 18,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!isTabletModal)
                            const MobileSheetDragHandle(
                              topMargin: 0,
                              bottomMargin: 10,
                            ),
                          MobileSheetTitleBar(
                            eyebrow: countEyebrow,
                            title: l10n.photosSelectAlbum,
                            padding: const EdgeInsets.only(bottom: 14),
                            onClose: () => Navigator.of(sheetContext).pop(),
                          ),
                          _NewAlbumActionCard(
                            title: l10n.photosNewAlbum,
                            subtitle: createHint,
                            env: env,
                            cardFill: cardFill,
                            cardBorder: cardBorder,
                            onTap: () async {
                              final draft = await showFrameNewAlbumDialog(
                                sheetContext,
                              );
                              if (draft == null ||
                                  draft.$1.trim().isEmpty ||
                                  !sheetContext.mounted) {
                                return;
                              }
                              try {
                                final created = await onCreateAlbum(
                                  name: draft.$1.trim(),
                                  description:
                                      draft.$2.trim().isEmpty
                                          ? null
                                          : draft.$2.trim(),
                                );
                                if (sheetContext.mounted) {
                                  Navigator.of(sheetContext).pop(created.id);
                                }
                              } on Exception catch (error) {
                                if (sheetContext.mounted) {
                                  showOmniFeedback(
                                    sheetContext,
                                    failureToast(
                                      l10n,
                                      l10n.photosNewAlbum,
                                      error,
                                    ),
                                    severity: OmniFeedbackSeverity.error,
                                  );
                                }
                              }
                            },
                          ),
                          const SizedBox(height: 16),
                          if (albums.isEmpty)
                            _EmptyAlbumsCard(
                              message: l10n.photosNoAlbumsCreateFirst,
                              env: env,
                              cardFill: cardFill,
                              cardBorder: cardBorder,
                            )
                          else ...[
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 2,
                                bottom: 8,
                              ),
                              child: Text(
                                existingHeader,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: env.inkFaint,
                                  fontSize: AppTypography.labelFloor,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ),
                            Flexible(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: cardFill,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: cardBorder),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: ListView.separated(
                                    shrinkWrap: true,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    itemCount: albums.length,
                                    separatorBuilder:
                                        (_, _) => Divider(
                                          height: 1,
                                          indent: 74,
                                          endIndent: 14,
                                          color: env.line09,
                                        ),
                                    itemBuilder: (_, index) {
                                      final album = albums[index];
                                      return _AlbumPickerRow(
                                        album: album,
                                        countLabel: l10n
                                            .photosAlbumPhotoCountLabel(
                                              album.photoCount,
                                            ),
                                        env: env,
                                        onTap:
                                            () => Navigator.of(
                                              sheetContext,
                                            ).pop(album.id),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

class _NewAlbumActionCard extends StatelessWidget {
  const _NewAlbumActionCard({
    required this.title,
    required this.subtitle,
    required this.env,
    required this.cardFill,
    required this.cardBorder,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final MobileEnvPalette env;
  final Color cardFill;
  final Color cardBorder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: cardFill,
            borderRadius: radius,
            border: Border.all(color: env.accent.withValues(alpha: 0.28)),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: env.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: env.accent.withValues(alpha: 0.26)),
                ),
                alignment: Alignment.center,
                child: OmniIcon(
                  icon: OmniIcons.plus,
                  size: 20,
                  color: env.accentInk,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: env.ink,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OmniIcon(icon: OmniIcons.chevron, size: 15, color: env.inkFaint),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyAlbumsCard extends StatelessWidget {
  const _EmptyAlbumsCard({
    required this.message,
    required this.env,
    required this.cardFill,
    required this.cardBorder,
  });

  final String message;
  final MobileEnvPalette env;
  final Color cardFill;
  final Color cardBorder;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: cardFill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: env.surfaceTint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: env.line10),
            ),
            alignment: Alignment.center,
            child: OmniIcon(
              icon: OmniIcons.image,
              size: 20,
              color: env.inkMuted,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: env.inkMuted,
              fontSize: AppTypography.bodySmall,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _AlbumPickerRow extends StatelessWidget {
  const _AlbumPickerRow({
    required this.album,
    required this.countLabel,
    required this.env,
    required this.onTap,
  });

  final PhotoAlbum album;
  final String countLabel;
  final MobileEnvPalette env;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasCover = album.coverUrl != null && album.coverUrl!.isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox.square(
                  dimension: 48,
                  child:
                      hasCover
                          ? PhotoThumbImage(imageUrl: album.coverUrl!)
                          : DecoratedBox(
                            decoration: BoxDecoration(
                              color: env.surfaceTint,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: env.line10),
                            ),
                            child: Center(
                              child: OmniIcon(
                                icon: OmniIcons.image,
                                size: 19,
                                color: env.inkMuted,
                              ),
                            ),
                          ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      album.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: env.ink,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      countLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OmniIcon(icon: OmniIcons.chevron, size: 15, color: env.inkFaint),
            ],
          ),
        ),
      ),
    );
  }
}
