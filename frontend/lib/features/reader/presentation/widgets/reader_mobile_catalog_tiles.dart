import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_book_cover.dart';

const BorderRadius _kCoverRadius = BorderRadius.only(
  topLeft: Radius.circular(3),
  topRight: Radius.circular(9),
  bottomRight: Radius.circular(9),
  bottomLeft: Radius.circular(3),
);

/// 移动端书库/书架网格卡片（1:1 复刻原型 `.rl-item` + `.rd-cover.sm`）。
///
/// 2:3 书脊圆角封面 + 书脊暗影 + 斜向光泽 + 底部 3dp 酸绿进度条 +
/// 左上状态徽标/多选勾选框 + 左下多卷角标 + 右上书库快捷加书架开关 +
/// 底部两行书名与单行作者。
class ReaderMobileCoverTile extends StatelessWidget {
  const ReaderMobileCoverTile({
    required this.item,
    required this.isShelfPage,
    required this.selecting,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    this.volumeCount = 1,
    this.onToggleBookshelf,
    super.key,
  });

  final ReaderItem item;
  final bool isShelfPage;
  final bool selecting;
  final bool selected;
  final int volumeCount;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onToggleBookshelf;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final percent = normalizeReaderProgressPercent(item.progressPercent);
    final rawAuthor =
        item.authorName?.trim().isNotEmpty == true
            ? item.authorName!.trim()
            : '';
    // 原型书架/书库副标题：有卷号时展示 `Vol. N · 作者`，否则展示作者。
    final authorText =
        item.volumeNumber != null && item.volumeNumber! > 0
            ? (rawAuthor.isNotEmpty
                ? 'Vol. ${item.volumeNumber} · $rawAuthor'
                : 'Vol. ${item.volumeNumber}')
            : rawAuthor;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        MobilePressable(
          semanticLabel: item.title,
          onTap: onTap,
          onLongPress: onLongPress,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 2 / 3,
                child: AnimatedContainer(
                  duration: MotionToken.reduced(context, MotionToken.fast),
                  decoration: BoxDecoration(
                    borderRadius: _kCoverRadius,
                    border:
                        selected
                            ? Border.all(color: env.accent, width: 2)
                            : null,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: _kCoverRadius,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ReaderBookCover(
                          item: item,
                          size: ReaderCoverSize.grid,
                          thumbnailWidth: 300,
                        ),
                        // 书脊阴影 + 斜向高光光泽（原型 .mr-spine / .mr-sheen）。
                        IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.black.withValues(alpha: 0.34),
                                  Colors.white.withValues(alpha: 0.16),
                                  Colors.black.withValues(alpha: 0.1),
                                  Colors.transparent,
                                ],
                                stops: const [0.0, 0.03, 0.07, 0.14],
                              ),
                            ),
                          ),
                        ),
                        IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Colors.white.withValues(alpha: 0.18),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.2),
                                ],
                                stops: const [0.0, 0.38, 1.0],
                              ),
                            ),
                          ),
                        ),
                        // 底部 3dp 酸绿进度细条（0 < progress < 100）。
                        if (percent > 0 && percent < 100)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: 3,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: (percent / 100).clamp(0.0, 1.0),
                                child: ColoredBox(color: env.accent),
                              ),
                            ),
                          ),
                        // 左上：多选态显示圆形勾选框，常态显示状态徽标（NEW / 已完成）。
                        if (selecting)
                          Positioned(
                            top: 6,
                            left: 6,
                            child: _SelectionTick(selected: selected),
                          )
                        else
                          Positioned(
                            top: 6,
                            left: 6,
                            child: _StatusCornerBadge(
                              percent: percent,
                              isFinished: percent >= 90,
                            ),
                          ),
                        // 左下：多卷系列折叠角标。
                        if (volumeCount > 1)
                          Positioned(
                            left: 6,
                            bottom: 6,
                            child: _CoverGlassPill(
                              label: l10n.readerSeriesVolumeCount(volumeCount),
                            ),
                          ),
                        // 书库页多选态右下：已在书架小书本角标（原型 .rl-onshelf）。
                        if (selecting && !isShelfPage && item.addedToBookshelf)
                          Positioned(
                            right: 6,
                            bottom: 8,
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: env.accent,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.25),
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: OmniIcon(
                                icon: OmniIcons.book,
                                size: 11,
                                color: env.onAccent,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: env.ink,
                  fontSize: AppTypography.bodySmall,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
              if (authorText.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  authorText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: env.inkMuted,
                    fontSize: AppTypography.labelSmall,
                  ),
                ),
              ],
            ],
          ),
        ),
        // 书库页非多选态右上：24dp 圆形书架快捷开关（原型 .rl-add，扩展 44dp 点击区）。
        if (!selecting && !isShelfPage && onToggleBookshelf != null)
          Positioned(
            top: -4,
            right: -4,
            child: _ShelfQuickToggle(
              onShelf: item.addedToBookshelf,
              onTap: onToggleBookshelf!,
              tooltip:
                  item.addedToBookshelf
                      ? l10n.readerRemoveFromBookshelf
                      : l10n.readerAddToBookshelf,
            ),
          ),
      ],
    );
  }
}

