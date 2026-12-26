import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/reader/presentation/theme/reader_space_colors.dart';

/// 详情动作排（原型 `.rd-actions`）：
/// - 手机：整行主按钮 + 书架胶囊 + 收藏心形 + 更多；
/// - 平板（`inlineTablet: true`）：对齐 `tablet-v2.css:3048-3095`，单行紧凑 44px 柔鼠尾草主药丸 + 书架药丸 + 圆心 + 圆更多。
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
    this.inlineTablet = false,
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
  final bool inlineTablet;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (inlineTablet) {
      return _buildTabletInlineRow(context, l10n);
    }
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

  Widget _buildTabletInlineRow(BuildContext context, AppLocalizations l10n) {
    final tokens = TabletV2Tokens.of(context);
    final shelfLabel =
        bookshelfAdded
            ? l10n.readerDetailOnBookshelf
            : l10n.readerAddToBookshelf;
    final shelfFg = bookshelfAdded ? tokens.accText : tokens.panelInk;

    Widget circleBtn({
      required OmniIconsData icon,
      required String tooltip,
      required VoidCallback? onTap,
      double iconSize = 18,
      bool active = false,
      bool filledWhenActive = false,
      bool busy = false,
    }) {
      return Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          toggled: active,
          label: tooltip,
          child: InkWell(
            onTap: busy ? null : onTap,
            customBorder: const CircleBorder(),
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? tokens.selFill : tokens.panelColor,
                border: Border.all(
                  color: active ? tokens.progAccent : tokens.line2,
                ),
              ),
              child:
                  busy
                      ? Icon(
                        Icons.hourglass_top_rounded,
                        size: 16,
                        color: tokens.panelInk,
                      )
                      : OmniIcon(
                        icon: icon,
                        size: iconSize,
                        filled: filledWhenActive && active,
                        color: active ? tokens.accText : tokens.panelInk,
                      ),
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton.icon(
          onPressed: onRead,
          icon: OmniIcon(
            icon: OmniIcons.book,
            size: 17,
            color: tokens.btnAccentInk,
          ),
          label: Text(
            primaryLabel,
            style: TextStyle(
              fontSize: AppTypography.bodyMedium,
              fontWeight: FontWeight.w700,
              color: tokens.btnAccentInk,
            ),
          ),
          style: FilledButton.styleFrom(
            backgroundColor:
                onRead == null
                    ? tokens.btnAccent.withValues(alpha: 0.45)
                    : tokens.btnAccent,
            foregroundColor: tokens.btnAccentInk,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 24),
            shape: const StadiumBorder(),
          ),
        ),
        Semantics(
          button: true,
          toggled: bookshelfAdded,
          label: shelfLabel,
          child: InkWell(
            onTap: bookshelfBusy ? null : onToggleBookshelf,
            borderRadius: BorderRadius.circular(22),
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: bookshelfAdded ? tokens.selFill : tokens.panelColor,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: bookshelfAdded ? tokens.progAccent : tokens.line2,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (bookshelfBusy)
                    Icon(Icons.hourglass_top_rounded, size: 15, color: shelfFg)
                  else
                    OmniIcon(
                      icon: bookshelfAdded ? OmniIcons.check : OmniIcons.plus,
                      size: 16,
                      color: shelfFg,
                    ),
                  const SizedBox(width: 7),
                  Text(
                    shelfLabel,
                    style: TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                      color: shelfFg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        circleBtn(
          icon: OmniIcons.heart,
          tooltip: l10n.readerDetailFavorite,
          active: favorited,
          filledWhenActive: true,
          busy: favoriteBusy,
          onTap: onToggleFavorite,
        ),
        circleBtn(
          icon: OmniIcons.more,
          iconSize: 20,
          tooltip: l10n.coreMore,
          onTap: onMore,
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
