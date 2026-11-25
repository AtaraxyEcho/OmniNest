import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart';
import 'package:omninest/features/video/domain/series_play_target.dart';

/// 格式化剧集/动漫季名称，过滤后端默认「第 N 季 / 特别篇」造成的重复显示。
String seriesSeasonDisplayLabel(AppLocalizations l10n, MovieSeason season) {
  final base =
      season.seasonNumber == 0
          ? l10n.desktopSeriesSpecials
          : l10n.desktopSeriesSeasonTitle(season.seasonNumber);
  final subtitle = extractSeriesSeasonSubtitle(
    seasonNumber: season.seasonNumber,
    rawTitle: season.title,
  );
  if (subtitle == null || subtitle.isEmpty) {
    return base;
  }
  return '$base · $subtitle';
}
