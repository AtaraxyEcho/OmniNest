import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/book_detail_fold.dart';

/// 目录区块（原型 `.rd-block.rd-toc`）：折叠头 + 章节行 + 「显示全部」。
///
/// 三态都要占住同一块位置：直接塌成 `SizedBox.shrink()` 时，读者分不清
/// "书还在后台解析"和"这本书没有目录"，也没有任何重试入口。
class BookDetailChapterSection extends StatefulWidget {
  const BookDetailChapterSection({
    required this.bookAsync,
    required this.chapters,
    required this.progress,
    required this.nowChapterId,
    required this.onRetry,
    required this.onOpenChapter,
    super.key,
  });

  final AsyncValue<ParsedBook> bookAsync;
  final List<ReaderChapter> chapters;
  final double progress;

  /// 当前阅读位置所在章节；为空表示尚未开始阅读。
  final String? nowChapterId;
  final VoidCallback onRetry;
  final ValueChanged<String> onOpenChapter;

  @override
  State<BookDetailChapterSection> createState() =>
      _BookDetailChapterSectionState();
}

/// 行高取原型 `.rd-chrow > button` 的 min-height，用于展开态内层滚动的高度上限换算。
const double _kRowHeight = 52;

class _BookDetailChapterSectionState extends State<BookDetailChapterSection> {
  static const int _collapsedRows = 5;
  static const double _expandedMaxHeight = 340;

  bool _open = true;
  late bool _showAll;
  final ScrollController _listController = ScrollController();

  @override
  void initState() {
    super.initState();
    // 当前章排在折叠线之外时必须先展开，否则读者看不到自己读到哪。
    _showAll = _nowIndex >= _collapsedRows;
    _scheduleRevealNowRow();
  }

  @override
  void dispose() {
    _listController.dispose();
    super.dispose();
  }

  int get _nowIndex {
    final id = widget.nowChapterId;
    if (id == null || id.isEmpty) {
      return -1;
    }
    return widget.chapters.indexWhere((chapter) => chapter.id == id);
  }

