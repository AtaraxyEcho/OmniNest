import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_tab_transition.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/route_exit.dart';

import 'desktop_book_metadata_dialog.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

/// 书目详情的四个页签（样例 `BookDetail`：About / Chapters / Notes / Activity）。
/// 从主页面拆出，主页只负责英雄区与统计条，避免单文件越过 800 行闸门。
class DesktopBookDetailTabs extends ConsumerStatefulWidget {
  const DesktopBookDetailTabs({
    required this.item,
    required this.chapters,
    required this.progress,
    required this.onOpenChapter,
    required this.onRetryChapters,
    this.chaptersLoading = false,
    this.chaptersError = false,
    super.key,
  });

  final ReaderItem item;
  final List<ReaderChapter> chapters;
  final ReaderProgress? progress;
  final ValueChanged<ReaderChapter> onOpenChapter;

  /// 章节清单来自 `/text/manifest`，解析未完成时给骨架而不是空态。
  final bool chaptersLoading;
  final bool chaptersError;
  final VoidCallback onRetryChapters;

  @override
  ConsumerState<DesktopBookDetailTabs> createState() =>
      _DesktopBookDetailTabsState();
}

class _DesktopBookDetailTabsState extends ConsumerState<DesktopBookDetailTabs> {
  int _tab = 0;
  bool _busy = false;
  bool _showFullDescription = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tabBar = Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Align(
        alignment: Alignment.centerLeft,
        child: DesktopSeg<int>(
          options: const [0, 1, 2, 3],
          value: _tab,
          labelOf:
              (value) => switch (value) {
                0 => l10n.readerDetailInfo,
                1 => l10n.readerDetailChapters,
                2 => l10n.readerNavNotes,
                _ => l10n.desktopBookActivity,
              },
          onChanged: (value) => setState(() => _tab = value),
        ),
      ),
    );
    if (_tab == 1 && widget.chapters.isNotEmpty) {
      return _chaptersSliver(skin, tabBar);
    }
    if (_tab == 2) {
      return _notesSliver(l10n, skin, tabBar);
    }
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tabBar,
          DesktopTabTransition(
            tabIndex: _tab,
            child: KeyedSubtree(
              key: ValueKey<int>(_tab),
              child: switch (_tab) {
                0 => _overview(l10n, skin),
                1 => _chaptersEmptyOrError(l10n),
                _ => _activity(l10n, skin),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _overview(AppLocalizations l10n, DesktopSkin skin) {
    final item = widget.item;
    final tone = DesktopCanvasTextTone.of(context);
    final genres = item.genres ?? const <String>[];
    final description = (item.description ?? '').trim();
    // 样例始终把描述限制在三行，展开状态只作用于这段描述，不能把
    // 详情页其它分区一起撑开；短描述仍保留同一处 Read more 操作位。
    final canExpandDescription = description.isNotEmpty;
    final about = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: AnimatedSize(
            duration: DesktopMotion.fade,
            curve: DesktopMotion.ease,
            alignment: Alignment.topLeft,
            child: Text(
              description.isEmpty ? l10n.desktopMoviesNoOverview : description,
              key: ValueKey(
                '${_showFullDescription ? 'expanded' : 'collapsed'}:$description',
              ),
              maxLines:
                  canExpandDescription && !_showFullDescription ? 3 : null,
              overflow:
                  canExpandDescription && !_showFullDescription
                      ? TextOverflow.ellipsis
                      : TextOverflow.visible,
              style: DesktopType.detailProse(
                tone.text2,
              ).copyWith(shadows: tone.textShadows),
            ),
          ),
        ),
        if (canExpandDescription)
          DesktopLink(
            label:
                _showFullDescription
                    ? l10n.desktopMoviesShowLess
                    : l10n.desktopMoviesReadMore,
            color: tone.onDarkBackdrop ? tone.accent : null,
            shadows: tone.textShadows,
            trailing: false,
            onPressed:
                () => setState(
                  () => _showFullDescription = !_showFullDescription,
                ),
          ),
        if (genres.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final genre in genres) DesktopChip(genre)],
          ),
        ],
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            DesktopButton(
              label: l10n.desktopBookEditMetadata,
              icon: DesktopIcons.edit,
              variant: DesktopButtonVariant.soft,
              onPressed: _busy ? null : _editMetadata,
            ),
            DesktopButton(
              label: l10n.desktopBookReparse,
              icon: DesktopIcons.restore,
              variant: DesktopButtonVariant.soft,
              busy: _busy,
              onPressed: _busy ? null : _reparse,
            ),
            DesktopButton(
              label: l10n.desktopBookRemove,
              icon: DesktopIcons.close,
              variant: DesktopButtonVariant.dangerGhost,
              onPressed: _busy ? null : _remove,
            ),
          ],
        ),
      ],
    );
    final spec = Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 0, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.desktopBookDetails.toUpperCase(),
            style: DesktopType.eyebrow(
              tone.text3,
            ).copyWith(shadows: tone.textShadows),
          ),
          const SizedBox(height: 12),
          _specRow(tone, l10n.desktopBookFormat, item.itemType),
          _specRow(tone, l10n.desktopBookContent, item.contentKind),
          _specRow(
            tone,
            l10n.desktopBookPublisher,
            (item.publisher ?? '').trim().isEmpty ? '—' : item.publisher!,
          ),
          _specRow(
            tone,
            l10n.desktopBookLanguage,
            (item.language ?? '').trim().isEmpty ? '—' : item.language!,
          ),
          _specRow(
            tone,
            l10n.desktopBookParsing,
            (item.importStatus ?? '').trim().isEmpty
                ? (item.parseErrorCode ?? l10n.desktopBookReadable)
                : item.importStatus!,
          ),
          _specRow(
            tone,
            l10n.desktopBookAdded,
            item.createdAt == null ? '—' : _shortDate(item.createdAt!),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // DesktopBookDetailPage 页面最大宽 1080px，按容器实际宽 < 720 折为单列，
        // 让 1080p/1440p 视口正常呈现原型 1.35fr / 0.9fr 双栏布局。
        if (constraints.maxWidth < 720) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [about, const SizedBox(height: 20), spec],
          );
        }
        final specWidth = math.max(280.0, (constraints.maxWidth - 40) / 2.3);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: about),
            const SizedBox(width: 40),
            SizedBox(width: specWidth, child: spec),
          ],
        );
      },
    );
  }

  Widget _specRow(DesktopCanvasTextTone tone, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: DesktopType.caption(
                tone.text3,
              ).copyWith(shadows: tone.textShadows),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.dense(
                tone.text,
              ).copyWith(shadows: tone.textShadows),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chaptersEmptyOrError(AppLocalizations l10n) {
    if (widget.chaptersLoading && widget.chapters.isEmpty) {
      return const DesktopSkeletonRows(count: 6, avatar: false);
    }
    if (widget.chaptersError && widget.chapters.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _placeholder(l10n.readerChapterLoadFailed),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: DesktopButton(
              label: l10n.coreRetry,
              variant: DesktopButtonVariant.ghost,
              onPressed: widget.onRetryChapters,
            ),
          ),
        ],
      );
    }
    return _placeholder(l10n.desktopBookNoChapters);
  }

  /// 长篇目录走 `SliverList.builder` 按需构建，避免数百至上千章一次性挂载卡顿。
  Widget _chaptersSliver(DesktopSkin skin, Widget tabBar) {
    const r = Radius.circular(DesktopMetrics.radiusCard);
    final count = widget.chapters.length;
    return SliverList.builder(
      itemCount: count + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return tabBar;
        }
        final i = index - 1;
        final isFirst = i == 0;
        final isLast = i == count - 1;
        final borderRadius = BorderRadius.vertical(
          top: isFirst ? r : Radius.zero,
          bottom: isLast ? r : Radius.zero,
        );
        return RepaintBoundary(
          child: DesktopSurfaceContext(
            onCardSurface: true,
            child: Container(
              decoration: BoxDecoration(
                color: skin.panel,
                borderRadius: borderRadius,
                border: Border(
                  left: BorderSide(color: skin.line),
                  right: BorderSide(color: skin.line),
                  top: isFirst ? BorderSide(color: skin.line) : BorderSide.none,
                  bottom:
                      isLast ? BorderSide(color: skin.line) : BorderSide.none,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: _ChapterRow(
                chapter: widget.chapters[i],
                index: i,
                current: widget.chapters[i].id == widget.progress?.chapterId,
                first: isFirst,
                onTap: () => widget.onOpenChapter(widget.chapters[i]),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _notesSliver(AppLocalizations l10n, DesktopSkin skin, Widget tabBar) {
    final annotations = ref.watch(
      readerItemAnnotationsProvider(widget.item.id),
    );
    final bookmarks = ref.watch(readerItemBookmarksProvider(widget.item.id));
    final loading =
        annotations.isLoading && !annotations.hasValue ||
        bookmarks.isLoading && !bookmarks.hasValue;
    if (loading) {
      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            tabBar,
            const DesktopSkeletonRows(count: 3, avatar: false),
          ],
        ),
      );
    }
    final marks = annotations.asData?.value ?? const <ReaderAnnotation>[];
    final saved = bookmarks.asData?.value ?? const <ReaderBookmark>[];
    if (marks.isEmpty && saved.isEmpty) {
      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [tabBar, _placeholder(l10n.desktopBookNoNotes)],
        ),
      );
    }
    final chapterTitles = <String, String>{
      for (final chapter in widget.chapters) chapter.id: chapter.title,
    };
    final total = marks.length + saved.length;
    return SliverList.builder(
      itemCount: total + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return tabBar;
        }
        final i = index - 1;
        if (i < marks.length) {
          final mark = marks[i];
          return RepaintBoundary(
            child: _NoteCard(
              quote: mark.highlightText ?? '',
              note: mark.note ?? '',
              meta:
                  '${(mark.chapterId != null ? chapterTitles[mark.chapterId!] : null) ?? l10n.desktopBookHighlight}'
                  '${mark.createdAt == null ? '' : ' · ${_shortDate(mark.createdAt!)}'}',
              color: _parseColor(mark.color),
            ),
          );
        }
        final bookmark = saved[i - marks.length];
        return RepaintBoundary(
          child: _NoteCard(
            quote: bookmark.chapterTitle ?? l10n.desktopBookBookmark,
            note: bookmark.note ?? '',
            meta:
                '${normalizeReaderProgressPercent(bookmark.progressPercent).round()}%'
                '${bookmark.createdAt == null ? '' : ' · ${_shortDate(bookmark.createdAt!)}'}',
            color: skin.warm,
            bookmark: true,
          ),
        );
      },
    );
  }

  Widget _activity(AppLocalizations l10n, DesktopSkin skin) {
    final stats = ref.watch(readerStatsOverviewProvider);
    return stats.when(
      loading: () => const DesktopSkeletonRows(count: 3, avatar: false),
      error:
          (error, _) => _placeholder(
            failureToast(l10n, l10n.desktopBookNoActivity, error),
          ),
      data: (value) {
        final days =
            value.dailyMinutes.length > 7
                ? value.dailyMinutes.sublist(value.dailyMinutes.length - 7)
                : value.dailyMinutes;
        if (days.isEmpty) {
          return _placeholder(l10n.desktopBookNoActivity);
        }
        final maxMinutes = days
            .map((day) => day.minutes)
            .fold<int>(1, math.max);
        return Container(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
          decoration: BoxDecoration(
            color: skin.panel,
            borderRadius: BorderRadius.circular(DesktopMetrics.radiusCard),
            border: Border.all(color: skin.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.desktopBookActivityScope,
                style: DesktopType.caption(skin.text3),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 120,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final day in days)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: FractionallySizedBox(
                                    heightFactor: (day.minutes / maxMinutes)
                                        .clamp(0.04, 1.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: skin.accent.withValues(
                                          alpha: 0.8,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _weekday(context, day.date),
                                style: DesktopType.nano(skin.text3),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.desktopBookActivitySummary(
                  value.completedCount,
                  value.inProgressCount,
                ),
                style: DesktopType.caption(skin.text3),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _placeholder(String message) {
    final skin = DesktopSkin.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 24),
      decoration: BoxDecoration(
        color: skin.panel,
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusCard),
        border: Border.all(color: skin.line),
      ),
      child: Column(
        children: [
          Icon(DesktopIcons.book, size: 22, color: skin.text3),
          const SizedBox(height: 10),
          Text(message, style: DesktopType.dense(skin.text2)),
        ],
      ),
    );
  }

  Future<void> _editMetadata() async {
    // 样例 MetaEditor 是右侧抽屉（`ui.tsx` 的 Drawer + Portal 全窗口 scrim）。
    // 保存/恢复成功提示已由抽屉内部按动作区分弹出，此处仅刷新详情避免重复 Toast。
    final saved = await showDesktopDrawer<bool>(
      context,
      width: 480,
      builder: (_) => DesktopBookMetadataDrawer(item: widget.item),
    );
    if (saved == true && mounted) {
      ref.invalidate(readerItemDetailProvider(widget.item.id));
    }
  }

  Future<void> _reparse() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopConfirm(
      context,
      title: l10n.desktopBookReparse,
      message: l10n.desktopBookReparseConfirm,
      confirmLabel: l10n.desktopBookReparse,
      cancelLabel: l10n.coreCancel,
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(readerCenterControllerProvider.notifier)
          .reparseItem(widget.item.id);
      if (!mounted) {
        return;
      }
      ref.invalidate(readerItemDetailProvider(widget.item.id));
      ref.invalidate(readerDashboardProvider);
      showDesktopToast(
        context,
        l10n.desktopBookReparsed,
        kind: DesktopToastKind.success,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          errorReason(error, l10n),
          kind: DesktopToastKind.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _remove() async {
    final l10n = AppLocalizations.of(context);
    final phrase = widget.item.title;
    final confirmed =
        await showDesktopDialog<bool>(
          context,
          builder: (dialogContext) {
            return _DesktopPhraseConfirmDialog(
              title: l10n.desktopBookRemove,
              message: l10n.desktopBookRemoveMessage,
              confirmPhrase: phrase,
              confirmLabel: l10n.desktopBookRemove,
              cancelLabel: l10n.desktopCancel,
            );
          },
        ) ??
        false;
    if (!confirmed || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(readerCenterControllerProvider.notifier)
          .deleteItem(widget.item.id, cascade: false);
      if (!mounted) {
        return;
      }
      showDesktopToast(
        context,
        l10n.desktopBookRemoved,
        kind: DesktopToastKind.success,
      );
      exitDetailRoute(context, fallbackRoute: DesktopRoutes.reader);
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          errorReason(error, l10n),
          kind: DesktopToastKind.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.quote,
    required this.note,
    required this.meta,
    required this.color,
    this.bookmark = false,
  });

  final String quote;
  final String note;
  final String meta;
  final Color color;
  final bool bookmark;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DesktopSurfaceContext(
        onCardSurface: true,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(DesktopMetrics.radius),
          child: ColoredBox(
            color: skin.panel,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 3, child: ColoredBox(color: color)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(13, 12, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (bookmark) ...[
                                Icon(
                                  DesktopIcons.bookmark,
                                  size: 14,
                                  color: color,
                                ),
                                const SizedBox(width: 6),
                              ],
                              Expanded(
                                child: Text(
                                  quote,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.body(skin.text),
                                ),
                              ),
                            ],
                          ),
                          if (note.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(note, style: DesktopType.dense(skin.text2)),
                          ],
                          const SizedBox(height: 6),
                          Text(meta, style: DesktopType.caption(skin.text3)),
                        ],
                      ),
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

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    required this.chapter,
    required this.index,
    required this.current,
    required this.first,
    required this.onTap,
  });

  final ReaderChapter chapter;
  final int index;
  final bool current;
  final bool first;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: hovered ? skin.raise : Colors.transparent,
                border:
                    first ? null : Border(top: BorderSide(color: skin.line)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${index + 1}',
                      style: DesktopType.numeric(skin.text3),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      chapter.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.dense(
                        current ? skin.accent : skin.text,
                      ).copyWith(
                        fontWeight: current ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (current)
                    Text(
                      l10n.readerContinueReading,
                      style: DesktopType.caption(skin.accent),
                    )
                  else if (chapter.pageCount != null)
                    Text(
                      '${chapter.pageCount}',
                      style: DesktopType.nano(skin.text3),
                    ),
                ],
              ),
            ),
          ),
    );
  }
}

