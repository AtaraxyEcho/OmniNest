import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

/// 目录区块的状态外壳：清单就绪列章节，仍在解析给静态骨架，解析失败给重试入口。
///
/// 三态都要占住同一块位置：直接塌成 `SizedBox.shrink()` 时，读者分不清
/// "书还在后台解析"和"这本书没有目录"，也没有任何重试入口。
class BookDetailChapterSection extends StatelessWidget {
  const BookDetailChapterSection({
    required this.bookAsync,
    required this.chapters,
    required this.progress,
    required this.onRetry,
    required this.onOpenChapter,
    super.key,
  });

  final AsyncValue<ParsedBook> bookAsync;
  final List<ReaderChapter> chapters;
  final double progress;
  final VoidCallback onRetry;
  final ValueChanged<String> onOpenChapter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (chapters.isNotEmpty) {
      return _ChapterList(
        chapters: chapters,
        progress: progress,
        onOpenChapter: onOpenChapter,
      );
    }
    final failure = bookAsync.error;
    if (failure != null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _ContentsHeader(),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      errorReason(failure, AppLocalizations.of(context)),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onRetry,
                    style: TextButton.styleFrom(
                      foregroundColor: context.env.ink,
                      minimumSize: const Size(48, 38),
                    ),
                    child: Text(l10n.readerRetry),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _ContentsHeader(),
            const SizedBox(height: 14),
            for (final width in <double>[1.0, 0.82, 0.68])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: MobileSkeletonBlock(height: 16, width: width * 320),
              ),
          ],
        ),
      ),
    );
  }
}

/// 目录区块的标题排（CONTENTS + 章节数）。清单未就绪时章节数为空。
class _ContentsHeader extends StatelessWidget {
  const _ContentsHeader({this.chapterCount});

  final int? chapterCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.bookDetailContents.toUpperCase(),
                style: TextStyle(
                  color: context.env.white43,
                  fontSize: AppTypography.labelMicro,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                l10n.bookDetailChapters,
                style: TextStyle(
                  color: context.env.ink,
                  fontSize: AppTypography.titleLarge,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
        ),
        if (chapterCount != null)
          TextButton(
            onPressed: null,
            style: TextButton.styleFrom(
              foregroundColor: context.env.white70,
              minimumSize: const Size(48, 38),
              textStyle: const TextStyle(fontSize: AppTypography.labelSmall),
            ),
            child: Text(l10n.bookDetailChapterCount(chapterCount!)),
          ),
      ],
    );
  }
}

/// 章节目录：CONTENTS 头 + 衬线序号行 + 已读对勾。
class _ChapterList extends StatelessWidget {
  const _ChapterList({
    required this.chapters,
    required this.progress,
    required this.onOpenChapter,
  });

  final List<ReaderChapter> chapters;
  final double progress;
  final ValueChanged<String> onOpenChapter;

  @override
  Widget build(BuildContext context) {
    // 全量列出：分卷 EPUB 的正文在 level>0，只留顶级就把整本书的正文藏没了，
    // 目录计数也只剩卷数。判据与桌面详情页的章节页签一致，深层级靠缩进表达。
    final readCount = (progress * chapters.length).floor();
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 22),
            child: _ContentsHeader(chapterCount: chapters.length),
          ),
        ),
        SliverList.builder(
          itemCount: chapters.length,
          itemBuilder:
              (context, index) => _ChapterRow(
                chapter: chapters[index],
                index: index,
                level: chapters[index].level,
                read: index < readCount,
                onOpen: () => onOpenChapter(chapters[index].id),
              ),
        ),
      ],
    );
  }
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    required this.chapter,
    required this.index,
    required this.level,
    required this.read,
    required this.onOpen,
  });

  final ReaderChapter chapter;
  final int index;

  /// 目录层级：每层左移一档，读者能看出哪一章属于哪一卷。
  final int level;
  final bool read;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final label = chapter.title.isNotEmpty ? chapter.title : '${index + 1}';
    return MobilePressable(
      semanticLabel: label,
      onTap: onOpen,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.env.line07)),
        ),
        child: Padding(
          // 层级缩进：卷下的章往右一档，最多三档，深到看不齐左边缘时不再缩。
          padding: EdgeInsets.only(left: 12.0 * level.clamp(0, 3)),
          child: Row(
            children: [
              SizedBox(
                width: 34,
                child: Text(
                  (index + 1).toString().padLeft(2, '0'),
                  style: TextStyle(
                    color: context.env.ink40,
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.titleMedium,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.env.ink,
                        fontSize: AppTypography.labelSmall,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (chapter.pageCount != null && chapter.pageCount! > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          AppLocalizations.of(
                            context,
                          ).bookDetailChapterPages(chapter.pageCount!),
                          style: TextStyle(
                            color: context.env.inkMuted,
                            fontSize: AppTypography.labelMicro,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              OmniIcon(
                icon: read ? OmniIcons.check : OmniIcons.chevron,
                size: 17,
                color: read ? context.env.accentInk : context.env.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
