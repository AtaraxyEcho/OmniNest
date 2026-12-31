import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_page.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/reader_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_book_provider.dart';
import 'package:omninest/features/reader/application/reader_comic_service.dart';
import 'package:omninest/features/reader/application/reader_local_progress.dart';
import 'package:omninest/features/reader/application/reader_progress_snapshot.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/pages/hosted_comic_detail.dart';
import 'package:omninest/features/reader/presentation/pages/reader_detail_text_content.dart';
import 'package:omninest/features/reader/presentation/pages/reader_metadata_edit_page.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/book_detail_space.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_book_manage_sheet.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_collection_dialogs.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_detail_action_sheet.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_detail_header.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_metadata_scrape_dialog.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_scaffold.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/core/errors/error_message.dart';

/// 阅读条目详情页：Hero（封面/进度/阅读动作）+ 简介/章节/批注/书签页签。
///
/// 文本、漫画与 PDF 在非桌面环境统一由 BookDetailSpace 承载；桌面保持专属详情页。
class ReaderItemDetailPage extends ConsumerStatefulWidget {
  const ReaderItemDetailPage({required this.itemId, super.key});

  final String itemId;

  @override
  ConsumerState<ReaderItemDetailPage> createState() =>
      _ReaderItemDetailPageState();
}

class _ReaderItemDetailPageState extends ConsumerState<ReaderItemDetailPage> {
  bool _bookshelfBusy = false;

  void _handleBack() {
    exitDetailRoute(context, fallbackRoute: '/reader');
  }

  /// 打开章节阅读页。
  ///
  /// 带偏移（书签点按）用 `entry=offset` 精确定位；显式选章用 `entry=chapter`
  /// 进章首；继续阅读不传 entry，走续读恢复意图。
  void _openChapterRoute(
    String itemId,
    String chapterId, {
    required bool resume,
    int? charOffset,
  }) {
    final query = <String, String>{};
    if (charOffset != null && charOffset > 0) {
      query['entry'] = 'offset';
      query['offset'] = '$charOffset';
    } else if (!resume) {
      query['entry'] = 'chapter';
    }
    final suffix = query.isEmpty ? '' : '?${Uri(queryParameters: query).query}';
    context.push(
      '/reader/items/${Uri.encodeComponent(itemId)}/chapters/'
      '${Uri.encodeComponent(chapterId)}$suffix',
    );
  }

