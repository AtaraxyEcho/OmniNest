import 'dart:ui' show ImageFilter;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_activity_chart.dart';
import 'package:omninest/features/reader/presentation/theme/reader_space_colors.dart';
import 'package:omninest/features/reader/presentation/theme/reader_space_metrics.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_cover_image.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_book_cover.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_mobile_catalog_tiles.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_series_group.dart';

/// 样例 Reader 空间（App.tsx Reader → shelf 视图）的 1:1 内容组件。
///
/// 四段结构：reader-continue 续读特写（纸封 + 拷贝）→ reading-insight
/// 本周洞察（常驻）→ YOUR SHELVES / Read next 书轨 → RECENT NOTES
/// 引用列表。7-10px 微型字号为样例签名密度，逐处登记豁免。
class ReaderSpaceContent extends StatelessWidget {
  const ReaderSpaceContent({
    required this.featureItem,
    this.freshItems = const <ReaderItem>[],
    this.recentItems = const <ReaderItem>[],
    this.shelfItems = const <ReaderItem>[],
    this.shelfHasMore = false,
    this.shelfLoadingMore = false,
    this.onLoadMoreShelf,
    this.libraryItems = const <ReaderItem>[],
    this.libraryHasMore = false,
    this.libraryLoadingMore = false,
    this.libraryTotalCount,
    this.onLoadMoreLibrary,
    this.railItems,
    required this.notes,
    required this.bookTitles,
    required this.insightInProgress,
    required this.insightFinished,
    this.dailyMinutes = const <ReaderDailyMinutes>[],
    required this.onResume,
    required this.onOpenItem,
    required this.onOpenBookshelf,
    this.onOpenLibrary,
    this.onOpenStats,
    super.key,
  });

  /// 特写条目：优先续读，库内无续读时退让到最近条目。
  final ReaderItem? featureItem;

  /// 最近导入的条目，仅当接口确认今日有新增时提供。
  final List<ReaderItem> freshItems;

  /// 最近阅读的一行封面网格。
  final List<ReaderItem> recentItems;

  /// 书架首页横滑预览。
  final List<ReaderItem> shelfItems;
  final bool shelfHasMore;
  final bool shelfLoadingMore;
  final VoidCallback? onLoadMoreShelf;

  /// 书库首页横滑预览。
  final List<ReaderItem> libraryItems;
  final bool libraryHasMore;
  final bool libraryLoadingMore;
  final int? libraryTotalCount;
  final VoidCallback? onLoadMoreLibrary;

  /// 兼容此前 Reader 首页调用方；新页面分别传入独立栏目数据。
  final List<ReaderItem>? railItems;

  /// 最近笔记（跨书标注）。
  final List<ReaderSpaceNote> notes;

  /// itemId → 书名映射（笔记行副文案用）。
  final Map<String, String> bookTitles;

  /// 当前仍在阅读的书本数。
  final int insightInProgress;

  /// 已读完的书本数。
  final int insightFinished;

  /// 阅读活动数据，由概览接口直接提供。
  final List<ReaderDailyMinutes> dailyMinutes;

  /// 特写续读动作（直接进入阅读器）。
  final ValueChanged<ReaderItem> onResume;

  /// 书轨/笔记条目打开动作（进入详情）。
  final ValueChanged<ReaderItem> onOpenItem;

  /// 「书架」动作。
  final VoidCallback onOpenBookshelf;

  /// 「书库」动作。
  final VoidCallback? onOpenLibrary;

