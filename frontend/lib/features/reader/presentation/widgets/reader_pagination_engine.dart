import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/block_clipper.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_block_item.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_html_parser.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_inline_highlight_layer.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_pagination_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_content.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

export 'package:omninest/features/reader/presentation/widgets/reader_pagination_models.dart';

part 'reader_pagination_text_layout.dart';

/// 分页引擎：连续排版 + 按像素精确切割。
///
/// 将章节文本行拼成带样式的 TextSpan，用 TextPainter 统一排版，
/// 通过 getPositionForOffset 找到精确切割点。
class ReaderPaginationEngine {
  /// 图片固定槽位高度：渲染（ReaderContentImage）与测高共用。
  ///
  /// 槽位在图片解码前后保持不变，保证真实布局与累积测高零漂移。
  static double imageSlotHeight(double effectiveWidth) =>
      _ReaderPaginationMetrics.imageSlotHeight(effectiveWidth);

  /// 图片题注的行高倍率：渲染与测量共用一条口径。
  static const double imageCaptionLineHeight =
      _ReaderPaginationMetrics.captionLineHeight;

  /// 图片槽位收进可用高度的唯一一条规则：渲染（ReaderContentImage）与测量共用。
  static double clampImageSlot({
    required double slot,
    required double availableHeight,
    required bool hasCaption,
  }) => _ReaderPaginationMetrics.clampImageSlot(
    slot: slot,
    availableHeight: availableHeight,
    hasCaption: hasCaption,
  );

  /// 懒计算单页：从指定字符偏移开始，按像素累积填充一页。
  ///
  /// [startCharOffset] 是章节全文中的字符偏移，用于精确定位续接点。
  /// 内部自动将字符偏移转换为 block 索引和视觉行位置。
  /// [chainContinueBlock] 只在续接一条没画完的零宽块链时给出（见
  /// [PageSlice.chainContinueBlock]），按字符偏移随机访问时留负值。
  /// 返回 null 表示已到达内容末尾。
  static PageSlice? computePage(
    List<ContentBlock> blocks,
    double pageWidth,
    double pageHeight,
    ReaderViewSettings settings,
    int startCharOffset, {
    double textScale = 1.0,
    int chainContinueBlock = -1,
    List<ReaderAnnotation> annotations = const [],
    bool? useInterlinear,
  }) {
    return preparePageLayout(
      blocks,
      pageWidth,
      pageHeight,
      settings,
      textScale: textScale,
      annotations: annotations,
      useInterlinear: useInterlinear,
    ).computePage(startCharOffset, chainContinueBlock: chainContinueBlock);
  }

  /// 创建可复用的章节分页布局。
  ///
  /// 同一章节翻页时复用字符偏移、块高度与视觉行测量结果，避免在每次翻页时
  /// 重复测量整个长段落。
  static ReaderPageLayout preparePageLayout(
    List<ContentBlock> blocks,
    double pageWidth,
    double pageHeight,
    ReaderViewSettings settings, {
    double textScale = 1.0,
    List<ReaderAnnotation> annotations = const [],
    bool? useInterlinear,
  }) {
    return ReaderPageLayout._(
      blocks: blocks,
      pageWidth: pageWidth,
      pageHeight: usablePageHeight(pageHeight, settings, textScale),
      settings: settings,
      textScale: textScale,
      annotations: annotations,
      useInterlinear: useInterlinear ?? settings.isInterlinearAnnotationMode,
    );
  }

  /// 返回扣除底部微安全余量后的分页高度。
  ///
  /// 正文统一采用 `StrutStyle(forceStrutHeight: true)` 与 `lineHeightsFromTops` 精准测高，
  /// 仅需保留 6px 亚像素防裁切余量即可，不再扣除整整一行高（大字号下曾高达 64px），
  /// 避免每页白丢 1~2 行并把最后一行挤成几乎空白的尾页。
  static double usablePageHeight(
    double pageHeight,
    ReaderViewSettings settings,
    double textScale,
  ) {
    final safetyInset = math.min(6.0, math.max(0.0, pageHeight - 1.0));
    return math.max(1.0, pageHeight - safetyInset);
  }

  /// 测量文本块的视觉行，返回每行的字符范围和高度。
  ///
  /// 供 [ReaderContentLoader.scrollOffsetToCharOffset] 使用，
  /// 实现与 [charOffsetToPixelOffset] 互为逆运算的精确测量。
  static List<VisualLineInfo> measureVisualLines(
    ContentBlock block,
    double pageWidth,
    ReaderViewSettings settings,
    double textScale, {
    required int blockGlobalOffset,
    bool isContinuation = false,
  }) {
    return _ReaderPaginationTextLayout.measureVisualLines(
      block,
      pageWidth,
      settings,
      textScale,
      blockGlobalOffset: blockGlobalOffset,
      isContinuation: isContinuation,
    );
  }

  /// 分割线块的块高，与渲染共用同一组常量（供对照测试引用）。
  static const double dividerHeight = _ReaderPaginationMetrics.dividerHeight;

  /// 表格逐行高度：装页、滚动高度表与渲染分块预留共用这一份。
  ///
  /// 渲染侧首帧只构建一批行，未构建的行按这里的行高预留空位，整表占据的高度才
  /// 与 `measureBlockHeight(TableBlock)` 恒等；两处各写一份就会在补行的那一帧跳动。
  static List<double> tableRowHeights(
    List<TableRowData> rows,
    ReaderViewSettings settings,
    double textScale,
  ) => _ReaderPaginationMetrics.tableRowHeights(rows, settings, textScale);

  /// 计算单个 block 实际占据的高度（像素）：文字行 + 块自身的 padding/段间距。
  ///
  /// 这是块高的唯一来源，滚动高度表、翻页装页与渲染条目三处都必须取这一份；
  /// 渲染条目不再在块外另加间距（标题的 24px 已进块内下内边距），任何"包装层
  /// 再加一点"的写法都会让测量按短了的口径塞页，页底报 RenderFlex 溢出。
  ///
  /// [availableHeight] 是这一页能留给该块的总高度：翻页装页必须传，图片槽位才会
  /// 像渲染那样收缩；滚动高度表留 0（那里的渲染同样拿到无界约束）。
  static double measureBlockHeight(
    ContentBlock block,
    double effectiveWidth,
    ReaderViewSettings settings, {
    double textScale = 1.0,
    double availableHeight = 0.0,
    bool isContinuation = false,
  }) {
    return switch (block) {
      HeadingBlock(:final text, :final level) =>
        _ReaderPaginationMetrics.headingHeight(
          text,
          level,
          effectiveWidth,
          settings,
          textScale,
        ),
      ParagraphBlock() || BlockquoteBlock() || ListBlock() =>
        _flowBlockHeight(
              block,
              effectiveWidth,
              settings,
              textScale,
              isContinuation: isContinuation,
            ) +
            ReaderContentBlockItem.blockChromeHeight(block, settings),
      ImageBlock(:final caption) => _ReaderPaginationMetrics.imageHeight(
        effectiveWidth,
        caption,
        textScale: textScale,
        availableHeight: availableHeight,
      ),
      DividerBlock() => _ReaderPaginationMetrics.dividerHeight,
      TableBlock(:final rows) => _ReaderPaginationMetrics.tableHeight(
        rows,
        settings,
        textScale,
      ),
    };
  }

  /// 段落、引用块与列表的文字行高度：直接累加共享视觉行结果。
  ///
  /// 逐逻辑行测量会把源文本里的硬换行当成排版换行，与合并渲染的行盒不符：
  /// 同一块在高度表里和块内 charOffset 插值里得到两个高度，差值随硬换行数
  /// 累积（4 行硬换行样例实测 232 对 174 像素）。滚动与翻页共用这一份行盒，
  /// 块自身的 padding/段间距一律由 `blockChromeHeight` 另加，不掺进行高。
  static double _flowBlockHeight(
    ContentBlock block,
    double effectiveWidth,
    ReaderViewSettings settings,
    double textScale, {
    bool isContinuation = false,
  }) {
    final visualLines = _ReaderPaginationTextLayout.measureVisualLinesInternal(
      block,
      effectiveWidth,
      settings,
      textScale,
      blockGlobalOffset: 0,
      isContinuation: isContinuation,
    );
    return visualLines.fold<double>(0.0, (sum, line) => sum + line.height);
  }