  @override
  Widget build(BuildContext context) {
    // 桌面统一壳已提供标题栏与侧栏：书籍详情换成样例的桌面版式，
    // 移动/平板继续走模块详情视图。
    if (DesktopShellScope.isHosted(context)) {
      return DesktopBookDetailPage(itemId: widget.itemId);
    }
    final detailAsync = ref.watch(readerItemDetailProvider(widget.itemId));

    final detailItem = detailAsync.asData?.value.item;
    final hosted = MobileShellScope.isHosted(context);
    // 书籍空间自带顶栏（返回 + 滚动淡入标题 + 编辑），骨架不再重复挂页头；
    // 但在详情尚未就绪（加载中或错误态）时仍保留返回顶栏，防止无逃生出口。
    final usesBookSpace =
        detailItem != null &&
        (detailItem.isComic ||
            hosted ||
            detailItem.itemType.toUpperCase() == 'PDF');
    return ReaderPageScaffold(
      target: ReaderPageTarget.library,
      enablePopGuard: false,
      childOwnScroll: true,
      hostedSurface: true,
      headerPadding: EdgeInsets.zero,
      header:
          usesBookSpace
              ? null
              : hosted
              ? ReaderDetailHeader(
                title: AppLocalizations.of(context).bookDetailHeader,
                onBack: _handleBack,
                actions: [
                  if (detailItem != null)
                    MobileGlassIconButton(
                      tooltip: AppLocalizations.of(context).coreMore,
                      vector: OmniIcons.more,
                      onPressed: () => _openBookActions(detailItem),
                    ),
                ],
              )
              : _DetailBackBar(onTap: _handleBack),
      child: detailAsync.when(
        data: (detail) {
          final item = detail.item;
          if (item.isComic) {
            return HostedComicDetail(
              item: item,
              progress: detail.progress,
              bookshelfBusy: _bookshelfBusy,
              onToggleBookshelf: _toggleBookshelf,
              onBack: _handleBack,
              onOpenMore: () => _openBookActions(item),
            );
          }
          if (MobileShellScope.isHosted(context) ||
              item.itemType.toUpperCase() == 'PDF') {
            final isPdf = item.itemType.toUpperCase() == 'PDF';
            return BookDetailSpace(
              itemId: item.id,
              bookshelfBusy: _bookshelfBusy,
              bookshelfAdded: item.addedToBookshelf,
              onToggleBookshelf: _toggleBookshelf,
              onBack: _handleBack,
              onOpenMore: () => _openBookActions(item),
              onReadChapter:
                  (chapterId, {required resume, int? charOffset}) =>
                      _openChapterRoute(
                        item.id,
                        chapterId,
                        resume: resume,
                        charOffset: charOffset,
                      ),
              onReadOverride:
                  isPdf
                      ? () => context.push(
                        '/reader/pdfs/${Uri.encodeComponent(item.id)}/read',
                      )
                      : null,
              onStartFromBeginning:
                  isPdf
                      ? () => context.push(
                        '/reader/pdfs/${Uri.encodeComponent(item.id)}/read?fromStart=1',
                      )
                      : null,
              hasProgressOverride:
                  isPdf
                      ? (detail.progress?.progressPercent ??
                              item.progressPercent ??
                              0) >
                          0
                      : null,
            );
          }
          final bookAsync = ref.watch(parsedBookProvider(widget.itemId));
          final parsedBook = bookAsync.asData?.value;
          return ReaderDetailTextContent(
            item: _buildEffectiveItem(item, parsedBook),
            progress: detail.progress,
            chapters: parsedBook?.chapters ?? const [],
            bookshelfBusy: _bookshelfBusy,
            onToggleBookshelf: _toggleBookshelf,
            onReadChapter:
                (chapterId, {required resume, int? charOffset}) =>
                    _openChapterRoute(
                      item.id,
                      chapterId,
                      resume: resume,
                      charOffset: charOffset,
                    ),
            onEditMetadata: () => showReaderMetadataSheet(context, item.id),
            onExtractLocalMetadata:
                () => unawaited(_extractLocalMetadata(item)),
            onMatchMetadata: () => unawaited(_matchMetadata(item)),
            onReparse: _reparse,
            onDelete: _deleteItem,
          );
        },
        error:
            (error, stackTrace) => AppErrorView(
              message: errorReason(error, AppLocalizations.of(context)),
              onRetry:
                  () => ref.invalidate(readerItemDetailProvider(widget.itemId)),
            ),
        loading: () => AppLoading(),
      ),
    );
  }

  Future<void> _toggleBookshelf() async {
    setState(() => _bookshelfBusy = true);
    try {
      final currentAdded =
          ref
              .read(readerItemDetailProvider(widget.itemId))
              .asData
              ?.value
              .item
              .addedToBookshelf ??
          false;
      await ref
          .read(readerCenterControllerProvider.notifier)
          .setBookshelf(widget.itemId, onBookshelf: !currentAdded);
      if (mounted) {
        ref.invalidate(readerItemDetailProvider(widget.itemId));
        ref.invalidate(readerCenterControllerProvider);
      }
    } on Exception catch (error) {
      if (!mounted) return;
      showReaderSnackBar(
        context,
        describeUserFacingError(
          error,
          l10n: AppLocalizations.of(context),
        ).displayMessage,
      );
    } finally {
      if (mounted) {
        setState(() => _bookshelfBusy = false);
      }
    }
  }