  /// 洞察条点击进入阅读统计页。
  final VoidCallback? onOpenStats;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final effectiveShelfItems =
        shelfItems.isNotEmpty ? shelfItems : railItems ?? const <ReaderItem>[];
    final layoutSpec = ResponsiveBreakpoints.layoutSpecFor(
      MediaQuery.sizeOf(context),
    );
    final splitTopRow =
        layoutSpec.tablet && layoutSpec.landscape && featureItem != null;
    final insight = _InsightStrip(
      inProgress: insightInProgress,
      finished: insightFinished,
      onOpenStats: onOpenStats,
      compactMargins: splitTopRow,
    );
    final feature =
        featureItem == null
            ? null
            : _ContinueFeature(
              item: featureItem!,
              onResume: onResume,
              compactMargins: splitTopRow,
            );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (splitTopRow && feature != null)
          Padding(
            padding: const EdgeInsets.only(
              top: ReaderSpaceMetrics.continueTopGap,
              bottom: ReaderSpaceMetrics.continueBottomGap,
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 17, child: feature),
                  const SizedBox(width: 14),
                  Expanded(flex: 10, child: insight),
                ],
              ),
            ),
          )
        else ...[
          if (feature != null) feature,
          insight,
        ],
        if (!hosted) ReaderActivityChart(dailyMinutes: dailyMinutes),
        if (freshItems.isNotEmpty) ...[
          _SpaceSectionHeader(
            eyebrow: AppLocalizations.of(context).readerSpaceFreshEyebrow,
            title: AppLocalizations.of(context).readerSpaceFreshTitle,
          ),
          _BookRail(items: freshItems, onOpenItem: onOpenItem),
          const SizedBox(height: ReaderSpaceMetrics.sectionBottomGap),
        ],
        _SpaceSectionHeader(
          eyebrow: AppLocalizations.of(context).readerSpaceRecentEyebrow,
          title: AppLocalizations.of(context).readerRecentTitle,
        ),
        if (recentItems.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Text(
              AppLocalizations.of(context).readerSpaceRecentEmpty,
              style: TextStyle(
                color: context.env.inkMuted,
                fontSize: AppTypography.bodySmall,
              ),
            ),
          )
        else ...[
          _RecentGrid(items: recentItems, onOpenItem: onOpenItem),
          const SizedBox(height: ReaderSpaceMetrics.recentSectionBottomGap),
        ],
        _SpaceSectionHeader(
          eyebrow: AppLocalizations.of(context).readerReadNextEyebrow,
          title: AppLocalizations.of(context).readerNavBookshelf,
          actionLabel: AppLocalizations.of(context).readerNavBookshelf,
          actionLabelIsViewAll: true,
          onAction: onOpenBookshelf,
        ),
        if (effectiveShelfItems.isEmpty && onOpenLibrary != null)
          _ShelfEmptyState(onOpenLibrary: onOpenLibrary!)
        else if (effectiveShelfItems.isNotEmpty) ...[
          _BookRail(
            railKey: const ValueKey<String>('reader-space-bookshelf-rail'),
            items: effectiveShelfItems,
            onOpenItem: onOpenItem,
            hasMore: shelfHasMore,
            loadingMore: shelfLoadingMore,
            onLoadMore: onLoadMoreShelf,
          ),
          const SizedBox(height: ReaderSpaceMetrics.railBottomGap),
        ],
        _SpaceSectionHeader(
          eyebrow: AppLocalizations.of(context).readerSpaceLibraryEyebrow,
          title: AppLocalizations.of(context).readerNavLibrary,
          actionLabel: AppLocalizations.of(context).readerNavLibrary,
          actionLabelIsViewAll: true,
          onAction: onOpenLibrary,
        ),
        if (libraryItems.isNotEmpty) ...[
          _BookRail(
            railKey: const ValueKey<String>('reader-space-library-rail'),
            seeAllCardKey: const ValueKey<String>(
              'reader-space-library-see-all-card',
            ),
            items: libraryItems,
            onOpenItem: onOpenItem,
            maxGroups: _kReaderSpaceLibraryRailLimit,
            totalCount: libraryTotalCount,
            hasMore: libraryHasMore,
            loadingMore: libraryLoadingMore,
            onLoadMore: onLoadMoreLibrary,
            onSeeAll: onOpenLibrary,
          ),
          const SizedBox(height: ReaderSpaceMetrics.librarySectionBottomGap),
        ],
        if (notes.isNotEmpty) ...[
          _SpaceSectionHeader(
            eyebrow: AppLocalizations.of(context).readerNotesEyebrow,
            title: AppLocalizations.of(context).readerNotesTitle,
          ),
          _NotesList(notes: notes, bookTitles: bookTitles),
        ],
      ],
    );
  }
}

/// 最近笔记条目：跨书标注的引用文本 + 书名/日期副文案。
class ReaderSpaceNote {
  const ReaderSpaceNote({
    required this.annotationId,
    required this.itemId,
    required this.quote,
    this.createdAt,
  });

  final String annotationId;
  final String itemId;

  /// 引用文本（优先高亮原文，其次笔记内容）。
  final String quote;
  final DateTime? createdAt;
}

/// 小节标题（样例 section-title）：眉标 + 标题行 + 可选文字动作。
class _SpaceSectionHeader extends StatelessWidget {
  const _SpaceSectionHeader({
    required this.eyebrow,
    required this.title,
    this.actionLabel,
    this.actionLabelIsViewAll = false,
    this.onAction,
  });

