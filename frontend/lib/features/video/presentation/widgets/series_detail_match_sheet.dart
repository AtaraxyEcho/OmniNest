import 'package:material_ui/material_ui.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/widgets/video_metadata_match_modal.dart';

/// 移动端/平板端剧集刮削候选工作台：统一接入三端自适应沉浸画册匹配弹窗。
Future<void> showSeriesMatchCandidatesSheet(
  BuildContext context,
  MovieSeries series,
) {
  return showVideoSeriesMatchModal(context, series);
}