  Future<void> _reparse() async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(readerCenterControllerProvider.notifier)
          .reparseItem(widget.itemId);
      if (!mounted) {
        return;
      }
      ref.invalidate(readerItemDetailProvider(widget.itemId));
      showReaderSnackBar(
        context,
        l10n.readerDetailReparseQueued,
        action: SnackBarAction(
          label: l10n.readerDetailViewTasks,
          onPressed: () => context.go('/tasks'),
        ),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      showReaderSnackBar(
        context,
        describeUserFacingError(
          error,
          l10n: AppLocalizations.of(context),
        ).displayMessage,
      );
    }
  }

  Future<void> _deleteItem({bool cascade = false}) async {
    final itemTitle =
        ref
            .read(readerItemDetailProvider(widget.itemId))
            .asData
            ?.value
            .item
            .title ??
        '';
    try {
      await ref
          .read(readerCenterControllerProvider.notifier)
          .deleteItem(widget.itemId, cascade: cascade);
      if (!mounted) return;
      showReaderSnackBar(
        context,
        AppLocalizations.of(context).readerDeletedItem(itemTitle),
      );
      context.go('/reader');
    } on Exception {
      if (!mounted) return;
      showReaderSnackBar(
        context,
        AppLocalizations.of(context).readerDeleteItemFailed,
      );
    }
  }

  /// 详情页动作排的「更多」：面板先收起，再执行被选动作。
  Future<void> _openBookActions(ReaderItem? item) async {
    if (item == null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final localSnapshot =
        ReaderLocalProgress.isInitialized
            ? ReaderProgressSnapshot.fromLocal(
              await ReaderLocalProgress.loadLatest(item.id),
            )
            : null;
    if (!mounted) {
      return;
    }
    final detail =
        ref.read(readerItemDetailProvider(widget.itemId)).asData?.value;
    final progress = ReaderProgressSnapshot.displayBookProgress(
      local: localSnapshot,
      server: ReaderProgressSnapshot.fromServer(detail?.progress),
      itemProgress: item.progressPercent,
    );
    final chapters = _chaptersFor(item);
    final completed = item.isCompleted || progress >= 0.90;
    final canManageLibrary =
        ref.read(userCapabilitiesProvider).canManageMediaLibrary;
    final rows = <ReaderActionRow>[
      ReaderActionRow(
        icon: completed ? OmniIcons.eye : OmniIcons.check,
        label:
            '设置阅读状态（${item.isCompleted
                ? '已读完'
                : item.isReading
                ? '在读'
                : '未读'}）',
        onTap: () {
          unawaited(
            showReaderStatusPickerDialog(
              context,
              ref,
              item: item,
              chapters: chapters,
            ).then((ok) {
              if (ok && mounted) {
                showReaderSnackBar(context, '阅读状态已更新');
              }
            }),
          );
        },
      ),
      ReaderActionRow(
        icon: OmniIcons.list,
        label:
            item.collectionIds.isEmpty
                ? '加入自定义书单'
                : '管理书单（已加入 ${item.collectionIds.length} 个）',
        onTap: () {
          unawaited(
            showReaderCollectionPickerDialog(
              context,
              ref,
              itemIds: <String>[item.id],
              initialCollectionIds: item.collectionIds.toSet(),
              singleItemToggleMode: true,
            ).then((ok) {
              if (ok && mounted) {
                showReaderSnackBar(context, '书单归类已更新');
              }
            }),
          );
        },
      ),
      ReaderActionRow(
        icon: item.addedToBookshelf ? OmniIcons.close : OmniIcons.book,
        label:
            item.addedToBookshelf
                ? l10n.readerRemoveFromBookshelf
                : l10n.readerAddToBookshelf,
        onTap: () => unawaited(_toggleBookshelf()),
      ),
      ReaderActionRow(
        icon: OmniIcons.link,
        label: l10n.filesCopyLink,
        onTap: () => unawaited(_copyLink(item)),
      ),
      ReaderActionRow(
        icon: OmniIcons.sparkle,
        label: l10n.readerDetailManageBook,
        onTap: () => unawaited(_openManageBook(item)),
      ),
      if (canManageLibrary)
        ReaderActionRow(
          icon: OmniIcons.trash,
          label: l10n.readerDetailRemoveFromLibrary,
          danger: true,
          onTap: () => unawaited(_confirmPermanentDelete(item)),
        ),
    ];
    final ambience = MobileSheetAmbience.capture(context);
    await showMobileModalSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: context.env.modalScrim,
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: ambience.wrap(
              ReaderDetailActionSheet(
                title: item.title,
                eyebrow:
                    item.isDisplayedAsComic
                        ? l10n.desktopBookTypeComic
                        : l10n.desktopBookTypeBook,
                rows: rows,
              ),
            ),
          ),
    );
  }

  /// 文本条目才有章节清单；漫画与 PDF 的进度落点由各自阅读路由负责。
  List<ReaderChapter> _chaptersFor(ReaderItem item) {
    if (item.isComic || item.itemType.toUpperCase() == 'PDF') {
      return const <ReaderChapter>[];
    }
    final parsedBook = ref.read(parsedBookProvider(item.id)).asData?.value;
    final parsed = parsedBook?.chapters;
    if (parsed == null) {
      return const <ReaderChapter>[];
    }
    return parsed
        .asMap()
        .entries
        .map((entry) => ReaderChapter.fromParsed(entry.key, entry.value))
        .toList();
  }

  Future<void> _copyLink(ReaderItem item) async {
    final l10n = AppLocalizations.of(context);
    final baseUrl = await ref.read(webShareBaseUrlResolverProvider).resolve();
    if (!mounted) {
      return;
    }
    final normalizedBase =
        baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;
    final url =
        '$normalizedBase/#/reader/items/${Uri.encodeComponent(item.id)}';
    final copied = await copyTextToClipboard(url);
    if (!mounted) {
      return;
    }
    showReaderSnackBar(
      context,
      copied ? l10n.desktopFilesLinkCopied : l10n.clipboardCopyFailed,
    );
  }

  /// 「管理书籍」面板：编辑详情 / 重新解析 / 文件信息。
  Future<void> _openManageBook(ReaderItem item) async {
    final canEdit = ref.read(mediaWriteCapabilityProvider);
    final canReparse = ref.read(userCapabilitiesProvider).canManageMediaLibrary;
    final pageCount = _pageCountFor(item);
    final ambience = MobileSheetAmbience.capture(context);
    await showMobileModalSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: context.env.modalScrim,
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: ambience.wrap(
              ReaderBookManageSheet(
                item: item,
                pageCount: pageCount,
                canEdit: canEdit,
                canReparse: canReparse,
                onEditMetadata: () => showReaderMetadataSheet(context, item.id),
                onExtractLocalMetadata:
                    () => unawaited(_extractLocalMetadata(item)),
                onMatchMetadata: () => unawaited(_matchMetadata(item)),
                onReparse: () => unawaited(_reparse()),
              ),
            ),
          ),
    );
  }

  Future<void> _extractLocalMetadata(ReaderItem item) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(readerCenterControllerProvider.notifier)
          .extractLocalMetadata(item.id);
      if (!mounted) return;
      ref.invalidate(readerItemDetailProvider(item.id));
      showReaderSnackBar(context, l10n.readerExtractLocalSuccess);
    } on Exception catch (error) {
      if (!mounted) return;
      showReaderSnackBar(
        context,
        describeUserFacingError(error, l10n: l10n).displayMessage,
      );
    }
  }

  Future<void> _matchMetadata(ReaderItem item) async {
    final l10n = AppLocalizations.of(context);
    final applied = await showReaderMetadataScrapeDialog(context, item);
    if (applied == true && mounted) {
      ref.invalidate(readerItemDetailProvider(item.id));
      showReaderSnackBar(context, l10n.readerMatchMetadataApplied);
    }
  }

  int? _pageCountFor(ReaderItem item) {
    if (item.isComic) {
      final manifest =
          ref
              .read(comicManifestMonitorProvider(item.id))
              .asData
              ?.value
              .manifest;
      return manifest?.pages.length;
    }
    final chapters = _chaptersFor(item);
    if (chapters.isEmpty) {
      return null;
    }
    return chapters
        .map((chapter) => chapter.pageCount ?? 0)
        .fold<int>(0, (sum, value) => sum + value);
  }

  /// 删除确认：默认仅移出阅读库，由用户显式勾选决定是否级联永久删除源文件（与桌面端口径一致）。
  Future<void> _confirmPermanentDelete(ReaderItem item) async {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    var deleteSourceFile = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Text(l10n.readerConfirmDelete),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.readerConfirmDeleteMsg(item.title)),
                    const SizedBox(height: 12),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap:
                          () => setDialogState(
                            () => deleteSourceFile = !deleteSourceFile,
                          ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Checkbox(
                              value: deleteSourceFile,
                              onChanged:
                                  (v) => setDialogState(
                                    () => deleteSourceFile = v ?? false,
                                  ),
                            ),
                            Expanded(
                              child: Text(
                                isZh
                                    ? '同时永久删除源文件（不可恢复）'
                                    : 'Also permanently delete source file',
                                style: Theme.of(
                                  context,
                                ).textTheme.bodySmall?.copyWith(
                                  color:
                                      deleteSourceFile
                                          ? Theme.of(context).colorScheme.error
                                          : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: Text(l10n.coreCancel),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error,
                      foregroundColor: Theme.of(context).colorScheme.onError,
                    ),
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    child: Text(l10n.coreDelete),
                  ),
                ],
              );
            },
          ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await _deleteItem(cascade: deleteSourceFile);
  }

  /// 使用解析的元数据覆盖 API 数据（如果 API 数据是临时文件名）
  ReaderItem _buildEffectiveItem(ReaderItem apiItem, ParsedBook? parsedBook) {
    if (parsedBook == null) return apiItem;

    final parsedTitle = parsedBook.title;
    final parsedAuthor = parsedBook.author;
    final needsTitleUpdate =
        parsedTitle != null &&
        parsedTitle.isNotEmpty &&
        parsedTitle != apiItem.title;
    final needsAuthorUpdate =
        parsedAuthor != null &&
        parsedAuthor.isNotEmpty &&
        apiItem.authorName == null;

    if (!needsTitleUpdate && !needsAuthorUpdate) return apiItem;

    return ReaderItem(
      id: apiItem.id,
      createdAt: apiItem.createdAt,
      fileNodeId: apiItem.fileNodeId,
      itemType: apiItem.itemType,
      title: needsTitleUpdate ? parsedTitle : apiItem.title,
      authorName: needsAuthorUpdate ? parsedAuthor : apiItem.authorName,
      coverUrl: apiItem.coverUrl,
      description: apiItem.description,
      publisher: apiItem.publisher,
      language: apiItem.language,
      rating: apiItem.rating,
      progressPercent: apiItem.progressPercent,
      updatedAt: apiItem.updatedAt,
      addedToBookshelf: apiItem.addedToBookshelf,
      spaceType: apiItem.spaceType,
      currentChapterTitle: apiItem.currentChapterTitle,
      metadataStatus: apiItem.metadataStatus,
      metadataSource: apiItem.metadataSource,
      releaseDate: apiItem.releaseDate,
      genres: apiItem.genres,
      serialStatus: apiItem.serialStatus,
      readingStatus: apiItem.readingStatus,
      statusManual: apiItem.statusManual,
      completedAt: apiItem.completedAt,
      lastReadAt: apiItem.lastReadAt,
      collectionIds: apiItem.collectionIds,
      isbn: apiItem.isbn,
      contentKind: apiItem.contentKind,
      importStatus: apiItem.importStatus,
      parseErrorCode: apiItem.parseErrorCode,
      parseErrorMessage: apiItem.parseErrorMessage,
      readerType: apiItem.readerType,
      seriesName: apiItem.seriesName,
      volumeNumber: apiItem.volumeNumber,
      coverImageUrl: apiItem.coverImageUrl,
      hasManualMetadataOverride: apiItem.hasManualMetadataOverride,
      manifestVersion: apiItem.manifestVersion,
    );
  }
}

/// 详情页固定页头返回条：通栏底边框，点击区域仅按钮内容。
class _DetailBackBar extends StatelessWidget {
  const _DetailBackBar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rc = context.readerColors;
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: rc.outlineVariant)),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 48,
            padding: EdgeInsets.symmetric(
              horizontal: MediaQuery.sizeOf(context).width >= 1024 ? 32 : 24,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.arrow_back_rounded,
                  size: 16,
                  color: rc.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.coreBack,
                  style: TextStyle(
                    color: rc.onSurfaceVariant,
                    fontSize: AppTypography.bodyMedium,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