  /// 计算从块起始到 [charOffset] 的渲染高度（像素）。
  ///
  /// 文本块使用 TextPainter 精确测量（与分页引擎同一套逻辑），
  /// 非文本块使用线性插值。
  static double measureHeightToCharOffset(
    ContentBlock block,
    double effectiveWidth,
    ReaderViewSettings settings,
    int charOffsetInBlock, {
    double textScale = 1.0,
    int blockGlobalOffset = 0,
    bool isContinuation = false,
  }) {
    // 非文本块：不可分割，返回整块高度或 0
    if (block is HeadingBlock ||
        block is ImageBlock ||
        block is DividerBlock ||
        block is TableBlock ||
        block is ListBlock) {
      // 列表按项渲染（Column + 每项 4px 间隙），视觉行模型把项当作连排文本，
      // 两者不可混用：块高与块内定位统一走整块口径，项内偏移按线性处理。
      return charOffsetInBlock > 0
          ? measureBlockHeight(
            block,
            effectiveWidth,
            settings,
            textScale: textScale,
          )
          : 0;
    }

    // 文本块：使用统一视觉行测量结果计算精确高度
    final visualLines = _ReaderPaginationTextLayout.measureVisualLinesInternal(
      block,
      effectiveWidth,
      settings,
      textScale,
      blockGlobalOffset: blockGlobalOffset,
      isContinuation: isContinuation,
    );

    if (visualLines.isEmpty) return 0;

    var accumulated = 0.0;
    for (final vl in visualLines) {
      // vl.globalEnd 是该视觉行结束字符的全局偏移（不含）
      // 如果 charOffsetInBlock 在该行范围内，说明目标位置在该行内
      final vlLocalEnd = vl.globalEnd - blockGlobalOffset;
      if (charOffsetInBlock <= vlLocalEnd) {
        // 目标在当前视觉行内，按行内比例插值
        final vlLocalStart = vl.globalStart - blockGlobalOffset;
        final lineChars = vlLocalEnd - vlLocalStart;
        if (lineChars > 0) {
          final ratio = ((charOffsetInBlock - vlLocalStart) / lineChars).clamp(
            0.0,
            1.0,
          );
          return accumulated + ratio * vl.height;
        }
        return accumulated;
      }
      accumulated += vl.height;
    }
    return accumulated;
  }

  // ── Step 1：展开 ContentBlock 为 PaginationLineRef 列表 ──

  // ── Step 2：构建带样式的 TextSpan ──

  // ── Step 4：按像素切割 ──
}

/// 单章可复用分页布局。
///
/// 该对象只在视口尺寸或排版设置变化时重建。分页导航过程中会缓存每个文本块
/// 的视觉行和固定块高度，使下一页计算只执行偏移定位与高度累加。
class ReaderPageLayout {
  factory ReaderPageLayout._({
    required List<ContentBlock> blocks,
    required double pageWidth,
    required double pageHeight,
    required ReaderViewSettings settings,
    required double textScale,
    List<ReaderAnnotation> annotations = const [],
    bool useInterlinear = false,
  }) {
    final charOffsets =
        _ReaderPaginationTextLayout.computeCumulativeCharOffsets(blocks);
    final interlinearByBlock =
        useInterlinear && annotations.any((a) => a.hasNote)
            ? _buildInterlinearIndex(
              blocks: blocks,
              charOffsets: charOffsets,
              annotations: annotations,
              settings: settings,
              pageWidth: pageWidth,
            )
            : const <int, _InterlinearBlockLayout>{};
    return ReaderPageLayout._withOffsets(
      blocks: blocks,
      pageWidth: pageWidth,
      pageHeight: pageHeight,
      settings: settings,
      textScale: textScale,
      charOffsets: charOffsets,
      interlinearByBlock: interlinearByBlock,
    );
  }

  ReaderPageLayout._withOffsets({
    required this.blocks,
    required this.pageWidth,
    required this.pageHeight,
    required this.settings,
    required this.textScale,
    required List<int> charOffsets,
    required Map<int, _InterlinearBlockLayout> interlinearByBlock,
  }) : _charOffsets = charOffsets,
       _interlinearByBlock = interlinearByBlock,
       _totalChars =
           blocks.isEmpty
               ? 0
               : charOffsets.last +
                   _ReaderPaginationTextLayout.blockCharCount(blocks.last);

  final List<ContentBlock> blocks;
  final double pageWidth;
  final double pageHeight;
  final ReaderViewSettings settings;
  final double textScale;
  final List<int> _charOffsets;
  final Map<int, _InterlinearBlockLayout> _interlinearByBlock;
  final int _totalChars;
  final Map<int, List<PaginationVisualLine>> _regularVisualLines = {};
  final Map<int, List<PaginationVisualLine>> _continuationVisualLines = {};
  final Map<int, double> _fixedBlockHeights = {};

  /// 每块的字符数：`_charOffsets` 的相邻差。
  ///
  /// 二分定位、零字符组判定与图片组回退每页都要问几十次，每次重算一遍块的折行
  /// 记账（逐行 fold 字符数）是白花的；差表一次算好，同域性由前缀表本身保证。
  late final List<int> _blockCharCounts = List<int>.generate(
    blocks.length,
    (index) =>
        index + 1 < blocks.length
            ? _charOffsets[index + 1] - _charOffsets[index]
            : _totalChars - _charOffsets[index],
  );

  int _blockChars(int index) => _blockCharCounts[index];

  /// 已执行的文本布局测量次数，用于性能回归测试。
  int get visualLineMeasurementCount =>
      _regularVisualLines.length + _continuationVisualLines.length;

  /// 上一页之后的一页；[previous] 为空即取本章第一页。
  ///
  /// "页链还能不能继续"只在这里表达一次：游标不前进就算到底，**唯一的例外**是上一页
  /// 把一条零宽块链切到了下一页（那种页靠 [PageSlice.chainContinueBlock] 接着画）。
  /// 翻页导航器与回归语料都必须走这里，两侧各写一份就会一个判成结束、另一个死循环。
  PageSlice? computeNextPage(PageSlice? previous) {
    if (previous == null) return computePage(0);
    if (previous.nextCursor <= previous.startCharOffset &&
        previous.chainContinueBlock < 0) {
      return null;
    }
    return computePage(
      previous.nextCursor,
      chainContinueBlock: previous.chainContinueBlock,
    );
  }