/// 移动端书库/书架发丝线列表行（1:1 复刻原型 `.rl-list > .rl-row`）。
class ReaderMobileListRow extends StatelessWidget {
  const ReaderMobileListRow({
    required this.item,
    required this.isShelfPage,
    required this.selecting,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    this.onToggleBookshelf,
    super.key,
  });

  final ReaderItem item;
  final bool isShelfPage;
  final bool selecting;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onToggleBookshelf;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final percent = normalizeReaderProgressPercent(item.progressPercent);
    final finished = percent >= 90;
    final statusLabel =
        finished
            ? l10n.desktopBookFinished
            : percent > 0
            ? '${percent.round()}%'
            : l10n.notificationFilterUnreadLabel;
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final typeLabel =
        item.readerType == 'MANGA'
            ? (isZh ? '日漫' : 'Manga')
            : item.isComic
            ? l10n.desktopBookTypeComic
            : l10n.desktopBookTypeBook;
    final author = item.authorName?.trim();
    final volPrefix =
        item.volumeNumber != null && item.volumeNumber! > 0
            ? 'Vol. ${item.volumeNumber}'
            : null;
    final metaParts = <String>[
      if (volPrefix != null) volPrefix,
      if (author != null && author.isNotEmpty) author,
      typeLabel,
    ];
    final metaLine = metaParts.join(' · ');

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: env.line07)),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              onLongPress: onLongPress,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    if (selecting) ...[
                      _SelectionTick(selected: selected),
                      const SizedBox(width: 10),
                    ],
                    SizedBox(
                      width: 46,
                      child: AspectRatio(
                        aspectRatio: 2 / 3,
                        child: ClipRRect(
                          borderRadius: _kCoverRadius,
                          child: ReaderBookCover(
                            item: item,
                            size: ReaderCoverSize.row,
                            thumbnailWidth: 160,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: env.ink,
                              fontSize: AppTypography.bodyMedium,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            metaLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: env.inkMuted,
                              fontSize: AppTypography.labelSmall,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: SizedBox(
                              height: 3,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ColoredBox(color: env.line12),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor: (percent / 100).clamp(
                                        0.0,
                                        1.0,
                                      ),
                                      child: ColoredBox(color: env.accent),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!selecting && !isShelfPage && onToggleBookshelf != null) ...[
            const SizedBox(width: 6),
            _ShelfQuickToggle(
              onShelf: item.addedToBookshelf,
              inline: true,
              onTap: onToggleBookshelf!,
              tooltip:
                  item.addedToBookshelf
                      ? l10n.readerRemoveFromBookshelf
                      : l10n.readerAddToBookshelf,
            ),
          ],
        ],
      ),
    );
  }
}

/// 底部两行悬浮多选批量工具栏（1:1 复刻原型 `.rl-page .rl-bulk`）。
class ReaderMobileBulkBar extends StatelessWidget {
  const ReaderMobileBulkBar({
    required this.selectedCount,
    required this.allSelected,
    required this.isShelfPage,
    required this.busy,
    required this.onToggleSelectAll,
    required this.onMarkFinished,
    required this.onBulkShelfAction,
    super.key,
  });

