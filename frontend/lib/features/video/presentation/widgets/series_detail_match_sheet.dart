import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_detail_backend_actions.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/widgets/movie_feedback.dart';

Future<void> showSeriesMatchCandidatesSheet(
  BuildContext context,
  MovieSeries series,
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
        MobileSheetSemantics(
          child: _SeriesMatchCandidatesSheet(series: series),
        ),
      );
    },
  );
}

class _SeriesMatchCandidatesSheet extends ConsumerStatefulWidget {
  const _SeriesMatchCandidatesSheet({required this.series});

  final MovieSeries series;

  @override
  ConsumerState<_SeriesMatchCandidatesSheet> createState() =>
      _SeriesMatchCandidatesSheetState();
}

class _SeriesMatchCandidatesSheetState
    extends ConsumerState<_SeriesMatchCandidatesSheet> {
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
          .read(movieSeriesBackendActionsProvider)
          .matchSeriesCandidate(
            seriesId: widget.series.id,
            provider: candidate.provider,
            externalId: candidate.externalId,
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(movieSeriesDetailProvider(widget.series.id));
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
      seriesScrapeCandidatesProvider(widget.series.id),
    );
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    final isTablet = isMobileTabletModal(context);
    return Align(
      alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
      heightFactor: isTablet ? null : 1.0,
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
                                      Icons.tv_outlined,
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