  /// 从章节字符偏移计算一页内容。
  PageSlice? computePage(int startCharOffset, {int chainContinueBlock = -1}) {
    if (blocks.isEmpty) return null;

    if (_totalChars == 0) {
      // 整章都是零字符块（图片、分隔线）：字符轴推不动游标，改按"已画到第几个块"
      // 寻址。旧写法把整章压成一页并按索引裁到末尾，第二页永远不会出现，
      // 读者只看到第一张图，其余的既不出页也不报错。
      if (startCharOffset >= blocks.length) return null;
      final zeroBudget = pageHeight - 1;
      var usedZeroHeight = 0.0;
      var zeroEnd = startCharOffset;
      while (zeroEnd < blocks.length) {
        final height = _fixedBlockHeights.putIfAbsent(
          zeroEnd,
          () => ReaderPaginationEngine.measureBlockHeight(
            blocks[zeroEnd],
            pageWidth,
            settings,
            textScale: textScale,
            availableHeight: pageHeight,
          ),
        );
        if (zeroEnd > startCharOffset && usedZeroHeight + height > zeroBudget) {
          break;
        }
        usedZeroHeight += height;
        zeroEnd++;
      }
      return PageSlice(
        startIndex: startCharOffset,
        endIndex: zeroEnd,
        startCharOffset: 0,
        endCharOffset: 0,
        cursorEnd: zeroEnd,
        accountedHeight: usedZeroHeight,
      );
    }

    // 图片页寻址：零字符图片块在字符轴上宽度为 0，普通二分定位会跳过它，
    // 导致放不下整页的图片被静默丢弃。游标落在图片块起点时单独产出一页。
    final imagePage = _imagePageAt(startCharOffset, chainContinueBlock);
    if (imagePage != null) {
      return imagePage;
    }

    // 游标紧跟在图片页之后时，真实起点需回退到图片后一段正文的块首，
    // 否则该页会裁掉正文的第一个字符（图片页游标 +1 与首字符偏移重合）。
    final effectiveStart = _snapAfterZeroWidthRun(startCharOffset);

    if (effectiveStart >= _totalChars) return null;

    final budget = pageHeight - 1;
    var usedHeight = 0.0;
    var blockIndex = _findStartBlockIndex(effectiveStart);
    blockIndex = _pageHeadBlockIndex(
      blockIndex,
      effectiveStart,
      snappedBack: effectiveStart != startCharOffset,
    );
    if (blockIndex >= blocks.length) return null;
    final startBlockIndex = blockIndex;

    while (blockIndex < blocks.length) {
      final block = blocks[blockIndex];
      if (block is ListBlock && block.items.isNotEmpty) {
        final listStart = _charOffsets[blockIndex];
        final itemPrefix = _listItemPrefix(block);
        final itemHeights = _listItemHeights(
          block,
          listStart,
          blockIndex: blockIndex,
        );
        final localStart = math.min(
          math.max(effectiveStart - listStart, 0),
          itemPrefix.last,
        );
        var itemIndex = _rowIndexAtRowStart(itemPrefix, localStart);
        // 仅当起止都在列表项边界且首项本身不超整页时按项切页，彻底杜绝列表项被腰斩
        // 或项内前导空白造成跨页多出幽灵行；单条超页长项仍回落下方视觉行切分。
        final alignedAtItemStart =
            itemIndex < block.items.length &&
            itemPrefix[itemIndex] == localStart;
        final listChrome = ReaderContentBlockItem.listVerticalPadding * 2;
        if (alignedAtItemStart &&
            itemHeights[itemIndex] + listChrome <= budget) {
          if (blockIndex > startBlockIndex &&
              usedHeight + listChrome + itemHeights[itemIndex] > budget) {
            return PageSlice(
              startIndex: startBlockIndex,
              endIndex: blockIndex,
              startCharOffset: effectiveStart,
              endCharOffset: listStart,
              accountedHeight: usedHeight,
            );
          }
          var isFirstItemOfPage = usedHeight <= 0;
          usedHeight += listChrome;
          while (itemIndex < block.items.length) {
            final itemHeight = itemHeights[itemIndex];
            if (usedHeight + itemHeight > budget &&
                (blockIndex > startBlockIndex || !isFirstItemOfPage)) {
              return PageSlice(
                startIndex: startBlockIndex,
                endIndex: blockIndex + 1,
                startCharOffset: effectiveStart,
                endCharOffset: _safeEndOffset(
                  listStart + itemPrefix[itemIndex],
                  effectiveStart,
                ),
                accountedHeight: usedHeight,
              );
            }
            if (isFirstItemOfPage && itemHeight > budget) {
              // 遇到超长单条列表项：退出项级循环，交给下方视觉行引擎精细切分。
              usedHeight = 0.0;
              break;
            }
            usedHeight += itemHeight;
            isFirstItemOfPage = false;
            itemIndex++;
          }
          if (itemIndex >= block.items.length) {
            blockIndex++;
            continue;
          }
        }
      }
      if (block is TableBlock) {
        final tableStart = _charOffsets[blockIndex];
        final rowPrefix = _tableRowPrefix(block);
        final rowHeights = _ReaderPaginationMetrics.tableRowHeights(
          block.rows,
          settings,
          textScale,
        );
        final localStart = math.min(
          math.max(effectiveStart - tableStart, 0),
          rowPrefix.last,
        );
        var rowIndex = _rowIndexAtRowStart(rowPrefix, localStart);
        if (rowIndex >= block.rows.length) {
          blockIndex++;
          continue;
        }
        // 片段的外边距同样先确认这一行能在本页起头才扣，口径同正文块。
        final tableChrome = ReaderContentBlockItem.tableVerticalPadding * 2;
        if (blockIndex > startBlockIndex &&
            usedHeight + tableChrome + rowHeights[rowIndex] > budget) {
          return PageSlice(
            startIndex: startBlockIndex,
            endIndex: blockIndex,
            startCharOffset: effectiveStart,
            endCharOffset: tableStart,
            accountedHeight: usedHeight,
          );
        }
        var isFirstRowOfPage = usedHeight <= 0;
        usedHeight += tableChrome;
        while (rowIndex < block.rows.length) {
          final rowHeight = rowHeights[rowIndex];
          if (usedHeight + rowHeight > budget &&
              (blockIndex > startBlockIndex || !isFirstRowOfPage)) {
            return PageSlice(
              startIndex: startBlockIndex,
              endIndex: blockIndex + 1,
              startCharOffset: effectiveStart,
              endCharOffset: tableStart + rowPrefix[rowIndex],
              accountedHeight: usedHeight,
            );
          }
          if (isFirstRowOfPage && rowHeight > budget) {
            // 单行比一整页还高：行是不可分的最小单位，只能让它独占一页。
            return PageSlice(
              startIndex: startBlockIndex,
              endIndex: blockIndex + 1,
              startCharOffset: effectiveStart,
              endCharOffset: tableStart + rowPrefix[rowIndex + 1],
              accountedHeight: usedHeight + rowHeight,
            );
          }
          usedHeight += rowHeight;
          isFirstRowOfPage = false;
          rowIndex++;
        }
        blockIndex++;
        continue;
      }
      if (_isAtomicBlock(block)) {
        if (_blockChars(blockIndex) > 0 &&
            _charOffsets[blockIndex] < effectiveStart) {
          blockIndex++;
          continue;
        }

        final height = _fixedBlockHeights.putIfAbsent(
          blockIndex,
          () => ReaderPaginationEngine.measureBlockHeight(
            block,
            pageWidth,
            settings,
            textScale: textScale,
            availableHeight: pageHeight,
          ),
        );
        // 图片组布局：若当前页剩余高度足以容纳整组图片及后续至少 1 行正文，
        // 则直接同页图文混排，避免大屏/图文短章在图前留下只有 1~2 行字的稀疏页；
        // 放不下时再由下一页独立承载图片。
        final imageGroupStart = _imageGroupStart(blockIndex);
        if (imageGroupStart != null) {
          final groupEnd = _imageGroupEnd(blockIndex);
          if (imageGroupStart > startBlockIndex) {
            final groupHeight = _measureBlockRangeHeight(
              imageGroupStart,
              groupEnd,
            );
            final minFollowHeight =
                groupEnd < blocks.length
                    ? _minLeadingHeightOfBlock(groupEnd)
                    : 0.0;
            final canInlineWithFollowing =
                groupEnd < blocks.length &&
                _blockChars(groupEnd) > 0 &&
                usedHeight + groupHeight + minFollowHeight <= budget;
            if (canInlineWithFollowing) {
              usedHeight += groupHeight;
              blockIndex = groupEnd;
              continue;
            }
            return PageSlice(
              startIndex: startBlockIndex,
              endIndex: imageGroupStart,
              startCharOffset: effectiveStart,
              endCharOffset: _charOffsets[imageGroupStart],
              accountedHeight: usedHeight,
            );
          }
          // 当前页的页头就是这条链（正常情况下由 _imagePageAt 处理）：
          // 按页高装一页，靠块区间渲染，装不下的接着下一页画。
          return _chainPage(
            _charOffsets[imageGroupStart],
            imageGroupStart,
            groupEnd,
          );
        }
        // 标题防页底孤行（break-after: avoid）：非页首标题若放不下自身与后续至少 1 行正文，
        // 整体顺延至下一页顶部，避免标题孤零零挂在页底。
        if (block is HeadingBlock &&
            blockIndex > startBlockIndex &&
            blockIndex + 1 < blocks.length) {
          final nextMinHeight = _minLeadingHeightOfBlock(blockIndex + 1);
          if (usedHeight + height + nextMinHeight > budget) {
            return PageSlice(
              startIndex: startBlockIndex,
              endIndex: blockIndex,
              startCharOffset: effectiveStart,
              endCharOffset: _charOffsets[blockIndex],
              accountedHeight: usedHeight,
            );
          }
        }
        if (usedHeight + height > budget && blockIndex > startBlockIndex) {
          return PageSlice(
            startIndex: startBlockIndex,
            endIndex: blockIndex,
            startCharOffset: effectiveStart,
            endCharOffset: _charOffsets[blockIndex],
            accountedHeight: usedHeight,
          );
        }
        if (usedHeight + height > budget && blockIndex == startBlockIndex) {
          final endOffset =
              blockIndex + 1 < blocks.length
                  ? _charOffsets[blockIndex + 1]
                  : _charOffsets[blockIndex] + _blockChars(blockIndex);
          // 零字符块（分隔线）比整页还高时，字符窗口是零宽的：不额外推进游标就会
          // 原地产出一页空窗口，本章剩下的内容再也够不到。按图片组同一约定多走一格，
          // 下一页因此不再回退纳这一块（回退只服务"上一页没画过它"的情形）。
          final zeroWidthRun = _blockChars(blockIndex) == 0;
          return PageSlice(
            startIndex: startBlockIndex,
            endIndex: blockIndex + 1,
            startCharOffset: effectiveStart,
            endCharOffset: endOffset,
            cursorEnd: zeroWidthRun ? endOffset + 1 : -1,
            accountedHeight: usedHeight + height,
          );
        }
        usedHeight += height;
        blockIndex++;
        continue;
      }

      final isContinuation = _charOffsets[blockIndex] < effectiveStart;
      // 跟随原书排版时尊重 `page-break-before: always` / `break-before: page`：
      // 仅在当前页已有内容（usedHeight > 0）时换页，绝不产出空白页。
      if (settings.followBookTypesetting &&
          !isContinuation &&
          usedHeight > 0 &&
          blockIndex > startBlockIndex &&
          block is ParagraphBlock &&
          (block.style?.pageBreakBefore ?? false)) {
        return PageSlice(
          startIndex: startBlockIndex,
          endIndex: blockIndex,
          startCharOffset: effectiveStart,
          endCharOffset: _charOffsets[blockIndex],
          accountedHeight: usedHeight,
        );
      }
      final visualLines = _visualLinesFor(
        blockIndex,
        isContinuation: isContinuation,
      );
      if (visualLines.isEmpty) {
        blockIndex++;
        continue;
      }

      var visualLineIndex = _findVisualLineIndex(visualLines, effectiveStart);
      // 块自身的 padding/段间距先占额度，再逐行判预算：渲染条目每页都把这一份画在块首，
      // 而逐行塞满之后才补加会让整页超出预算正好一个间距（引用块 48、段距 1.35em）。
      // 翻页内容层不可滚，超出的部分不是报错而是被静默裁掉，真书语料里每章都会碰上几页。
      //
      // 预扣之前先确认这一块能在本页起头：连间距带首行都塞不下时整块该推到下一页，
      // 否则这份间距留在本页额度里，而本页并没有画它——引擎自算超页正好一个间距
      // （真书语料里 walden 的 48.15）就是这么来的。
      final blockChrome = ReaderContentBlockItem.blockLeadingChrome(
        block,
        settings,
      );
      // 引用盒的下留白与段距画在块的最后一行之后：只有把这一行放进来那一页才扣，
      // 续页不再画它，收整份就是白丢一截预算（跨页引用每次多出 24 + 段距）。
      final blockTrailingChrome = ReaderContentBlockItem.blockTrailingChrome(
        block,
        settings,
      );
      final interlinearLayout = _interlinearByBlock[blockIndex];
      final firstLineTrailing =
          visualLineIndex == visualLines.length - 1 ? blockTrailingChrome : 0.0;
      final firstLineNoteHeight =
          (interlinearLayout != null && visualLineIndex < visualLines.length)
              ? _measureFirstLineInterlinearReserve(
                layout: interlinearLayout,
                visualLines: visualLines,
                visualLineIndex: visualLineIndex,
                effectiveStart: effectiveStart,
              )
              : 0.0;
      if (visualLineIndex < visualLines.length &&
          blockIndex > startBlockIndex &&
          usedHeight +
                  blockChrome +
                  visualLines[visualLineIndex].height +
                  firstLineTrailing +
                  firstLineNoteHeight >
              budget) {
        // 页首回退纳进来的零字符块已经花掉本页额度，而这一块一行都放不下：
        // 此时窗口会退回 effectiveStart（零宽）。必须按图片组同一约定多走一格，
        // 否则这一页什么都不写、游标也不动，本章剩余内容永远翻不到。
        final stalledAtZeroWidth =
            _charOffsets[blockIndex] <= effectiveStart && usedHeight > 0;
        return PageSlice(
          startIndex: startBlockIndex,
          endIndex: blockIndex,
          startCharOffset: effectiveStart,
          endCharOffset: _charOffsets[blockIndex],
          cursorEnd: stalledAtZeroWidth ? effectiveStart + 1 : -1,
          accountedHeight: usedHeight,
        );
      }
      var isFirstLineOfPage = usedHeight <= 0;
      usedHeight += blockChrome;
      var currentGroupIdx = 0;
      final activeGroupNotes = <ReaderAnnotation>[];
      final activeGroupNoteIds = <String>{};
      var activeGroupNoteHeight = 0.0;
      while (visualLineIndex < visualLines.length) {
        final visualLine = visualLines[visualLineIndex];
        final isLastLineOfBlock = visualLineIndex == visualLines.length - 1;
        final trailing = isLastLineOfBlock ? blockTrailingChrome : 0.0;
        final height = visualLine.height;

        // 段间夹批高度预算：在标注终结所在视觉行即锁定该自然段下方夹批所需的垂直空间，
        // 避免整段填满页底后夹批被挤出视口，或被迫遗落到下一页导致与高亮脱离。
        var isLastLineOfGroup = isLastLineOfBlock;
        var candidateNoteHeight = activeGroupNoteHeight;
        List<ReaderAnnotation>? newlyActivated;
        if (interlinearLayout != null) {
          final groupEnds = interlinearLayout.groupEndOffsets;
          while (currentGroupIdx + 1 < groupEnds.length &&
              visualLine.globalStart >= groupEnds[currentGroupIdx]) {
            currentGroupIdx++;
          }
          isLastLineOfGroup =
              isLastLineOfBlock ||
              (visualLineIndex + 1 < visualLines.length &&
                  visualLines[visualLineIndex + 1].globalStart >=
                      groupEnds[currentGroupIdx]);
          final lineUpperBound =
              isLastLineOfGroup
                  ? groupEnds[currentGroupIdx]
                  : visualLines[visualLineIndex + 1].globalStart;
          for (final anchor in interlinearLayout.anchors) {
            if (anchor.groupIndex != currentGroupIdx) continue;
            if (anchor.paginationEndOffset <= effectiveStart) continue;
            if (anchor.paginationEndOffset > lineUpperBound) continue;
            if (activeGroupNoteIds.contains(anchor.annotation.id)) continue;
            (newlyActivated ??= <ReaderAnnotation>[]).add(anchor.annotation);
          }
          if (newlyActivated != null && newlyActivated.isNotEmpty) {
            final candidateNotes = <ReaderAnnotation>[
              ...activeGroupNotes,
              ...newlyActivated,
            ];
            candidateNoteHeight = ReaderInterlinearNoteBlock.measureHeight(
              candidateNotes,
              availableWidth: interlinearLayout.innerWidth,
              textScale: textScale,
              topSpacing: interlinearLayout.topSpacing,
            );
          }
        }

        // 列表项内若含源码硬换行 `\n`，切页落在 `\n` 之后会把 `\n` 挂在当前页尾，
        // TextPainter/Text.rich 会为尾随 `\n` 额外画出一整行空行；若下一视觉行放不下，
        // 则为该尾随空行预留一份行高+项底距，避免页底被裁切。
        var danglingListNewlineReserve = 0.0;
        if (block is ListBlock && !isLastLineOfBlock) {
          final nextLine = visualLines[visualLineIndex + 1];
          if (visualLine.globalEnd < nextLine.globalStart &&
              usedHeight + height + nextLine.height > budget) {
            danglingListNewlineReserve =
                height + ReaderContentBlockItem.listItemBottomSpacing;
          }
        }
        if (usedHeight +
                    height +
                    trailing +
                    candidateNoteHeight +
                    danglingListNewlineReserve >
                budget &&
            (blockIndex > startBlockIndex || !isFirstLineOfPage)) {
          return PageSlice(
            startIndex: startBlockIndex,
            endIndex: blockIndex + 1,
            startCharOffset: effectiveStart,
            endCharOffset: _safeEndOffset(
              visualLine.globalStart,
              effectiveStart,
            ),
            accountedHeight: usedHeight + activeGroupNoteHeight,
          );
        }
        if (isFirstLineOfPage && height + candidateNoteHeight > budget) {
          visualLineIndex++;
          if (visualLineIndex >= visualLines.length) {
            // 这一行（含夹批）比整页还高：强制收下并结束本块。外层循环随后推进块指针，
            // 这里不能再自增一次，否则紧跟在后面的那一块被整页跳过。
            usedHeight += height + trailing + candidateNoteHeight;
            break;
          }
          return PageSlice(
            startIndex: startBlockIndex,
            endIndex: blockIndex + 1,
            startCharOffset: effectiveStart,
            endCharOffset: _safeEndOffset(
              visualLines[visualLineIndex].globalStart,
              effectiveStart,
            ),
            accountedHeight: usedHeight + height + candidateNoteHeight,
          );
        }
        if (newlyActivated != null && newlyActivated.isNotEmpty) {
          activeGroupNotes.addAll(newlyActivated);
          for (final a in newlyActivated) {
            activeGroupNoteIds.add(a.id);
          }
          activeGroupNoteHeight = candidateNoteHeight;
        }
        usedHeight += height + trailing;
        if (isLastLineOfGroup && activeGroupNoteHeight > 0) {
          usedHeight += activeGroupNoteHeight;
          activeGroupNotes.clear();
          activeGroupNoteIds.clear();
          activeGroupNoteHeight = 0.0;
        }
        isFirstLineOfPage = false;
        visualLineIndex++;
      }

      // 块间距已在进入本块时按渲染顺序预扣，这里不再补加。
      blockIndex++;
    }

    return PageSlice(
      startIndex: startBlockIndex,
      endIndex: blocks.length,
      startCharOffset: effectiveStart,
      endCharOffset: _totalChars,
      accountedHeight: usedHeight,
    );
  }

