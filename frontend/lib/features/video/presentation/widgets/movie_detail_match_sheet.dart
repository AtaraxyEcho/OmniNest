import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/video/application/movie_detail_backend_actions.dart';
import 'package:omninest/features/video/application/movie_providers.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/widgets/movie_feedback.dart';

/// 移动端影片刮削候选选择底部面板：列出 provider 返回候选条目并强制应用元数据。
Future<void> showMovieMatchCandidatesSheet(
  BuildContext context,
  MovieVideoItem item,
) {
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: context.env.modalScrim,
    builder: (sheetContext) {
      return ambience.wrap(
        MobileSheetSemantics(child: _MovieMatchCandidatesSheet(item: item)),
      );
    },
  );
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
    backgroundColor: Colors.transparent,
    barrierColor: context.env.modalScrim,
    builder: (sheetContext) {
      final l10n = AppLocalizations.of(context);
      final env = context.env;
      final isTablet = isMobileTabletModal(sheetContext);
      return ambience.wrap(
        MobileSheetSemantics(
          child: Container(
            decoration: BoxDecoration(
              color: env.sheetSolid,
              borderRadius: mobileSheetBorderRadius(sheetContext),
              border:
                  isTablet
                      ? Border.all(color: env.line13)
                      : Border(top: BorderSide(color: env.line13)),
            ),
            clipBehavior: Clip.antiAlias,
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

class _MovieMatchCandidatesSheet extends ConsumerStatefulWidget {
  const _MovieMatchCandidatesSheet({required this.item});

  final MovieVideoItem item;

  @override
  ConsumerState<_MovieMatchCandidatesSheet> createState() =>
      _MovieMatchCandidatesSheetState();
}

class _MovieMatchCandidatesSheetState
    extends ConsumerState<_MovieMatchCandidatesSheet> {
  String? _applyingId;

  Future<void> _apply(VideoScrapeCandidate candidate) async {
    if (_applyingId != null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(
      () => _applyingId = '${candidate.provider}:${candidate.externalId}',
    );
    try {
      await ref
          .read(movieDetailBackendActionsProvider)
          .matchCandidate(
            fileNodeId: widget.item.fileNodeId,
            provider: candidate.provider,
            externalId: candidate.externalId,
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(movieDetailProvider(widget.item.id));
      ref.invalidate(movieScrapeCandidatesProvider(widget.item.fileNodeId));
      showMovieFeedback(context, l10n.desktopMoviesMatchQueued);
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          movieErrorMessage(error, l10n),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _applyingId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final candidates = ref.watch(
      movieScrapeCandidatesProvider(widget.item.fileNodeId),
    );
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    final isTablet = isMobileTabletModal(context);
    return Align(
      alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 620, maxHeight: maxHeight),
        child: ClipRRect(
          borderRadius: mobileSheetBorderRadius(context),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: env.sheetSolid,
              borderRadius: mobileSheetBorderRadius(context),
              border:
                  isTablet
                      ? Border.all(color: env.line13)
                      : Border(top: BorderSide(color: env.line13)),
            ),
            child: SafeArea(
              top: false,
              bottom: !isTablet,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const MobileSheetDragHandle(topMargin: 10, bottomMargin: 4),
                  MobileSheetTitleBar(
                    eyebrow: l10n.desktopMoviesMatchMetadata,
                    title: l10n.desktopMoviesMatchTitle,
                    padding: const EdgeInsets.fromLTRB(20, 4, 14, 12),
                  ),
                  Divider(height: 1, color: env.line09),
                  Flexible(
                    child: candidates.when(
                      loading:
                          () => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const AppLoading(),
                                const SizedBox(height: 12),
                                Text(
                                  l10n.desktopMoviesMatchLoading,
                                  style: TextStyle(
                                    fontSize: AppTypography.bodySmall,
                                    color: env.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      error:
                          (error, _) => Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              movieErrorMessage(error, l10n),
                              style: TextStyle(
                                fontSize: AppTypography.bodyMedium,
                                color: env.statusDanger,
                              ),
                            ),
                          ),
                      data: (items) {
                        if (items.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.all(28),
                            child: Text(
                              l10n.desktopMoviesMatchEmpty,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: AppTypography.bodyMedium,
                                color: env.inkMuted,
                              ),
                            ),
                          );
                        }
                        return ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, index) {
                            final candidate = items[index];
                            final key =
                                '${candidate.provider}:${candidate.externalId}';
                            final busy = _applyingId == key;
                            final subtitle = [
                              if (candidate.year != null) '${candidate.year}',
                              if (candidate.provider.isNotEmpty)
                                candidate.provider,
                              if (candidate.externalId.isNotEmpty)
                                '#${candidate.externalId}',
                            ].join(' · ');
                            return MobilePressable(
                              onTap:
                                  _applyingId == null
                                      ? () => unawaited(_apply(candidate))
                                      : null,
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: env.surfaceGlass,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: env.line10),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.movie_outlined,
                                      size: 20,
                                      color: env.inkMuted,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            candidate.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: AppTypography.bodyLarge,
                                              fontWeight: FontWeight.w600,
                                              color: env.ink,
                                            ),
                                          ),
                                          if (subtitle.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              subtitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize:
                                                    AppTypography.bodySmall,
                                                color: env.inkMuted,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (busy)
                                      Icon(
                                        Icons.hourglass_top_rounded,
                                        size: 18,
                                        color: env.accentInk,
                                      )
                                    else if (candidate.voteAverage != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: env.accentInk.withValues(
                                            alpha: 0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          candidate.voteAverage!
                                              .toStringAsFixed(1),
                                          style: TextStyle(
                                            fontFamily:
                                                AppTypography.monoFamily,
                                            fontFamilyFallback:
                                                AppTypography
                                                    .monoFamilyFallback,
                                            fontSize: AppTypography.labelSmall,
                                            color: env.accentInk,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