  final String eyebrow;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool actionLabelIsViewAll;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final backdropVisual = BackdropVisualScope.of(context);
    final shadows = backdropVisual.floatingShadows(env);
    final actionInk = backdropVisual.floatingWhite70(env);
    return Padding(
      padding: const EdgeInsets.only(
        bottom: ReaderSpaceMetrics.sectionHeaderBottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: backdropVisual.floatingEyebrowInk(env),
              fontSize: AppTypography.labelSmall,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w700,
              shadows: shadows,
            ),
          ),
          const SizedBox(height: ReaderSpaceMetrics.sectionTitleGap),
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: backdropVisual.floatingInk(env),
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.headlineSection,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -0.5,
                    height: 1.2,
                    shadows: shadows,
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null)
                Builder(
                  builder: (context) {
                    final isTablet = ResponsiveBreakpoints.isTabletViewport(
                      MediaQuery.sizeOf(context),
                    );
                    if (isTablet) {
                      final surface = TabletV2Tokens.of(
                        context,
                      ).controlSurface(context);
                      return TextButton(
                        onPressed: onAction,
                        style: TextButton.styleFrom(
                          backgroundColor: surface.chipIdleFill,
                          foregroundColor: surface.chipIdleInk,
                          side: BorderSide(color: surface.chipIdleBorder),
                          minimumSize: const Size(48, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: AppTypography.bodySmall,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              actionLabelIsViewAll
                                  ? AppLocalizations.of(context).readerViewAll
                                  : actionLabel!,
                            ),
                            const SizedBox(width: 2),
                            OmniIcon(
                              icon: OmniIcons.chevron,
                              size: 14,
                              color: surface.chipIdleInk,
                            ),
                          ],
                        ),
                      );
                    }
                    return TextButton(
                      onPressed: onAction,
                      style: TextButton.styleFrom(
                        foregroundColor: actionInk,
                        minimumSize: const Size(48, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        textStyle: TextStyle(
                          fontSize: AppTypography.labelSmall,
                          shadows: shadows,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            actionLabelIsViewAll
                                ? AppLocalizations.of(context).readerViewAll
                                : actionLabel!,
                          ),
                          const SizedBox(width: 1),
                          OmniIcon(
                            icon: OmniIcons.chevron,
                            size: 16,
                            color: actionInk,
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 续读特写（样例 reader-continue）：纸封 + 拷贝列，gap 21 垂直居中。
class _ContinueFeature extends StatelessWidget {
  const _ContinueFeature({
    required this.item,
    required this.onResume,
    this.compactMargins = false,
  });

  final ReaderItem item;
  final ValueChanged<ReaderItem> onResume;
  final bool compactMargins;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fraction = (item.progressPercent ?? 0).clamp(0.0, 1.0);
    final hasProgress =
        item.progressPercent != null && item.progressPercent! > 0;
    final env = context.env;
    final hasCover = item.coverUrl?.isNotEmpty == true;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropVisual = BackdropVisualScope.of(context);
    final noCoverInk = backdropVisual.l1CardInk(
      env,
      solidSurface: solidSurface,
    );
    final noCoverAccent =
        backdropVisual.isLightGlassOverDarkWallpaper(
              env,
              solidSurface: solidSurface,
            )
            ? MobileEnvPalette.dark.accent
            : env.accentInk;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tb = isTablet ? TabletV2Tokens.of(context) : null;
    final cardRadius = isTablet ? 20.0 : 26.0;
    return Padding(
      padding:
          compactMargins
              ? EdgeInsets.zero
              : const EdgeInsets.fromLTRB(
                0,
                ReaderSpaceMetrics.continueTopGap,
                0,
                ReaderSpaceMetrics.continueBottomGap,
              ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(cardRadius),
          boxShadow: tb?.panelShadows,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(cardRadius),
          child: DecoratedBox(
            decoration:
                hasCover
                    ? BoxDecoration(
                      color: env.surfaceTint,
                      borderRadius: BorderRadius.circular(cardRadius),
                      border: Border.all(color: tb?.panelBorder ?? env.line12),
                    )
                    : backdropVisual.l1CardDecoration(
                      env,
                      solidSurface: solidSurface,
                      borderRadius: BorderRadius.circular(cardRadius),
                    ),
            child: Stack(
              children: [
                if (hasCover)
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: Transform.scale(
                        scale: 1.2,
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                          child: AuthCoverImage(
                            itemId: item.id,
                            coverUrl: item.coverUrl,
                            thumbnailWidth: 200,
                            fit: BoxFit.cover,
                            fallback: const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors:
                            hasCover
                                ? [
                                  ReaderSpaceColors.heroWashScrimTop,
                                  ReaderSpaceColors.heroWashScrimMid,
                                ]
                                : [
                                  env.surfaceTint,
                                  env.surfaceTint.withValues(alpha: 0.65),
                                ],
                      ),
                    ),
                  ),
                ),
                Builder(
                  builder: (context) {
                    final vp = MediaQuery.sizeOf(context);
                    final shortLandscape =
                        vp.height <= 480 && vp.width > vp.height;
                    return Padding(
                      padding:
                          shortLandscape
                              ? const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              )
                              : const EdgeInsets.all(18),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _FeatureCover(item: item, compact: shortLandscape),
                          SizedBox(width: shortLandscape ? 14 : 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.readerSpaceContinueEyebrow.toUpperCase(),
                                  style: TextStyle(
                                    color:
                                        hasCover
                                            ? MobileEnvPalette.dark.ink
                                                .withValues(alpha: 0.75)
                                            : noCoverAccent,
                                    fontSize: AppTypography.labelMicro,
                                    letterSpacing: 1.3,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(height: shortLandscape ? 4 : 8),
                                Text(
                                  item.title,
                                  maxLines: shortLandscape ? 1 : 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    // polarity-stable
                                    color: hasCover ? Colors.white : noCoverInk,
                                    fontFamily: AppTypography.serifFamily,
                                    fontFamilyFallback:
                                        AppTypography.serifFamilyFallback,
                                    // ignore: font_size_whitelist
                                    fontSize: shortLandscape ? 17 : 26,
                                    height: 1.04,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                if (item.authorName?.isNotEmpty == true)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 5),
                                    child: Text(
                                      item.authorName!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color:
                                            hasCover
                                                // polarity-stable
                                                ? Colors.white.withValues(
                                                  alpha: 0.72,
                                                )
                                                : env.inkMuted,
                                        fontSize: AppTypography.labelSmall,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                if (hasProgress)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 14,
                                      bottom: 12,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                            child: LinearProgressIndicator(
                                              value: fraction,
                                              minHeight: 3,
                                              color:
                                                  tb?.progAccent ??
                                                  (hasCover
                                                      ? env.accent
                                                      : env.accentInk),
                                              backgroundColor:
                                                  hasCover
                                                      // polarity-stable
                                                      ? Colors.white.withValues(
                                                        alpha: 0.22,
                                                      )
                                                      : env.line15,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${(fraction * 100).round()}%',
                                          style: TextStyle(
                                            color:
                                                hasCover
                                                    // polarity-stable
                                                    ? Colors.white.withValues(
                                                      alpha: 0.78,
                                                    )
                                                    : env.inkMuted,
                                            fontSize: AppTypography.labelMicro,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  const SizedBox(height: 14),
                                Builder(
                                  builder: (context) {
                                    final isTablet =
                                        ResponsiveBreakpoints.isTabletViewport(
                                          MediaQuery.sizeOf(context),
                                        );
                                    return Consumer(
                                      builder: (context, ref, _) {
                                        final tb =
                                            isTablet
                                                ? TabletV2Tokens.of(
                                                  context,
                                                  accent: ref.watch(
                                                    desktopAppearanceProvider
                                                        .select(
                                                          (value) =>
                                                              value.accent,
                                                        ),
                                                  ),
                                                )
                                                : null;
                                        final bg =
                                            tb?.btnAccent ??
                                            (hasCover
                                                ? MobileEnvPalette
                                                    .dark
                                                    .buttonInk
                                                : env.buttonInk);
                                        final fg =
                                            tb?.btnAccentInk ??
                                            (hasCover
                                                ? MobileEnvPalette
                                                    .dark
                                                    .onButtonInk
                                                : env.onButtonInk);
                                        return FilledButton.icon(
                                          onPressed: () => onResume(item),
                                          style: FilledButton.styleFrom(
                                            backgroundColor: bg,
                                            foregroundColor: fg,
                                            minimumSize: const Size(0, 38),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 15,
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize:
                                                  AppTypography.labelSmall,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            shape: const StadiumBorder(),
                                          ),
                                          icon: OmniIcon(
                                            icon: OmniIcons.book,
                                            size: 15,
                                            color: fg,
                                          ),
                                          label: Text(
                                            l10n.readerContinueChapter,
                                          ),
                                        );
                                      },
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 特写书封：真实封面优先；无封面回退样例纸封（衬线书名 + 作者行）。
class _FeatureCover extends StatelessWidget {
  const _FeatureCover({required this.item, this.compact = false});

  final ReaderItem item;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.horizontal(
          left: Radius.circular(3),
          right: Radius.circular(compact ? 8 : 14),
        ),
        boxShadow: [
          BoxShadow(color: context.env.readerCoverSpine, offset: Offset(-5, 0)),
          BoxShadow(
            color: Colors.black45,
            blurRadius: 35,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.horizontal(
          left: const Radius.circular(3),
          right: Radius.circular(compact ? 8 : 14),
        ),
        child: SizedBox(
          width: compact ? 60 : 104,
          height: compact ? 90 : 156,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (item.hasCover)
                AuthCoverImage(
                  itemId: item.id,
                  coverUrl: item.coverUrl,
                  thumbnailWidth: 300,
                  fit: BoxFit.cover,
                  fallback: _PaperCover(
                    title: item.title,
                    author: item.authorName,
                  ),
                )
              else
                _PaperCover(title: item.title, author: item.authorName),
              // 书脊暗缝与纸面斜向高光（对齐原型 .mr-spine / .mr-sheen）。
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 9,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.black.withValues(alpha: 0.34),
                          Colors.black.withValues(alpha: 0.08),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: const [0.0, 0.38, 1.0],
                        colors: [
                          TabletV2Tokens.photoWindowInk.withValues(alpha: 0.14),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.16),
                        ],
                      ),
                    ),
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

/// 样例纸封：#d5ccad 底、20px 衬线书名居上、8px 作者行沉底。
class _PaperCover extends StatelessWidget {
  const _PaperCover({required this.title, this.author});

  final String title;
  final String? author;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.env.readerCoverBg,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 20, 14, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 用 Expanded 兜底可用高度，避免 156px 封面内长书名折行或大字号下将底部作者行挤出 5px。
            Expanded(
              child: Text(
                title,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.readerCoverFg,
                  fontFamily: AppTypography.serifFamily,
                  fontFamilyFallback: AppTypography.serifFamilyFallback,
                  // ignore: font_size_whitelist
                  fontSize: 20,
                  height: 1.05,
                ),
              ),
            ),
            if (author?.isNotEmpty == true) ...[
              const SizedBox(height: 6),
              Text(
                '— $author',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.readerCoverFg,
                  fontSize: AppTypography.labelMicro,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 本周洞察（样例 reading-insight）：上下发丝线 + sparkle 强调图标，
/// 样例中该条常驻，数据缺失时按 0 值呈现。
class _InsightStrip extends StatelessWidget {
  const _InsightStrip({
    required this.inProgress,
    required this.finished,
    this.onOpenStats,
    this.compactMargins = false,
  });

  final int inProgress;
  final int finished;
  final bool compactMargins;

  /// 点击整条进入阅读统计页；null 时不可点。
  final VoidCallback? onOpenStats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final detail = [
      l10n.readerInsightInProgressCount(inProgress),
      l10n.readerInsightFinishedCount(finished),
    ].join(' · ');
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tb = isTablet ? TabletV2Tokens.of(context) : null;
    final backdropVisual = BackdropVisualScope.of(context);
    final crystal = backdropVisual.isLightGlassOverDarkWallpaper(
      env,
      solidSurface: solidSurface,
    );
    final ink =
        tb?.panelInk ??
        backdropVisual.l1CardInk(env, solidSurface: solidSurface);
    final muted =
        tb?.panelMuted ??
        backdropVisual.l1CardMutedInk(env, solidSurface: solidSurface);
    final accentIconColor =
        tb?.accText ?? (crystal ? MobileEnvPalette.dark.accent : env.accentInk);
    return Padding(
      padding:
          compactMargins
              ? EdgeInsets.zero
              : const EdgeInsets.only(
                bottom: ReaderSpaceMetrics.insightBottomGap,
              ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow:
              tb != null
                  ? tb.panelShadows
                  : (isLight && !crystal && !solidSurface
                      ? [
                        BoxShadow(
                          color: env.cardGlow,
                          blurRadius: 18,
                          spreadRadius: -10,
                          offset: const Offset(0, 8),
                        ),
                      ]
                      : null),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: MobileEnvBlur(
            sigma: tb != null ? tb.blurSigma : 14,
            saturation: tb != null ? tb.blurSaturation : 1.0,
            child: DecoratedBox(
              decoration:
                  tb != null
                      ? tb.panelDecoration(
                        borderRadius: BorderRadius.circular(20),
                        dense: true,
                        showShadow: false,
                      )
                      : backdropVisual.l1CardDecoration(
                        env,
                        solidSurface: solidSurface,
                        borderRadius: BorderRadius.circular(20),
                      ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onOpenStats,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 15,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color:
                                tb?.selFill ??
                                accentIconColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          alignment: Alignment.center,
                          child: OmniIcon(
                            icon: OmniIcons.sparkle,
                            size: 20,
                            color: accentIconColor,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.readerSpaceInsightEyebrow.toUpperCase(),
                                style: TextStyle(
                                  color: muted,
                                  fontSize: AppTypography.labelMicro,
                                  letterSpacing: 1.3,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l10n.readerInsightFocus,
                                style: TextStyle(
                                  color: ink,
                                  fontFamily: AppTypography.serifFamily,
                                  fontFamilyFallback:
                                      AppTypography.serifFamilyFallback,
                                  // ignore: font_size_whitelist
                                  fontSize: 20,
                                  height: 1.1,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                detail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: muted,
                                  fontSize: AppTypography.labelMicro,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        OmniIcon(
                          icon: OmniIcons.chevron,
                          size: 16,
                          color: muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 移动/平板首页「书库」横滑轨上限：超出后在轨尾展示「查看全部」引导卡，书架不设上限。
const int _kReaderSpaceLibraryRailLimit = 30;

/// 书轨按原型断点显示 3/5/7 张封面，横向滑动无缝浏览并按需动态续载。
class _BookRail extends StatefulWidget {
  const _BookRail({
    required this.items,
    required this.onOpenItem,
    this.maxGroups,
    this.totalCount,
    this.hasMore = false,
    this.loadingMore = false,
    this.onLoadMore,
    this.onSeeAll,
    this.railKey,
    this.seeAllCardKey,
  });

  final List<ReaderItem> items;
  final ValueChanged<ReaderItem> onOpenItem;
  final int? maxGroups;
  final int? totalCount;
  final bool hasMore;
  final bool loadingMore;
  final VoidCallback? onLoadMore;
  final VoidCallback? onSeeAll;
  final Key? railKey;
  final Key? seeAllCardKey;

  @override
  State<_BookRail> createState() => _BookRailState();
}

class _BookRailState extends State<_BookRail> {
  final ScrollController _controller = ScrollController();
  int _lastPrefetchedRawCount = -1;

  bool _reachedLimit(int groupCount) =>
      widget.maxGroups != null && groupCount >= widget.maxGroups!;

  bool _canLoadMore(int groupCount) =>
      !_reachedLimit(groupCount) && widget.hasMore;

  @override
  void initState() {
    super.initState();
    _scheduleViewportFill();
  }

  @override
  void didUpdateWidget(covariant _BookRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length ||
        oldWidget.hasMore != widget.hasMore ||
        oldWidget.maxGroups != widget.maxGroups ||
        (oldWidget.loadingMore && !widget.loadingMore)) {
      _scheduleViewportFill();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 系列折叠导致当前页不足以横滑时自动补拉下一页，避免书轨停在无滚动条状态。
  void _scheduleViewportFill() {
    final groupCount = groupReaderSeries(widget.items).length;
    if (!_canLoadMore(groupCount) ||
        widget.loadingMore ||
        widget.onLoadMore == null ||
        widget.items.isEmpty ||
        _lastPrefetchedRawCount == widget.items.length) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_canLoadMore(groupReaderSeries(widget.items).length) ||
          widget.loadingMore ||
          widget.onLoadMore == null ||
          !_controller.hasClients ||
          _lastPrefetchedRawCount == widget.items.length) {
        return;
      }
      final position = _controller.position;
      if (position.hasContentDimensions && position.maxScrollExtent <= 1) {
        _lastPrefetchedRawCount = widget.items.length;
        widget.onLoadMore!.call();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final allGroups = groupReaderSeries(widget.items);
    final reachedLimit = _reachedLimit(allGroups.length);
    final canLoadMore = _canLoadMore(allGroups.length);
    final visibleGroups =
        widget.maxGroups != null && allGroups.length > widget.maxGroups!
            ? allGroups.take(widget.maxGroups!).toList(growable: false)
            : allGroups;
    final showSeeAll =
        reachedLimit &&
        (allGroups.length > widget.maxGroups! || widget.hasMore) &&
        widget.onSeeAll != null;
    final showSpinner = widget.loadingMore && !reachedLimit;
    final trailingCount = (showSeeAll || showSpinner) ? 1 : 0;
    final screen = MediaQuery.sizeOf(context);
    final columns = ReaderSpaceMetrics.railColumnsFor(screen);
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth =
            ((constraints.maxWidth -
                        ReaderSpaceMetrics.railItemGap * (columns - 1)) /
                    columns)
                .clamp(ReaderSpaceMetrics.railMinimumWidth, double.infinity)
                .toDouble();
        final coverHeight = itemWidth / ReaderSpaceMetrics.bookCoverAspectRatio;
        final textScale = MediaQuery.textScalerOf(
          context,
        ).scale(1.0).clamp(1.0, 1.6);
        final trackHeight =
            coverHeight +
            ReaderSpaceMetrics.coverCaptionGap +
            ((AppTypography.bodySmall + AppTypography.labelSmall) *
                    1.25 *
                    textScale)
                .ceilToDouble() +
            2 +
            ReaderSpaceMetrics.railTopPadding +
            ReaderSpaceMetrics.railBottomPadding +
            ReaderSpaceMetrics.railTrackRoundingAllowance;
        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.metrics.axis == Axis.horizontal &&
                notification is ScrollUpdateNotification &&
                notification.metrics.extentAfter < 320 &&
                canLoadMore &&
                !widget.loadingMore &&
                widget.onLoadMore != null) {
              widget.onLoadMore!.call();
            }
            return false;
          },
          child: SizedBox(
            height: trackHeight,
            child: ListView.separated(
              key: widget.railKey,
              controller: _controller,
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              scrollCacheExtent: const ScrollCacheExtent.pixels(480),
              padding: const EdgeInsets.only(
                top: ReaderSpaceMetrics.railTopPadding,
                bottom: ReaderSpaceMetrics.railBottomPadding,
              ),
              itemCount: visibleGroups.length + trailingCount,
              separatorBuilder:
                  (_, _) =>
                      const SizedBox(width: ReaderSpaceMetrics.railItemGap),
              itemBuilder: (context, index) {
                if (index >= visibleGroups.length) {
                  if (showSeeAll) {
                    return _MobileSeeAllRailCard(
                      key: widget.seeAllCardKey,
                      width: itemWidth,
                      totalCount: widget.totalCount,
                      onTap: widget.onSeeAll!,
                    );
                  }
                  return SizedBox(
                    width: 48,
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.env.accent,
                        ),
                      ),
                    ),
                  );
                }
                final group = visibleGroups[index];
                final item = group.item;
                return MobilePressable(
                  key: ValueKey<String>('reader-space-rail-card-${item.id}'),
                  semanticLabel: item.title,
                  onTap: () => widget.onOpenItem(item),
                  child: SizedBox(
                    width: itemWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _RailCover(
                          item: item,
                          volumeCount: group.volumes.length,
                        ),
                        const SizedBox(
                          height: ReaderSpaceMetrics.coverCaptionGap,
                        ),
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: BackdropVisualScope.of(
                              context,
                            ).floatingInk(context.env),
                            fontSize: AppTypography.bodySmall,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            shadows: BackdropVisualScope.of(
                              context,
                            ).floatingShadows(context.env),
                          ),
                        ),
                        if (item.authorName?.isNotEmpty == true)
                          Padding(
                            padding: const EdgeInsets.only(
                              top: ReaderSpaceMetrics.authorCaptionGap,
                            ),
                            child: Text(
                              item.authorName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: BackdropVisualScope.of(
                                  context,
                                ).floatingMutedInk(context.env),
                                fontSize: AppTypography.labelSmall,
                                height: 1.2,
                                shadows: BackdropVisualScope.of(
                                  context,
                                ).floatingShadows(context.env),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// 移动/平板端书库横滑轨末端的「查看全部」引导卡片。
class _MobileSeeAllRailCard extends StatelessWidget {
  const _MobileSeeAllRailCard({
    required this.width,
    required this.onTap,
    this.totalCount,
    super.key,
  });

  final double width;
  final int? totalCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final visual = BackdropVisualScope.of(context);
    final shadows = visual.floatingShadows(env);
    const radius = BorderRadius.only(
      topLeft: Radius.circular(3),
      topRight: Radius.circular(9),
      bottomRight: Radius.circular(9),
      bottomLeft: Radius.circular(3),
    );
    return MobilePressable(
      semanticLabel: l10n.desktopSeeAll,
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: ReaderSpaceMetrics.bookCoverAspectRatio,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: env.stageSolid.withValues(alpha: 0.56),
                  borderRadius: radius,
                  border: Border.all(color: env.line15),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: env.accent.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: env.accent.withValues(alpha: 0.34),
                          ),
                        ),
                        child: Center(
                          child: OmniIcon(
                            icon: OmniIcons.chevron,
                            size: 16,
                            color: env.accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l10n.desktopSeeAll,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodySmall,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (totalCount != null && totalCount! > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          l10n.desktopReaderTitleCount(totalCount!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: env.inkMuted,
                            fontSize: AppTypography.labelSmall,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: ReaderSpaceMetrics.coverCaptionGap),
            Text(
              l10n.readerNavLibrary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: visual.floatingInk(env),
                fontSize: AppTypography.bodySmall,
                height: 1.2,
                fontWeight: FontWeight.w600,
                shadows: shadows,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 最近阅读按固定列数铺满一行；旋转与设备尺寸变化时由窗口几何重新计数。
class _RecentGrid extends StatelessWidget {
  const _RecentGrid({required this.items, required this.onOpenItem});

  final List<ReaderItem> items;
  final ValueChanged<ReaderItem> onOpenItem;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final columns = ReaderSpaceMetrics.recentColumnsFor(screen);
    final capped = items.take(columns).toList(growable: false);
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth =
            (constraints.maxWidth -
                (columns - 1) * ReaderSpaceMetrics.recentGridColumnGap) /
            columns;
        final textScale = MediaQuery.textScalerOf(
          context,
        ).scale(1.0).clamp(1.0, 1.6);
        final captionReserve = (44.0 * textScale).ceilToDouble();
        return GridView.builder(
          shrinkWrap: true,
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: capped.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: ReaderSpaceMetrics.recentGridColumnGap,
            mainAxisSpacing: 14,
            mainAxisExtent: tileWidth * 1.5 + captionReserve,
          ),
          itemBuilder: (context, index) {
            final item = capped[index];
            final progress =
                (item.progressPercent ?? 0).clamp(0.0, 1.0).toDouble();
            final roundedPercent = (progress * 100).round();
            final darkPalette = MobileEnvPalette.dark;
            return MobilePressable(
              semanticLabel: item.title,
              onTap: () => onOpenItem(item),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: DecoratedBox(
                      // 对齐原型 reader.css:54-63：非对称书脊圆角（3/9/9/3）+ 柔和落影。
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(3),
                          topRight: Radius.circular(9),
                          bottomRight: Radius.circular(9),
                          bottomLeft: Radius.circular(3),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.24),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(3),
                          topRight: Radius.circular(9),
                          bottomRight: Radius.circular(9),
                          bottomLeft: Radius.circular(3),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ReaderBookCover(
                              item: item,
                              size: ReaderCoverSize.grid,
                              thumbnailWidth: 300,
                            ),
                            if (roundedPercent >= 90)
                              Positioned(
                                top: 6,
                                left: 6,
                                child: DecoratedBox(
                                  decoration: const BoxDecoration(
                                    color: ReaderSpaceColors.statusFinished,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(3.5),
                                    child: OmniIcon(
                                      icon: OmniIcons.check,
                                      size: 10,
                                      color: darkPalette.stage,
                                    ),
                                  ),
                                ),
                              )
                            else if (roundedPercent > 0)
                              Positioned(
                                top: 6,
                                left: 6,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: darkPalette.stage.withValues(
                                      alpha: 0.74,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2.5,
                                    ),
                                    child: Text(
                                      '$roundedPercent%',
                                      style: TextStyle(
                                        color: darkPalette.ink,
                                        fontSize: AppTypography.labelFloor,
                                        fontWeight: FontWeight.w700,
                                        height: 1.1,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            else
                              Positioned(
                                top: 6,
                                left: 6,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: darkPalette.accent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    child: Text(
                                      'NEW',
                                      style: TextStyle(
                                        color: darkPalette.onAccent,
                                        fontSize: AppTypography.labelNano,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.6,
                                        height: 1.1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (progress > 0 && progress < 1)
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 3,
                                  color: darkPalette.accent,
                                  backgroundColor: darkPalette.line13,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: ReaderSpaceMetrics.coverCaptionGap),
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: BackdropVisualScope.of(
                        context,
                      ).floatingInk(context.env),
                      fontSize: AppTypography.bodySmall,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      shadows: BackdropVisualScope.of(
                        context,
                      ).floatingShadows(context.env),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(
                      top: ReaderSpaceMetrics.authorCaptionGap,
                    ),
                    child: Text(
                      item.authorName ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: BackdropVisualScope.of(
                          context,
                        ).floatingMutedInk(context.env),
                        fontSize: AppTypography.labelSmall,
                        height: 1.2,
                        shadows: BackdropVisualScope.of(
                          context,
                        ).floatingShadows(context.env),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _ShelfEmptyState extends StatelessWidget {
  const _ShelfEmptyState({required this.onOpenLibrary});

  final VoidCallback onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: ReaderMobileCatalogEmptyCard(
        icon: OmniIcons.book,
        title: l10n.readerShelfEmpty,
        subtitle: l10n.readerShelfEmptyHint,
        actionLabel: l10n.readerGoToLibrary,
        onAction: onOpenLibrary,
      ),
    );
  }
}

/// 书轨封面：真实封面优先，回退「衬线首字母纸封」（样例三色轮换）。
class _RailCover extends StatelessWidget {
  const _RailCover({required this.item, this.volumeCount = 1});

  final ReaderItem item;
  final int volumeCount;

  @override
  Widget build(BuildContext context) {
    final letter =
        item.title.isNotEmpty ? item.title.characters.first.toUpperCase() : '?';
    final palette =
        ReaderSpaceColors.coverPaperPalette[letter.hashCode.abs() %
            ReaderSpaceColors.coverPaperPalette.length];
    final progress = (item.progressPercent ?? 0).clamp(0.0, 1.0).toDouble();
    final roundedPercent = (progress * 100).round();
    final isFinished = progress >= 0.90;
    final env = context.env;
    final darkPalette = MobileEnvPalette.dark;
    const spineRadius = BorderRadius.only(
      topLeft: Radius.circular(3),
      bottomLeft: Radius.circular(3),
      topRight: Radius.circular(9),
      bottomRight: Radius.circular(9),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: spineRadius,
        // polarity-stable：封面书脊高光落在纸色封面上，两极性同值
        boxShadow: [
          BoxShadow(
            color: ReaderSpaceColors.coverSpineHighlight,
            offset: Offset(-4, 0),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: spineRadius,
        child: AspectRatio(
          aspectRatio: ReaderSpaceMetrics.bookCoverAspectRatio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              item.hasCover
                  ? AuthCoverImage(
                    itemId: item.id,
                    coverUrl: item.coverUrl,
                    thumbnailWidth: 300,
                    fit: BoxFit.cover,
                    fallback: _paper(letter, palette),
                  )
                  : _paper(letter, palette),
              Positioned(
                top: 6,
                left: 6,
                child:
                    isFinished
                        ? DecoratedBox(
                          decoration: BoxDecoration(
                            color: darkPalette.stage.withValues(alpha: 0.78),
                            shape: BoxShape.circle,
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.check_rounded,
                              size: 12,
                              color: ReaderSpaceColors.statusFinished,
                            ),
                          ),
                        )
                        : roundedPercent > 0
                        ? DecoratedBox(
                          decoration: BoxDecoration(
                            color: darkPalette.stage.withValues(alpha: 0.74),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            child: Text(
                              '$roundedPercent%',
                              style: TextStyle(
                                color: darkPalette.ink,
                                fontSize: AppTypography.labelFloor,
                                fontWeight: FontWeight.w700,
                                height: 1.1,
                              ),
                            ),
                          ),
                        )
                        : DecoratedBox(
                          decoration: BoxDecoration(
                            color: env.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: Text(
                              'NEW',
                              style: TextStyle(
                                color: env.onAccentDeep,
                                fontSize: AppTypography.labelNano,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ),
              ),
              if (progress > 0 && progress < 1)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 3,
                    color: context.env.accent,
                    backgroundColor: context.env.line13,
                  ),
                ),
              if (volumeCount > 1)
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      child: Text(
                        AppLocalizations.of(
                          context,
                        ).readerSeriesVolumeCount(volumeCount),
                        style: const TextStyle(
                          // polarity-stable：徽标叠在封面影像上，保持纯白文字对比。
                          color: Colors.white,
                          fontSize: AppTypography.labelMicro,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paper(String letter, (Color, Color) palette) {
    return ColoredBox(
      color: palette.$1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              letter,
              style: TextStyle(
                color: palette.$2,
                fontFamily: AppTypography.serifFamily,
                fontFamilyFallback: AppTypography.serifFamilyFallback,
                fontSize: AppTypography.displaySmall - 2,
                height: 1,
              ),
            ),
            const Spacer(),
            Text(
              item.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.$2,
                fontFamily: AppTypography.serifFamily,
                fontFamilyFallback: AppTypography.serifFamilyFallback,
                // ignore: font_size_whitelist
                fontSize: 13,
                height: 1.05,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 最近笔记列表（样例 reader-list）：衬线引用 + 书名/日期副文案 + chevron。
class _NotesList extends StatelessWidget {
  const _NotesList({required this.notes, required this.bookTitles});

  final List<ReaderSpaceNote> notes;
  final Map<String, String> bookTitles;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final note in notes)
          MobilePressable(
            semanticLabel: note.quote,
            onTap: () {
              if (note.itemId.isNotEmpty) {
                context.push('/reader/items/${note.itemId}');
              }
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 72),
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: context.env.line13)),
              ),
              child: Builder(
                builder: (context) {
                  final env = context.env;
                  final visual = BackdropVisualScope.of(context);
                  final shadows = visual.floatingShadows(env);
                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '"${note.quote}"',
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: visual.floatingInk(env),
                                fontFamily: AppTypography.serifFamily,
                                fontFamilyFallback:
                                    AppTypography.serifFamilyFallback,
                                fontSize: AppTypography.titleSmall + 1,
                                height: 1.3,
                                shadows: shadows,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              _secondary(note, localizations),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: visual.floatingMutedInk(env),
                                fontSize: AppTypography.labelMicro,
                                shadows: shadows,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OmniIcon(
                        icon: OmniIcons.chevron,
                        size: 18,
                        color: visual.floatingMutedInk(env),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  String _secondary(ReaderSpaceNote note, MaterialLocalizations localizations) {
    final title = bookTitles[note.itemId] ?? '';
    final date =
        note.createdAt == null
            ? ''
            : localizations.formatShortDate(note.createdAt!);
    return [if (title.isNotEmpty) title, if (date.isNotEmpty) date].join(' · ');
  }
}