  /// 游标落在零字符块（图片/分隔线）起点时产出的独占页。
  ///
  /// 图片页的真实字符区间为零宽（[startCharOffset] == [endCharOffset]），
  /// 通过 [PageSlice.cursorEnd] 指向图片之后，保证页链继续推进。
  /// 链比一页高时按页预算切成多页，续页位置走 [PageSlice.chainContinueBlock]。
  PageSlice? _imagePageAt(int cursor, int chainContinueBlock) {
    final runs = _imageRuns ??= _buildImageRuns();
    final run = runs[cursor];
    if (run == null) {
      return null;
    }
    var start = run.$1;
    if (chainContinueBlock >= start && chainContinueBlock < run.$2) {
      start = chainContinueBlock;
    }
    return _chainPage(cursor, start, run.$2);
  }

  /// 把零宽块链 [start, end) 按页高预算装成一页。
  ///
  /// 链里的块在字符轴上全是零宽，装页时谁也不给谁让位：过去整条链压成一页、又不出
  /// 预算，两张高图就在一页里叠起来，翻页内容层不可滚，被挤下去的那张静默看不见。
  /// 现在装到装不下为止，剩下的用块索引接到下一页；链首那块无条件进页——比整页还高的
  /// 单张图只能独占一页，切成零块的页会推不动游标。
  PageSlice _chainPage(int cursor, int start, int end) {
    final budget = pageHeight - 1;
    var used = 0.0;
    var last = start;
    for (var index = start; index < end; index++) {
      final height = _fixedBlockHeights.putIfAbsent(
        index,
        () => ReaderPaginationEngine.measureBlockHeight(
          blocks[index],
          pageWidth,
          settings,
          textScale: textScale,
          availableHeight: pageHeight,
        ),
      );
      if (index > start && used + height > budget) break;
      used += height;
      last = index + 1;
    }
    final exhausted = last >= end;
    return PageSlice(
      startIndex: start,
      endIndex: last,
      startCharOffset: cursor,
      endCharOffset: cursor,
      cursorEnd: exhausted ? cursor + 1 : cursor,
      chainContinueBlock: exhausted ? -1 : last,
      accountedHeight: used,
    );
  }

