/// 阅读模块提供给跨 Feature 仪表盘的只读契约，以及桌面书详需要的
/// 漫画清单、批注/书签/统计与控制器入口。
library;

export 'package:omninest/features/reader/application/reader_analytics_providers.dart'
    show
        readerHeatmapProvider,
        readerItemActivityProvider,
        readerReadingGoalsProvider,
        readerSeriesDetailProvider,
        readerSeriesListProvider;
export 'package:omninest/features/reader/application/reader_bookshelf_controller.dart'
    show readerBookshelfControllerProvider;
export 'package:omninest/features/reader/application/reader_collections_controller.dart'
    show
        ReaderFacetsQuery,
        readerCollectionsProvider,
        readerCollectionsRevisionProvider,
        readerFacetsProvider,
        readerOrganizationActionsProvider;
export 'package:omninest/features/reader/application/reader_comic_image_provider.dart'
    show comicImageLoaderProvider;
export 'package:omninest/features/reader/application/reader_comic_service.dart'
    show
        ComicManifestMonitorState,
        ReaderComicService,
        comicManifestMonitorProvider,
        readerComicServiceProvider;
export 'package:omninest/features/reader/application/reader_controller.dart'
    show
        readerCenterControllerProvider,
        readerDashboardProvider,
        readerItemAnnotationsProvider,
        readerItemBookmarksProvider,
        readerItemDetailProvider,
        readerStatsProvider,
        readerStatsOverviewProvider;
export 'package:omninest/features/reader/application/reader_favorite_provider.dart'
    show readerItemFavoriteProvider, setReaderItemFavorited;
export 'package:omninest/features/reader/application/reader_notes_exporter.dart'
    show saveReaderNotesText;
export 'package:omninest/features/reader/application/reader_opds_providers.dart'
    show
        ReaderDuplicatesController,
        ReaderOpdsOverviewController,
        readerDuplicatesProvider,
        readerOpdsOverviewProvider;
export 'package:omninest/features/reader/application/reader_read_status.dart'
    show setReaderItemReadStatus, setReaderItemReadingStatus;
// 后端 `ReaderItemDetailDto` 只有 item + progress，文本章节来自文本清单，
// 漫画目录与画页来自漫画清单。
export 'package:omninest/features/reader/application/reader_book_provider.dart'
    show parsedBookProvider;
export 'package:omninest/features/reader/domain/comic_models.dart'
    show
        ComicCatalogNode,
        ComicManifest,
        ComicPage,
        ComicParseTask,
        ComicSource;
export 'package:omninest/features/reader/domain/comic_navigation.dart'
    show comicReaderRoute, resolveComicCatalogStartPage;
export 'package:omninest/features/reader/domain/reader_annotation.dart'
    show ReaderAnnotation;
export 'package:omninest/features/reader/domain/reader_bookmark.dart'
    show ReaderBookmark;
export 'package:omninest/features/reader/domain/reader_category_normalizer.dart'
    show
        ReaderBookCategory,
        collectReaderBookCategories,
        kReaderBookCategories,
        matchesReaderCategoryFilter,
        readerCategoryLabel,
        resolveReaderCategoryKeys,
        resolveReaderCategoryKeysFromGenres;
export 'package:omninest/features/reader/domain/reader_models.dart'
    show
        ReaderBatchAction,
        ReaderBatchFailedItem,
        ReaderBatchResult,
        ReaderChapter,
        ReaderCollection,
        ReaderCreatedOpdsToken,
        ReaderDailyReading,
        ReaderDashboard,
        ReaderDuplicateCandidate,
        ReaderDuplicateGroup,
        ReaderDuplicateMergeResult,
        ReaderFacetCount,
        ReaderFacets,
        ReaderHeatmap,
        ReaderHeatmapDay,
        ReaderItem,
        ReaderItemActivity,
        ReaderItemDetail,
        ReaderOpdsOverview,
        ReaderOpdsToken,
        ReaderProgress,
        ReaderReadingGoal,
        ReaderReadingStatus,
        ReaderScrapeBatchResult,
        ReaderScrapeCandidate,
        ReaderSeriesDetail,
        ReaderSeriesPage,
        ReaderSeriesSummary,
        ReaderServerSortBy,
        ReaderSessionRecord,
        decodeReaderSeriesKey,
        encodeReaderSeriesKey;
export 'package:omninest/features/reader/presentation/widgets/reader_metadata_scrape_dialog.dart'
    show showReaderMetadataScrapeDialog;
export 'package:omninest/features/reader/domain/reader_stats.dart'
    show ReaderDailyMinutes, ReaderReadingStats, ReaderStatsOverview;
export 'package:omninest/features/reader/domain/reader_status_constants.dart'
    show ReaderImportStatus, ReaderSourceStatus;