  final int selectedCount;
  final bool allSelected;
  final bool isShelfPage;
  final bool busy;
  final VoidCallback onToggleSelectAll;
  final VoidCallback onMarkFinished;
  final VoidCallback onBulkShelfAction;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final disabled = busy || selectedCount == 0;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: env.sheetSolid,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: env.line12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.filesSelectedCount(selectedCount),
                  style: TextStyle(
                    color: env.ink,
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: busy ? null : onToggleSelectAll,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 6,
                    ),
                    child: Text(
                      allSelected ? l10n.filesDeselect : l10n.filesSelectAll,
                      style: TextStyle(
                        color: env.accent,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _BulkActionButton(
                  icon: OmniIcons.check,
                  label: l10n.desktopBookMarkRead,
                  primary: true,
                  disabled: disabled,
                  onTap: onMarkFinished,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _BulkActionButton(
                  icon: isShelfPage ? OmniIcons.close : OmniIcons.book,
                  label:
                      isShelfPage
                          ? l10n.readerRemoveFromBookshelf
                          : l10n.readerAddToBookshelf,
                  primary: false,
                  disabled: disabled,
                  onTap: onBulkShelfAction,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 虚线边框空态卡片（1:1 复刻原型 `.rh-empty`）。
class ReaderMobileCatalogEmptyCard extends StatelessWidget {
  const ReaderMobileCatalogEmptyCard({
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final OmniIconsData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
      decoration: BoxDecoration(
        color: env.surfaceTint,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: env.line15),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          OmniIcon(icon: icon, size: 26, color: env.inkMuted),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: env.ink,
              fontSize: AppTypography.headlineSection,
              fontWeight: FontWeight.w400,
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: env.inkMuted,
                fontSize: AppTypography.bodySmall,
              ),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            GestureDetector(
              onTap: onAction,
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  color: env.accent,
                  borderRadius: BorderRadius.circular(19),
                ),
                alignment: Alignment.center,
                child: Text(
                  actionLabel!,
                  style: TextStyle(
                    color: env.onAccent,
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BulkActionButton extends StatelessWidget {
  const _BulkActionButton({
    required this.icon,
    required this.label,
    required this.primary,
    required this.disabled,
    required this.onTap,
  });

  final OmniIconsData icon;
  final String label;
  final bool primary;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final bg = primary ? env.accent : env.line10;
    final fg = primary ? env.onAccent : env.ink;
    return Opacity(
      opacity: disabled ? 0.4 : 1.0,
      alwaysIncludeSemantics: true,
      child: GestureDetector(
        onTap: disabled ? null : onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OmniIcon(icon: icon, size: 15, color: fg),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: AppTypography.bodySmall,
                    fontWeight: FontWeight.w600,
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

class _SelectionTick extends StatelessWidget {
  const _SelectionTick({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: selected ? env.accent : Colors.black.withValues(alpha: 0.35),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      alignment: Alignment.center,
      child:
          selected
              ? OmniIcon(icon: OmniIcons.check, size: 12, color: env.onAccent)
              : null,
    );
  }
}

class _StatusCornerBadge extends StatelessWidget {
  const _StatusCornerBadge({required this.percent, required this.isFinished});

  final double percent;
  final bool isFinished;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    if (isFinished || percent >= 90) {
      return Container(
        width: 22,
        height: 20,
        decoration: BoxDecoration(
          color: env.accent.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: OmniIcon(icon: OmniIcons.check, size: 11, color: env.onAccent),
      );
    }
    if (percent <= 0) {
      return Container(
        constraints: const BoxConstraints(minWidth: 22),
        height: 20,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: env.accent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          Localizations.localeOf(context).languageCode == 'zh' ? '新书' : 'NEW',
          style: TextStyle(
            color: env.onAccent,
            fontSize: AppTypography.labelSmall,
            fontWeight: FontWeight.w700,
            height: 1.0,
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class _CoverGlassPill extends StatelessWidget {
  const _CoverGlassPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: MobileEnvBlur(
        sigma: 6,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          color: Colors.black.withValues(alpha: 0.55),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _ShelfQuickToggle extends StatelessWidget {
  const _ShelfQuickToggle({
    required this.onShelf,
    required this.onTap,
    required this.tooltip,
    this.inline = false,
  });

  final bool onShelf;
  final VoidCallback onTap;
  final String tooltip;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final diameter = inline ? 30.0 : 24.0;
    final bg =
        onShelf
            ? env.accent
            : (inline ? env.line09 : Colors.black.withValues(alpha: 0.46));
    final fg = onShelf ? env.onAccent : (inline ? env.ink : Colors.white);
    final border =
        onShelf
            ? Colors.transparent
            : (inline ? env.line12 : Colors.white.withValues(alpha: 0.22));

    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: Border.all(color: border),
              ),
              alignment: Alignment.center,
              child: OmniIcon(
                icon: onShelf ? OmniIcons.check : OmniIcons.plus,
                size: inline ? 15 : 13,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