  Map<int, (int, int)>? _imageRuns;
  Map<int, int>? _imageGroupStartByIndex;
  Map<int, int>? _imageGroupEndByIndex;

  /// 包含图片的零字符块组的起始块索引；非图片组返回 null。
  int? _imageGroupStart(int blockIndex) {
    _imageRuns ??= _buildImageRuns();
    return _imageGroupStartByIndex?[blockIndex];
  }

  /// 包含图片的零字符块组的结束块索引（不含）。
  int _imageGroupEnd(int blockIndex) {
    _imageRuns ??= _buildImageRuns();
    return _imageGroupEndByIndex?[blockIndex] ?? blockIndex + 1;
  }

  /// 图片独占页索引：键为零字符块组的字符起点偏移，值为 [起始块索引, 结束块索引)。
  ///
  /// 连续零字符块（图片、分隔线）宽度都是 0，必须划入同一页，避免出现无法
  /// 推进的零宽页面；组内不含图片时按普通原子块处理，不在此登记。
  Map<int, (int, int)> _buildImageRuns() {
    final runs = <int, (int, int)>{};
    final startByIndex = <int, int>{};
    final endByIndex = <int, int>{};
    var i = 0;
    while (i < blocks.length) {
      if (_blockChars(i) != 0) {
        i++;
        continue;
      }
      var end = i;
      var hasImage = false;
      while (end < blocks.length && _blockChars(end) == 0) {
        if (blocks[end] is ImageBlock) {
          hasImage = true;
        }
        end++;
      }
      if (hasImage) {
        final start = _charOffsets[i];
        runs[start] = (i, end);
        for (var index = i; index < end; index++) {
          startByIndex[index] = i;
          endByIndex[index] = end;
        }
      }
      i = end;
    }
    _imageGroupStartByIndex = startByIndex;
    _imageGroupEndByIndex = endByIndex;
    return runs;
  }

  /// 游标紧跟零字符块之后时，回退到后一段正文的真实块首。
  ///
  /// 仅当游标恰为该块首 +1 且紧邻零字符块时生效，不会影响段落内的正常分页。
  int _snapAfterZeroWidthRun(int cursor) {
    if (cursor <= 0) {
      return cursor;
    }
    final index = _findStartBlockIndex(cursor);
    if (index >= blocks.length) {
      return cursor;
    }
    if (_charOffsets[index] != cursor - 1) {
      return cursor;
    }
    final previous = index - 1;
    if (previous < 0 || _blockChars(previous) != 0) {
      return cursor;
    }
    return _charOffsets[index];
  }