  /// 展开后把当前章滚进可视区；折叠态没有内层滚动，滚外层会把页面拽走。
  ///
  /// 行高固定（单行标题 + min-height），按序号换算偏移即可，不需要持有行级
  /// BuildContext；展开动画结束后列表才挂上控制器，所以延后一帧再定位。
  void _scheduleRevealNowRow() {
    if (!_showAll || _nowIndex < 0) {
      return;
    }
    final duration = MotionToken.reduced(context, MotionToken.normal);
    Future<void>.delayed(const Duration(milliseconds: 60), () {
      if (!mounted || !_listController.hasClients) {
        return;
      }
      final position = _listController.position;
      final target = (_nowIndex * _kRowHeight).clamp(
        0.0,
        position.maxScrollExtent,
      );
      _listController.animateTo(
        target,
        duration: duration,
        curve: MotionToken.curve,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chapters = widget.chapters;
    if (chapters.isEmpty) {
      final failure = widget.bookAsync.error;
      return Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ContentsHead(eyebrow: l10n.bookDetailContents, count: null),
            const SizedBox(height: 12),
            if (failure != null)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      errorReason(failure, l10n),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onRetry,
                    style: TextButton.styleFrom(
                      foregroundColor: context.env.ink,
                      minimumSize: const Size(48, 38),
                    ),
                    child: Text(l10n.readerRetry),
                  ),
                ],
              )
            else
              for (final width in <double>[1.0, 0.82, 0.68])
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: MobileSkeletonBlock(height: 16, width: width * 320),
                ),
          ],
        ),
      );
    }

    final nowIndex = _nowIndex;
    final completed = widget.progress >= 0.995;
    final visibleCount =
        _showAll
            ? chapters.length
            : chapters.length.clamp(0, _collapsedRows).toInt();
    final rows = <Widget>[
      for (var index = 0; index < visibleCount; index++)
        _ChapterRow(
          chapter: chapters[index],
          index: index,
          now: index == nowIndex,
          read: completed || (nowIndex >= 0 && index < nowIndex),
          onOpen: () => widget.onOpenChapter(chapters[index].id),
        ),
    ];
    final body =
        _showAll && chapters.length > _collapsedRows
            ? SizedBox(
              height: _expandedMaxHeight,
              child: ListView.builder(
                controller: _listController,
                itemCount: rows.length,
                itemBuilder: (context, index) => rows[index],
              ),
            )
            : Column(children: rows);

    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: BookDetailFold(
        eyebrow: l10n.bookDetailContents,
        heading: l10n.bookDetailChapters,
        open: _open,
        onToggle: () => setState(() => _open = !_open),
        trailing: Text(
          l10n.bookDetailChapterCount(chapters.length),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: context.env.inkMuted,
            fontSize: AppTypography.labelSmall,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            body,
            if (chapters.length > _collapsedRows) ...[
              const SizedBox(height: 10),
              _ShowAllButton(
                expanded: _showAll,
                onTap: () {
                  setState(() => _showAll = !_showAll);
                  if (_showAll) {
                    _scheduleRevealNowRow();
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 目录区块的标题排（眉标 + 衬线标题）。清单未就绪时只给标题，不给计数。
class _ContentsHead extends StatelessWidget {
  const _ContentsHead({required this.eyebrow, required this.count});

  final String eyebrow;
  final int? count;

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
                eyebrow.toUpperCase(),
                style: TextStyle(
                  color: context.env.inkMuted,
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
                  fontFamily: AppTypography.serifFamily,
                  fontFamilyFallback: AppTypography.serifFamilyFallback,
                  fontSize: AppTypography.sectionHeadingLarge,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
        if (count != null)
          Text(
            l10n.bookDetailChapterCount(count!),
            style: TextStyle(
              color: context.env.inkMuted,
              fontSize: AppTypography.labelSmall,
            ),
          ),
      ],
    );
  }
}

class _ShowAllButton extends StatelessWidget {
  const _ShowAllButton({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label =
        expanded
            ? l10n.readerDetailShowFewerChapters
            : l10n.readerDetailShowAllChapters;
    return MobilePressable(
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.env.surfaceTint,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                color: context.env.ink,
                fontSize: AppTypography.bodySmall,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            AnimatedRotation(
              // 折叠态指向下（0.25 圈），展开态指向上（-0.25 圈），对齐原型折叠箭头。
              turns: expanded ? -0.25 : 0.25,
              duration: MotionToken.reduced(context, MotionToken.modePop),
              curve: MotionToken.curve,
              child: OmniIcon(
                icon: OmniIcons.chevron,
                size: 16,
                color: context.env.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 章节行（原型 `.rd-chrow`）：衬线序号 + 标题 + 当前章标记或已读对勾。
class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    required this.chapter,
    required this.index,
    required this.now,
    required this.read,
    required this.onOpen,
  });

  final ReaderChapter chapter;
  final int index;
  final bool now;
  final bool read;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final label = chapter.title.isNotEmpty ? chapter.title : '${index + 1}';
    // 已读行整行弱化，当前章不弱化：读者一眼能分出"读到哪"和"读过哪些"。
    final dimmed = read && !now;
    return MobilePressable(
      semanticLabel: label,
      onTap: onOpen,
      child: Opacity(
        opacity: dimmed ? 0.5 : 1,
        alwaysIncludeSemantics: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: _kRowHeight),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: env.line07),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  (index + 1).toString().padLeft(2, '0'),
                  style: TextStyle(
                    color: env.ink40,
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.titleMedium,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: now ? env.accentInk : env.ink,
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (now)
                Text(
                  AppLocalizations.of(context).readerDetailReadingChapter,
                  style: TextStyle(
                    color: env.accentInk,
                    fontSize: AppTypography.labelSmall,
                  ),
                )
              else if (read)
                OmniIcon(icon: OmniIcons.check, size: 16, color: env.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}
