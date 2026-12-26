import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_segment_pager.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/media_import_ui.dart'
    show ImportButtonStyle, MediaImportButton, MediaImportCompletionState;
import 'package:omninest/features/video/application/media_import_task_waiter.dart';

part 'movie_shell_mobile.dart';

extension MovieSectionMeta on MovieSection {
  String labelOf(AppLocalizations l10n) {
    return switch (this) {
      MovieSection.movies => l10n.videoSectionMovies,
      MovieSection.tvShows => l10n.videoSectionTvShows,
      MovieSection.anime => l10n.videoSectionAnime,
      MovieSection.collections => l10n.videoSectionCollections,
      MovieSection.recent => l10n.videoSectionRecent,
      MovieSection.continueWatching => l10n.videoSectionContinueWatching,
      MovieSection.favorites => l10n.videoSectionFavorites,
      MovieSection.watchlist => l10n.desktopMoviesWatchlist,
      MovieSection.history => l10n.videoSectionHistory,
      MovieSection.management => l10n.videoSectionMovieAdmin,
    };
  }

  bool get requiresManagementRole => this == MovieSection.management;
}

/// 影视移动形态的规范外壳；桌面宽窗由路由直接承载 DesktopMoviesPage。
class MovieShell extends ConsumerWidget {
  const MovieShell({
    required this.section,
    required this.childFor,
    this.onSectionSelected,
    this.trailing,
    this.onRefresh,
    this.childOwnsScroll = false,
    this.counts = const {},
    super.key,
  });

  final MovieSection section;

  /// 按分区构建内容。托管态的跟手横滑要能提前画出邻位，所以这里给的是构造器
  /// 而不是已经算好的单个 Widget。
  final Widget Function(MovieSection section) childFor;
  final ValueChanged<MovieSection>? onSectionSelected;

  /// 旧桌面页内搜索的调用参数；托管搜索统一走全局搜索覆盖页。
  final Widget? trailing;
  final Future<void> Function()? onRefresh;
  final bool childOwnsScroll;

  /// 各分区条目计数，展示在托管页头与片单面板中。
  final Map<MovieSection, int> counts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = ref.watch(userCapabilitiesProvider).canManageMediaLibrary;
    return _MovieMobileShell(
      section: section,
      onSectionSelected: onSectionSelected,
      canManage: canManage,
      counts: counts,
      onRefresh: onRefresh,
      childOwnsScroll: childOwnsScroll,
      childFor: childFor,
    );
  }
}
