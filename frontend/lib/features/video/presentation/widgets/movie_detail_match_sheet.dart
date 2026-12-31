import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/widgets/video_metadata_match_modal.dart';

/// 移动端/平板端影片刮削候选工作台：统一接入三端自适应沉浸画册匹配弹窗。
Future<void> showMovieMatchCandidatesSheet(
  BuildContext context,
  MovieVideoItem item,
) {
  return showVideoMovieMatchModal(context, item);
}

/// 影片详情“更多操作”底部玻璃动作面板。
Future<void> showMovieDetailActionsSheet(
  BuildContext context, {
  required MovieVideoItem item,
  required bool canEdit,
  required bool scraped,
  required VoidCallback onEdit,
  required VoidCallback onMatch,
  required VoidCallback onReprobe,
  required VoidCallback onExportNfo,
  required VoidCallback onFiles,
  required VoidCallback onSubtitles,
}) {
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    presentation: MobileSheetPresentation.bottomSheet,
    backgroundColor: Colors.transparent,
    barrierColor: context.env.modalScrim,
    builder: (sheetContext) {
      final l10n = AppLocalizations.of(context);
      final env = context.env;
      final isTablet = isMobileTabletModal(sheetContext);
      return ambience.wrap(
        MobileSheetSemantics(
          child: MobileModalGlassShell(
            child: SafeArea(
              top: false,
              bottom: !isTablet,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, isTablet ? 14 : 10, 16, 18),
                // 面板条目增多后必须可滚：原型 `.m-sheet` 限高 `92dvh`、
                // `.m-sheet-body` 可滚，否则矮屏上靠后的条目点不到。
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isTablet)
                        Container(
                          width: 38,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: env.line25,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      // 原型详情页是单列滚动，没有「文件 / 字幕」这一行 chip；
                      // 这两个管理入口按「以原型为准」收进本面板，功能不删只改入口。
                      MobileSettingsTile(
                        icon: Icons.folder_outlined,
                        title: l10n.videoDetailTabFiles,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          onFiles();
                        },
                      ),
                      MobileSettingsTile(
                        icon: Icons.subtitles_outlined,
                        title: l10n.desktopSeriesSubtitles,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          onSubtitles();
                        },
                      ),
                      if (canEdit) ...[
                        MobileSettingsTile(
                          icon: Icons.edit_outlined,
                          title: l10n.desktopMoviesEditDetails,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            onEdit();
                          },
                        ),
                        MobileSettingsTile(
                          icon: Icons.auto_awesome_outlined,
                          title:
                              scraped
                                  ? l10n.desktopMoviesRematchMetadata
                                  : l10n.desktopMoviesMatchMetadata,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            onMatch();
                          },
                        ),
                        MobileSettingsTile(
                          icon: Icons.refresh_rounded,
                          title: l10n.desktopMoviesReprobe,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            onReprobe();
                          },
                        ),
                        MobileSettingsTile(
                          icon: Icons.download_outlined,
                          title: l10n.desktopMoviesExportNfo,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            onExportNfo();
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
