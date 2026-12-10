import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/reader/presentation/theme/reader_space_colors.dart';

/// 详情动作排（原型 `.rd-actions`）：整行主按钮 + 书架胶囊 + 收藏心形 + 更多。
///
/// 主按钮吃掉整行宽度，其余三枚控件按原型的 flex 比例排在第二行：
/// 书架胶囊占满剩余宽度，心形与更多各占一枚 46 方钮。
class BookDetailActionsBar extends StatelessWidget {
  const BookDetailActionsBar({
    required this.primaryLabel,
    required this.onRead,
    required this.bookshelfAdded,
    required this.bookshelfBusy,
    required this.onToggleBookshelf,
    required this.favorited,
    required this.favoriteBusy,
    required this.onToggleFavorite,
    required this.onMore,
    super.key,
  });

  final String primaryLabel;

  /// 清单未就绪（仍在解析或解析失败）时为 null：按钮转灰，不给按下去没反应的入口。
  final VoidCallback? onRead;
  final bool bookshelfAdded;
  final bool bookshelfBusy;
  final VoidCallback onToggleBookshelf;
  final bool favorited;
  final bool favoriteBusy;
  final VoidCallback onToggleFavorite;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MobilePressable(
          semanticLabel: primaryLabel,
          onTap: onRead,
          child: Container(
            height: 52,
            decoration: BoxDecoration(
              color:
                  onRead == null
                      ? context.env.accent.withValues(alpha: 0.45)
                      : context.env.accent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OmniIcon(
                  icon: OmniIcons.book,
                  size: 18,
                  color: context.env.onAccent,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    primaryLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.env.onAccent,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _ShelfPill(
                added: bookshelfAdded,
                busy: bookshelfBusy,
                onTap: onToggleBookshelf,
              ),
            ),
            const SizedBox(width: 8),
            _SquareAction(
              icon: OmniIcons.heart,
              tooltip: l10n.readerDetailFavorite,
              active: favorited,
              activeColor:
                  context.env.brightness == Brightness.light
                      ? context.env.statusDanger
                      : ReaderSpaceColors.favoriteCoral,
              filledWhenActive: true,
              busy: favoriteBusy,
              onTap: onToggleFavorite,
            ),
            const SizedBox(width: 8),
            _SquareAction(
              icon: OmniIcons.more,
              iconSize: 22,
              tooltip: l10n.coreMore,
              onTap: onMore,
            ),
          ],
        ),
      ],
    );
  }
}

/// 书架胶囊（原型 `.rd-shelfrow`）：占满剩余宽度，激活态换成强调色描边与文字。
class _ShelfPill extends StatelessWidget {
  const _ShelfPill({
    required this.added,
    required this.busy,
    required this.onTap,
  });

  final bool added;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label =
        added ? l10n.readerDetailOnBookshelf : l10n.readerAddToBookshelf;
    final foreground = added ? context.env.accentInk : context.env.ink;
    return MobilePressable(
      semanticLabel: label,
      onTap: busy ? null : onTap,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color:
              added
                  ? context.env.accent.withValues(alpha: 0.14)
                  : context.env.surfaceTint,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color:
                added
                    ? context.env.accent.withValues(alpha: 0.55)
                    : context.env.line13,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              OmniIcon(
                icon: added ? OmniIcons.check : OmniIcons.plus,
                size: 17,
                color: foreground,
              ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: foreground,
                  fontSize: AppTypography.bodyMedium,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareAction extends StatelessWidget {
  const _SquareAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconSize = 18,
    this.active = false,
    this.activeColor,
    this.filledWhenActive = false,
    this.busy = false,
  });

  final OmniIconsData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double iconSize;
  final bool active;
  final Color? activeColor;
  final bool filledWhenActive;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final activeColor = this.activeColor ?? context.env.accentInk;
    return Tooltip(
      message: tooltip,
      child: MobilePressable(
        semanticLabel: tooltip,
        onTap: busy ? null : onTap,
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color:
                active
                    ? activeColor.withValues(alpha: 0.14)
                    : context.env.surfaceTint,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
                  active
                      ? activeColor.withValues(alpha: 0.5)
                      : context.env.line13,
            ),
          ),
          child: Center(
            child:
                busy
                    ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : OmniIcon(
                      icon: icon,
                      size: iconSize,
                      filled: filledWhenActive && active,
                      color: active ? activeColor : context.env.ink,
                    ),
          ),
        ),
      ),
    );
  }
}