  bool _isAtomicBlock(ContentBlock block) =>
      block is HeadingBlock || block is ImageBlock || block is DividerBlock;

  /// 计算 [start, end) 块区间的总固定高度（用于图文同页混排判定）。
  double _measureBlockRangeHeight(int start, int end) {
    var total = 0.0;
    for (var i = start; i < end; i++) {
      total += _fixedBlockHeights.putIfAbsent(
        i,
        () => ReaderPaginationEngine.measureBlockHeight(
          blocks[i],
          pageWidth,
          settings,
          textScale: textScale,
          availableHeight: pageHeight,
        ),
      );
    }
    return total;
  }

  /// 估算紧随其后的块至少需要的首行高度（标题防孤行与图文同页判定共用）。
  double _minLeadingHeightOfBlock(int index) {
    if (index < 0 || index >= blocks.length) return 0.0;
    final next = blocks[index];
    if (next is ParagraphBlock || next is BlockquoteBlock) {
      final lines = _visualLinesFor(index, isContinuation: false);
      final leading = ReaderContentBlockItem.blockLeadingChrome(next, settings);
      if (lines.isNotEmpty) {
        return leading + lines.first.height;
      }
      return leading + settings.fontSize * settings.lineHeight * textScale;
    }
    return settings.fontSize * settings.lineHeight * textScale;
  }

  /// 列表各项在块内的字符前缀：`prefix[i]` = 前 i 项的字符数，长度 = 项数 + 1。
  static List<int> _listItemPrefix(ListBlock block) {
    final prefix = <int>[0];
    var total = 0;
    for (final item in block.items) {
      total += item.spans.fold<int>(0, (sum, span) => sum + span.text.length);
      prefix.add(total);
    }
    return prefix;
  }

  /// 逐项测量列表项高度（视觉行总高 + 项底距 + 对应项的段间夹批高度）。
  List<double> _listItemHeights(
    ListBlock block,
    int blockGlobalOffset, {
    int? blockIndex,
  }) {
    final interlinear =
        blockIndex != null ? _interlinearByBlock[blockIndex] : null;
    final heights = <double>[];
    var itemOffset = blockGlobalOffset;
    for (var i = 0; i < block.items.length; i++) {
      final item = block.items[i];
      final itemVisual = _ReaderPaginationTextLayout._measureGroupVisualLines(
        block: block,
        lines: <ListItemData>[item],
        pageWidth: pageWidth,
        settings: settings,
        textScale: textScale,
        groupGlobalOffset: itemOffset,
        isContinuation: false,
      );
      var noteHeight = 0.0;
      if (interlinear != null) {
        final itemNotes = <ReaderAnnotation>[
          for (final anchor in interlinear.anchors)
            if (anchor.groupIndex == i) anchor.annotation,
        ];
        if (itemNotes.isNotEmpty) {
          noteHeight = ReaderInterlinearNoteBlock.measureHeight(
            itemNotes,
            availableWidth: interlinear.innerWidth,
            textScale: textScale,
          );
        }
      }
      if (itemVisual.isEmpty) {
        heights.add(noteHeight);
      } else {
        final sum = itemVisual.fold<double>(0.0, (acc, vl) => acc + vl.height);
        heights.add(
          sum + ReaderContentBlockItem.listItemBottomSpacing + noteHeight,
        );
      }
      itemOffset += item.spans.fold<int>(
        0,
        (sum, span) => sum + span.text.length,
      );
    }
    return heights;
  }

  /// 测算进入某块首条视觉行时即需预留的段间夹批高度（避免首行+夹批超页却仍强行拆入页底）。
  double _measureFirstLineInterlinearReserve({
    required _InterlinearBlockLayout layout,
    required List<PaginationVisualLine> visualLines,
    required int visualLineIndex,
    required int effectiveStart,
  }) {
    final line = visualLines[visualLineIndex];
    var groupIdx = 0;
    final groupEnds = layout.groupEndOffsets;
    while (groupIdx + 1 < groupEnds.length &&
        line.globalStart >= groupEnds[groupIdx]) {
      groupIdx++;
    }
    final isLastOfGroup =
        visualLineIndex == visualLines.length - 1 ||
        visualLines[visualLineIndex + 1].globalStart >= groupEnds[groupIdx];
    final upperBound =
        isLastOfGroup
            ? groupEnds[groupIdx]
            : visualLines[visualLineIndex + 1].globalStart;
    final notes = <ReaderAnnotation>[
      for (final anchor in layout.anchors)
        if (anchor.groupIndex == groupIdx &&
            anchor.paginationEndOffset > effectiveStart &&
            anchor.paginationEndOffset <= upperBound)
          anchor.annotation,
    ];
    if (notes.isEmpty) return 0.0;
    return ReaderInterlinearNoteBlock.measureHeight(
      notes,
      availableWidth: layout.innerWidth,
      textScale: textScale,
      topSpacing: layout.topSpacing,
    );
  }

  /// 为段间夹批模式建立全章标注终结锚点索引（按块与自然段分组归属，零跨页重复）。
  static Map<int, _InterlinearBlockLayout> _buildInterlinearIndex({
    required List<ContentBlock> blocks,
    required List<int> charOffsets,
    required List<ReaderAnnotation> annotations,
    required ReaderViewSettings settings,
    required double pageWidth,
  }) {
    final noted = <ReaderAnnotation>[
      for (final a in annotations)
        if (a.hasNote) a,
    ]..sort((a, b) => a.startOffset.compareTo(b.startOffset));
    if (noted.isEmpty) return const {};

    final lastAnchorById = <String, _InterlinearAnchor>{};
    final groupEndsByBlock = <int, List<int>>{};

    void scanSpans({
      required List<ReaderInlineSpan> spans,
      required int blockIndex,
      required int groupIndex,
      required int startPaginationCursor,
    }) {
      var cursor = startPaginationCursor;
      for (final span in spans) {
        final spanLen = span.text.length;
        if (spanLen > 0) {
          final spanStart = span.startOffset;
          final spanEnd = spanStart + spanLen;
          for (final ann in noted) {
            if (ann.startOffset >= spanEnd) break;
            if (ann.endOffset <= spanStart) continue;
            final overlapEnd = math.min(ann.endOffset, spanEnd) - spanStart;
            lastAnchorById[ann.id] = _InterlinearAnchor(
              blockIndex: blockIndex,
              groupIndex: groupIndex,
              paginationEndOffset: cursor + overlapEnd,
              annotation: ann,
            );
          }
          cursor += spanLen;
        }
      }
    }

    for (var b = 0; b < blocks.length; b++) {
      final block = blocks[b];
      var cursor = charOffsets[b];
      if (block is ParagraphBlock) {
        final intraGap = ReaderContentBlockItem.intraParagraphGapPx(
          block,
          settings,
        );
        final groups =
            intraGap > 0
                ? splitParagraphLineGroups(block.lines)
                : <List<LineData>>[block.lines];
        final groupEnds = <int>[];
        for (var g = 0; g < groups.length; g++) {
          for (final line in groups[g]) {
            scanSpans(
              spans: line.spans,
              blockIndex: b,
              groupIndex: g,
              startPaginationCursor: cursor + line.collapsedChars,
            );
            cursor += line.sourceChars;
          }
          groupEnds.add(cursor);
        }
        groupEndsByBlock[b] = groupEnds;
      } else if (block is BlockquoteBlock) {
        for (final line in block.lines) {
          scanSpans(
            spans: line.spans,
            blockIndex: b,
            groupIndex: 0,
            startPaginationCursor: cursor + line.collapsedChars,
          );
          cursor += line.sourceChars;
        }
        groupEndsByBlock[b] = <int>[cursor];
      } else if (block is ListBlock) {
        final groupEnds = <int>[];
        for (var i = 0; i < block.items.length; i++) {
          final item = block.items[i];
          scanSpans(
            spans: item.spans,
            blockIndex: b,
            groupIndex: i,
            startPaginationCursor: cursor,
          );
          for (final span in item.spans) {
            cursor += span.text.length;
          }
          groupEnds.add(cursor);
        }
        groupEndsByBlock[b] = groupEnds;
      }
    }

    if (lastAnchorById.isEmpty) return const {};

    final anchorsByBlock = <int, List<_InterlinearAnchor>>{};
    for (final anchor in lastAnchorById.values) {
      anchorsByBlock
          .putIfAbsent(anchor.blockIndex, () => <_InterlinearAnchor>[])
          .add(anchor);
    }

    final result = <int, _InterlinearBlockLayout>{};
    for (final entry in anchorsByBlock.entries) {
      final b = entry.key;
      final block = blocks[b];
      final list =
          entry.value..sort((a, c) {
            final gCmp = a.groupIndex.compareTo(c.groupIndex);
            if (gCmp != 0) return gCmp;
            return a.paginationEndOffset.compareTo(c.paginationEndOffset);
          });
      final double innerWidth;
      final double topSpacing;
      if (block is ParagraphBlock) {
        final indent = ReaderContentBlockItem.paragraphHorizontalIndentPx(
          block.style,
          settings,
          pageWidth,
        );
        innerWidth = math.max(40.0, pageWidth - indent.start - indent.end);
        topSpacing = 0.0;
      } else if (block is BlockquoteBlock) {
        innerWidth = math.max(
          40.0,
          pageWidth - ReaderContentBlockItem.blockquoteInnerLeftPadding,
        );
        topSpacing = 6.0;
      } else if (block is ListBlock) {
        innerWidth = math.max(
          40.0,
          pageWidth - ReaderContentBlockItem.listMarkerColumnWidth,
        );
        topSpacing = 0.0;
      } else {
        continue;
      }
      result[b] = _InterlinearBlockLayout(
        groupEndOffsets: groupEndsByBlock[b] ?? const <int>[],
        anchors: list,
        innerWidth: innerWidth,
        topSpacing: topSpacing,
      );
    }
    return result;
  }