Color _parseColor(String value) {
  final hex = value.replaceFirst('#', '');
  final parsed = int.tryParse(hex, radix: 16);
  if (parsed == null) {
    return Colors.amber;
  }
  return Color(hex.length <= 6 ? 0xFF000000 | parsed : parsed);
}

String _shortDate(DateTime value) {
  final local = value.toLocal();
  String two(int part) => part.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

String _weekday(BuildContext context, DateTime value) {
  final l10n = AppLocalizations.of(context);
  final names = [
    l10n.weekdayShortMon,
    l10n.weekdayShortTue,
    l10n.weekdayShortWed,
    l10n.weekdayShortThu,
    l10n.weekdayShortFri,
    l10n.weekdayShortSat,
    l10n.weekdayShortSun,
  ];
  return names[(value.weekday - 1).clamp(0, 6)];
}

class _DesktopPhraseConfirmDialog extends StatefulWidget {
  const _DesktopPhraseConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmPhrase,
    required this.confirmLabel,
    required this.cancelLabel,
  });

  final String title;
  final String message;
  final String confirmPhrase;
  final String confirmLabel;
  final String cancelLabel;

  @override
  State<_DesktopPhraseConfirmDialog> createState() =>
      _DesktopPhraseConfirmDialogState();
}

class _DesktopPhraseConfirmDialogState
    extends State<_DesktopPhraseConfirmDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final matched = _controller.text.trim() == widget.confirmPhrase.trim();
    return DesktopDialog(
      title: widget.title,
      width: 440,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.message,
            style: DesktopType.body(skin.text2).copyWith(height: 1.55),
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            controller: _controller,
            hint: widget.confirmPhrase,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        DesktopButton(
          label: widget.cancelLabel,
          variant: DesktopButtonVariant.ghost,
          onPressed: () => closeDesktopModal(context, false),
        ),
        DesktopButton(
          label: widget.confirmLabel,
          variant: DesktopButtonVariant.danger,
          onPressed: matched ? () => closeDesktopModal(context, true) : null,
        ),
      ],
    );
  }
}