  /// 表格各行在块内的字符前缀：`prefix[i]` = 前 i 行的字符数，长度 = 行数 + 1。
  ///
  /// 行的字符口径与 `BlockClipper.blockCharCount` 完全一致（各单元格可绘制文本相接，
  /// 没有分隔符），否则切点与裁剪两侧对不上，跨页表格会重字或丢字。
  static List<int> _tableRowPrefix(TableBlock block) {
    final prefix = <int>[0];
    var total = 0;
    for (final row in block.rows) {
      total += row.cells.fold(
        0,
        (sum, cell) => sum + cell.fold(0, (s, span) => s + span.text.length),
      );
      prefix.add(total);
    }
    return prefix;
  }

  /// [localStart] 落在哪一行；行尾之后返回行数，让调用方跳过本块。
  static int _rowIndexAtRowStart(List<int> prefix, int localStart) {
    for (var i = 0; i < prefix.length - 1; i++) {
      if (prefix[i + 1] > localStart) return i;
    }
    return prefix.length - 1;
  }

  List<PaginationVisualLine> _visualLinesFor(
    int blockIndex, {
    required bool isContinuation,
  }) {
    final cache =
        isContinuation ? _continuationVisualLines : _regularVisualLines;
    return cache.putIfAbsent(
      blockIndex,
      () => _ReaderPaginationTextLayout.measureVisualLinesInternal(
        blocks[blockIndex],
        pageWidth,
        settings,
        textScale,
        blockGlobalOffset: _charOffsets[blockIndex],
        isContinuation: isContinuation,
      ),
    );
  }

  /// 渲染侧 `BlockClipper.clipBlocksByCharRange` 会把"起点偏移上正好压着的零字符块"
  /// 回退纳入本页（只排除图片：图片由按索引裁剪的图片页单独出页），而二分定位按
  /// `块尾 <= 起点` 把它们判给上一页。两侧对"页首是谁"判断不同，引擎就少算整块高度，
  /// 翻页内容层不可滚 → 页底那一行被静默裁掉。这里按裁剪侧的同一条判据回退。
  ///
  /// 起始正文块属于图片组时整条回退作废：图片组占的是零宽字符窗口，并进来会让本页
  /// 的起止偏移相同，页链原地踏步（真书语料里 walden 前置页实测过）。混合组
  /// （`<hr>` 紧邻 `<img>`）里分隔线被谁渲染仍未定论，作为单独缺陷跟踪。

  int _pageHeadBlockIndex(
    int textStartIndex,
    int effectiveStart, {
    required bool snappedBack,
  }) {
    if (textStartIndex >= blocks.length) return textStartIndex;
    // 游标是被"多走一格"退回来的：那一串零字符块已经由上一页画过，再回退就是画两遍。
    if (snappedBack) return textStartIndex;
    if (_imageGroupStart(textStartIndex) != null) return textStartIndex;
    var index = textStartIndex;
    while (index > 0 &&
        _charOffsets[index - 1] == effectiveStart &&
        blocks[index - 1] is! ImageBlock &&
        _blockChars(index - 1) == 0) {
      index--;
    }
    if (index == textStartIndex) return textStartIndex;
    // 回退范围里若混进图片组成员，同样放弃：图片不在字符裁剪这一侧出页。
    for (var i = index; i < textStartIndex; i++) {
      if (blocks[i] is ImageBlock || _imageGroupStart(i) != null) {
        return textStartIndex;
      }
    }
    return index;
  }

  int _findStartBlockIndex(int startCharOffset) {
    var low = 0;
    var high = blocks.length;
    while (low < high) {
      final middle = low + ((high - low) >> 1);
      final blockEnd = _charOffsets[middle] + _blockChars(middle);
      if (blockEnd <= startCharOffset) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  int _findVisualLineIndex(
    List<PaginationVisualLine> visualLines,
    int startCharOffset,
  ) {
    var low = 0;
    var high = visualLines.length;
    while (low < high) {
      final middle = low + ((high - low) >> 1);
      if (visualLines[middle].globalEnd <= startCharOffset) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  int _safeEndOffset(int candidate, int startCharOffset) =>
      candidate > startCharOffset ? candidate : startCharOffset + 1;
}

/// 负责阅读内容块的像素高度测量与文本样式转换。
abstract final class _ReaderPaginationMetrics {
  static double headingHeight(
    String text,
    int level,
    double effectiveWidth,
    ReaderViewSettings settings,
    double textScale,
  ) {
    // 渲染侧标题继承环境 textScaler，测量必须同样放大：框架的 TextScaler 只放大
    // fontSize，字距与行高原样透传，所以这里也只能 copyWith 字号。样式本身取自
    // ReaderContentBlockItem.headingStyle，两处各写一份就会折出不同的行数。
    final authored = ReaderContentBlockItem.headingStyle(settings, level);
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: authored.copyWith(
          fontSize:
              ReaderContentBlockItem.headingFontSize(
                level: level,
                fontSize: settings.fontSize,
              ) *
              textScale,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: null,
    )..layout(maxWidth: effectiveWidth);
    // 与标题条目的 Padding 逐项对齐：上 14 + 文本 + 下 8 + 块后间距 24。
    return ReaderContentBlockItem.headingTopPadding +
        painter.height +
        ReaderContentBlockItem.headingBottomPadding +
        ReaderContentBlockItem.headingBottomSpacing;
  }

  /// 图片固定槽位高度：与 ReaderContentImage 的渲染槽一致。
  ///
  /// 槽位在解码前后保持不变，测高与真实布局零漂移；640 上限接近手机
  /// 端既有视觉量级（0.78 视口），纯宽度公式使测高无需视口参数。
  static double imageSlotHeight(double effectiveWidth) {
    return math.min(effectiveWidth * 1.35, 640);
  }

  /// 槽位之外要预留的高度：上下内边距 48 + 容器边框 2 再留 4，题注另留一行。
  static const double _imageChromeReserve = 54.0;
  static const double _imageCaptionReserve = 32.0;

  /// 题注行高倍率：渲染与测量共用，见 [imageHeight] 的题注分支。
  static const double captionLineHeight = 1.4;

  /// 把图片槽位收进可用高度；[availableHeight] 非正或无界表示不钳制。
  ///
  /// 渲染侧（`ReaderContentImage`）与测量侧共用这一条：页框给的高度是有限的，
  /// 引擎若仍按宽度公式记 690px，就会把一页算成超预算（链装页与预算对账都跟着错），
  /// 而渲染其实已经收缩放得下。滚动列表拿到的是无界高度，走原公式。
  static double clampImageSlot({
    required double slot,
    required double availableHeight,
    required bool hasCaption,
  }) {
    if (!availableHeight.isFinite || availableHeight <= 0) return slot;
    final bounded =
        availableHeight -
        _imageChromeReserve -
        (hasCaption ? _imageCaptionReserve : 0.0);
    return bounded > 0 && slot > bounded ? bounded : slot;
  }

  static double imageHeight(
    double effectiveWidth,
    String? caption, {
    double textScale = 1.0,
    double availableHeight = 0.0,
  }) {
    // 与 ReaderContentImage 一致：Padding 24*2 + 容器边框 1*2 + 固定槽位 + 可选题注。
    // 边框计入是必须的：Container 会把 BoxDecoration.padding（边框宽度）加进自身
    // 尺寸，漏算会让每个图片位置比真实布局少 2px，多图章节累积成明显位置漂移。
    final captionText = caption?.trim() ?? '';
    var height =
        clampImageSlot(
          slot: imageSlotHeight(effectiveWidth),
          availableHeight: availableHeight,
          hasCaption: captionText.isNotEmpty,
        ) +
        48 +
        2;
    if (captionText.isNotEmpty) {
      // 题注：top 10 + TextPainter（与渲染 Text 同字号/字形，字号同样受文字缩放影响：
      // 渲染侧的 Text 继承环境 textScaler，测量不乘就在大字号下少算一截，图注被裁）。
      // 行高必须显式取同一个常量：渲染侧的 Text 不写 height 时会并入主题的题注行距，
      // 测量按字体固有行高就会少算几个像素，图片块于是每块都差出一截。
      final painter = TextPainter(
        text: TextSpan(
          text: captionText,
          style: TextStyle(
            fontSize: AppTypography.bodyMedium * textScale,
            fontStyle: FontStyle.italic,
            height: captionLineHeight,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: null,
      )..layout(maxWidth: effectiveWidth);
      height += 10 + painter.height;
    }
    return height;
  }

  /// 分割线块高：`Padding(上下)` + `Stack`，Stack 取最高子项（带字形的容器），
  /// 而不是那条 0.5 的细线。常量与渲染共用，避免一侧改窄后静默裁字。
  /// 分割线块高：`Padding(上下)` + `Stack`，Stack 取最高子项（带字形的容器），
  /// 而不是那条 0.5 的细线。常量与渲染共用，避免一侧改窄后静默裁字。
  static const dividerHeight =
      ReaderContentBlockItem.dividerVerticalPadding * 2 +
      ReaderContentBlockItem.dividerGlyphSize;

  /// 表格块高 = 上下外边距 + 各行高。与装页逐行扣的是同一份行高表。
  static double tableHeight(
    List<TableRowData> rows,
    ReaderViewSettings settings,
    double textScale,
  ) {
    return ReaderContentBlockItem.tableVerticalPadding * 2 +
        tableRowHeights(
          rows,
          settings,
          textScale,
        ).fold(0.0, (sum, height) => sum + height);
  }

  /// 每一行占的高度：一行不折行的文字 + 单元格上下内边距 + 该行下边框。
  ///
  /// 渲染把整张表放进横向滚动容器，单元格因此**不折行**；按列宽折行的测量会多算行数。
  /// 表格按行跨页时，装页与测量都只能经由这里取数，两处各写一份就会在页底少一行。
  static List<double> tableRowHeights(
    List<TableRowData> rows,
    ReaderViewSettings settings,
    double textScale,
  ) {
    final heights = <double>[];
    for (final row in rows) {
      var maxCellHeight = 0.0;
      for (final cell in row.cells) {
        final spans = lineTextSpans(cell, settings, textScale);
        if (spans.isEmpty) continue;
        final painter = TextPainter(
          text: TextSpan(
            children: spans,
            style: settings.measurementBaseStyle(textScale: textScale),
          ),
          strutStyle: settings.bodyStrutStyle(textScale: textScale),
          textDirection: TextDirection.ltr,
          maxLines: null,
        )..layout();
        if (painter.height > maxCellHeight) {
          maxCellHeight = painter.height;
        }
      }
      heights.add(
        maxCellHeight +
            ReaderContentBlockItem.tableCellVerticalPadding * 2 +
            ReaderContentBlockItem.tableRowBorderWidth,
      );
    }
    return heights;
  }

  /// 段落逐行实际占据的高度：取相邻行行顶的推进量，末行取段落总高减末行行顶。
  ///
  /// 不能直接累加 `LineMetrics.height`：同一行里混用字族（行内代码、上标）时它按
  /// 该行字号的倍率算，而 `RenderParagraph` 按 strut 的行距推进，实测每条等宽行少
  /// 约 3px。累加值因此比渲染矮，滚动侧的确定高度会把多出来的部分裁掉，翻页侧按
  /// 短了的口径塞页。推进量之和恒等于 `painter.height`，与渲染占据同源。
  static List<double> lineHeightsFromTops(
    List<double> lineTops,
    double totalHeight,
  ) {
    if (lineTops.isEmpty) return const [];
    return [
      for (var i = 0; i < lineTops.length; i++)
        math.max(
          0.0,
          (i + 1 < lineTops.length ? lineTops[i + 1] : totalHeight) -
              (i == 0 ? 0.0 : lineTops[i]),
        ),
    ];
  }

  static List<TextSpan> lineTextSpans(
    List<ReaderInlineSpan> spans,
    ReaderViewSettings settings,
    double textScale,
  ) {
    if (spans.isEmpty) return const [];
    return spans.map((span) {
      // 字号与字族一律取自 spanStyle：渲染侧继承环境 textScaler 时会把字号和
      // 字距一起放大，测量按同一系数缩放才不会出现"按一种宽度折行、按另一种
      // 宽度绘制"。在这里改写 fontSize 会抹掉上标/小标题/行内代码的字号。
      final style = ReaderViewContent.spanStyle(span, settings);
      return TextSpan(text: span.text, style: scaleStyle(style, textScale));
    }).toList();
  }

  /// 按缩放系数放大 TextStyle 中受文字缩放影响的度量。
  ///
  /// 只放大 fontSize：框架的 `TextStyle.getTextStyle` 对 letterSpacing/wordSpacing
  /// 原样透传，把它们一起乘会让测量比渲染宽，折行行数两侧分叉。
  static TextStyle scaleStyle(TextStyle style, double textScale) {
    if (textScale == 1.0) return style;
    return style.copyWith(fontSize: (style.fontSize ?? 0) * textScale);
  }
}

/// 单条段间夹批在分页坐标系中的终结锚点（归属到所在块与自然段分组）。
class _InterlinearAnchor {
  const _InterlinearAnchor({
    required this.blockIndex,
    required this.groupIndex,
    required this.paginationEndOffset,
    required this.annotation,
  });

  final int blockIndex;
  final int groupIndex;
  final int paginationEndOffset;
  final ReaderAnnotation annotation;
}

/// 单个内容块的段间夹批分页布局描述。
class _InterlinearBlockLayout {
  const _InterlinearBlockLayout({
    required this.groupEndOffsets,
    required this.anchors,
    required this.innerWidth,
    required this.topSpacing,
  });

  final List<int> groupEndOffsets;
  final List<_InterlinearAnchor> anchors;
  final double innerWidth;
  final double topSpacing;
}
