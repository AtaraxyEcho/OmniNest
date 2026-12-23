part of 'desktop_home_page.dart';

/// Quiet Space 首页四模块台账（样例 `Home.tsx:69-76` + `quiet.css:92, 192-257`）。
///
/// 顶底 hairline 分隔线配合四列 14px 列间距与每格左侧 hairline；悬停任一格时
/// 图标、数字与右箭头平滑转为模块主题色、说明文字提亮、其余三格柔和退暗至 50%，
/// 无顶部横条（样例 `quiet.css:195` 末尾 `inset: auto` 使 `::before` 宽为 0 不渲染）。
class _QuietShortcuts extends StatefulWidget {
  const _QuietShortcuts({
    required this.movieCount,
    required this.moviesInProgress,
    required this.trackCount,
    required this.listeningHours,
    required this.photoCount,
    required this.photosAddedToday,
    required this.bookCount,
    required this.readingStreak,
    required this.backdropActive,
    required this.compact,
  });

  final int movieCount;
  final int moviesInProgress;
  final int trackCount;
  final double listeningHours;
  final int photoCount;
  final int photosAddedToday;
  final int bookCount;
  final int readingStreak;
  final bool backdropActive;
  final bool compact;

  @override
  State<_QuietShortcuts> createState() => _QuietShortcutsState();
}

class _QuietShortcutsState extends State<_QuietShortcuts> {
  int? _hoveredIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final fmt = NumberFormat.decimalPattern(locale);

    final items = <_ShortcutEntry>[
      _ShortcutEntry(
        route: DesktopRoutes.movies,
        icon: DesktopIcons.film,
        label: l10n.desktopNavMovies,
        numText: fmt.format(widget.movieCount),
        unit: l10n.desktopHomeQuietUnitTitles,
        detail: l10n.desktopHomeQuietMoviesDetail(widget.moviesInProgress),
        tone: DesktopPalette.shortcutMovies,
      ),
      _ShortcutEntry(
        route: DesktopRoutes.music,
        icon: DesktopIcons.music,
        label: l10n.desktopNavMusic,
        numText: fmt.format(widget.trackCount),
        unit: l10n.desktopHomeQuietUnitTracks,
        detail: l10n.desktopHomeQuietMusicDetail(
          widget.listeningHours.toStringAsFixed(1),
        ),
        tone: DesktopPalette.shortcutMusic,
      ),
      _ShortcutEntry(
        route: DesktopRoutes.photos,
        icon: DesktopIcons.image,
        label: l10n.desktopNavPhotos,
        numText: fmt.format(widget.photoCount),
        unit: l10n.desktopHomeQuietUnitPhotos,
        detail: l10n.desktopHomeQuietPhotosDetail(widget.photosAddedToday),
        tone: DesktopPalette.shortcutPhotos,
      ),
      _ShortcutEntry(
        route: DesktopRoutes.reader,
        icon: DesktopIcons.book,
        label: l10n.desktopNavReader,
        numText: fmt.format(widget.bookCount),
        unit: l10n.desktopHomeQuietUnitBooks,
        detail: l10n.desktopHomeQuietReaderDetail(widget.readingStreak),
        tone: DesktopPalette.shortcutReader,
      ),
    ];

    return AnimatedPadding(
      duration: DesktopMotion.of(context, DesktopMotion.soft),
      curve: DesktopMotion.ease,
      padding: EdgeInsets.only(bottom: widget.compact ? 32 : 44),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewportWidth = MediaQuery.sizeOf(context).width;
          final twoCol = viewportWidth <= 700 || constraints.maxWidth < 560;
          final narrow = viewportWidth <= 950;
          final medium = viewportWidth <= 1180;

          Widget buildCell(int index, {required bool hasLeftBorder}) {
            final dimmed = _hoveredIndex != null && _hoveredIndex != index;
            return _QuietShortcutCell(
              entry: items[index],
              isZh: isZh,
              dimmed: dimmed,
              narrow: narrow,
              medium: medium,
              compact: widget.compact,
              backdropActive: widget.backdropActive,
              hasLeftBorder: hasLeftBorder,
              onHoverChanged: (hover) {
                if (hover) {
                  setState(() => _hoveredIndex = index);
                } else if (_hoveredIndex == index) {
                  setState(() => _hoveredIndex = null);
                }
              },
              onTap: () => context.go(items[index].route),
            );
          }

          if (twoCol) {
            final hairline = DesktopCanvasTextTone.of(context).hairline;
            final showHairlines = !widget.backdropActive;
            return Container(
              decoration:
                  showHairlines
                      ? BoxDecoration(
                        border: Border(
                          top: BorderSide(color: hairline),
                          bottom: BorderSide(color: hairline),
                        ),
                      )
                      : null,
              child: Column(
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: buildCell(0, hasLeftBorder: showHairlines),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: buildCell(1, hasLeftBorder: showHairlines),
                        ),
                      ],
                    ),
                  ),
                  if (showHairlines)
                    Container(height: 1, color: hairline)
                  else
                    const SizedBox(height: 12),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: buildCell(2, hasLeftBorder: showHairlines),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: buildCell(3, hasLeftBorder: showHairlines),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

          final hairline = DesktopCanvasTextTone.of(context).hairline;
          final showHairlines = !widget.backdropActive;
          return Container(
            decoration:
                showHairlines
                    ? BoxDecoration(
                      border: Border(
                        top: BorderSide(color: hairline),
                        bottom: BorderSide(color: hairline),
                      ),
                    )
                    : null,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(width: 14),
                    Expanded(child: buildCell(i, hasLeftBorder: showHairlines)),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

@immutable
class _ShortcutEntry {
  const _ShortcutEntry({
    required this.route,
    required this.icon,
    required this.label,
    required this.numText,
    required this.unit,
    required this.detail,
    required this.tone,
  });

  final String route;
  final IconData icon;
  final String label;
  final String numText;
  final String detail;
  final String unit;
  final Color tone;
}

class _QuietShortcutCell extends StatefulWidget {
  const _QuietShortcutCell({
    required this.entry,
    required this.isZh,
    required this.dimmed,
    required this.narrow,
    required this.medium,
    required this.compact,
    required this.backdropActive,
    required this.hasLeftBorder,
    required this.onHoverChanged,
    required this.onTap,
  });

  final _ShortcutEntry entry;
  final bool isZh;
  final bool dimmed;
  final bool narrow;
  final bool medium;
  final bool compact;
  final bool backdropActive;
  final bool hasLeftBorder;
  final ValueChanged<bool> onHoverChanged;
  final VoidCallback onTap;

  @override
  State<_QuietShortcutCell> createState() => _QuietShortcutCellState();
}

class _QuietShortcutCellState extends State<_QuietShortcutCell> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final active = _hovered || _focused;
    final toneInk =
        skin.isDark
            ? widget.entry.tone
            : Color.lerp(widget.entry.tone, Colors.black, 0.40)!;
    final padding =
        widget.compact
            ? const EdgeInsets.fromLTRB(20, 10, 20, 12)
            : widget.medium
            ? const EdgeInsets.symmetric(horizontal: 18, vertical: 20)
            : const EdgeInsets.fromLTRB(24, 22, 24, 24);

    final numBaseStyle = DesktopType.quietFigure(
      skin.text,
      compact: widget.medium,
    );
    // 样例 quiet.css:251-252：中文 12px w500 字距 .06em，西文 11px w500 大写字距 .12em。
    final labelStyle =
        widget.isZh
            ? DesktopType.caption(
              skin.text2,
            ).copyWith(fontWeight: FontWeight.w500, letterSpacing: 0.72)
            : DesktopType.micro(
              skin.text2,
            ).copyWith(fontWeight: FontWeight.w500, letterSpacing: 1.32);

    Widget inner = TweenAnimationBuilder<double>(
      tween: Tween<double>(end: active ? 1.0 : 0.0),
      duration: DesktopMotion.of(context, DesktopMotion.soft),
      curve: DesktopMotion.ease,
      builder: (context, activeT, _) {
        final iconColor = Color.lerp(skin.text3, toneInk, activeT)!;
        final numColor = Color.lerp(skin.text, toneInk, activeT)!;
        final detailColor = Color.lerp(skin.text3, skin.text2, activeT)!;
        return AnimatedPadding(
          duration: DesktopMotion.of(context, DesktopMotion.soft),
          curve: DesktopMotion.ease,
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: Center(
                      child: Icon(
                        widget.entry.icon,
                        size: 18,
                        color: iconColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.isZh
                          ? widget.entry.label
                          : widget.entry.label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: labelStyle,
                    ),
                  ),
                  if (!widget.narrow)
                    AnimatedOpacity(
                      duration: DesktopMotion.of(context, DesktopMotion.soft),
                      curve: DesktopMotion.ease,
                      opacity: active ? 1 : 0,
                      alwaysIncludeSemantics: true,
                      child: AnimatedSlide(
                        duration: DesktopMotion.of(context, DesktopMotion.dock),
                        curve: DesktopMotion.ease,
                        offset:
                            _pressed
                                ? const Offset(0.2, 0)
                                : active
                                ? Offset.zero
                                : const Offset(-0.65, 0),
                        child: Icon(
                          DesktopIcons.east,
                          size: 15,
                          color: toneInk,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(
                      widget.entry.numText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: numBaseStyle.copyWith(color: numColor),
                    ),
                  ),
                  if (!widget.medium) ...[
                    const SizedBox(width: 8),
                    Text(
                      widget.entry.unit,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.micro(skin.text3),
                    ),
                  ],
                ],
              ),
              if (!widget.narrow) ...[
                const SizedBox(height: 8),
                Text(
                  widget.entry.detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.quietCaption(detailColor),
                ),
              ],
            ],
          ),
        );
      },
    );

    if (widget.backdropActive) {
      final solidSurface = LowPerfScope.isSolidSurface(context);
      final bgDecoration =
          solidSurface
              ? BoxDecoration(color: skin.panelSolid)
              : (skin.isDark
                  ? BoxDecoration(
                    color: DesktopPalette.stageBlack.withValues(alpha: 0.46),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  )
                  : BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.78),
                        skin.panelSolid.withValues(alpha: 0.66),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.52),
                    ),
                  ));
      inner = DesktopGlassSurface(
        borderRadius: BorderRadius.zero,
        blur: 22,
        saturation: skin.isDark ? 1.45 : 1.36,
        child: DecoratedBox(decoration: bgDecoration, child: inner),
      );
    }

    return AnimatedOpacity(
      duration: DesktopMotion.of(context, DesktopMotion.themeFade),
      curve: DesktopMotion.ease,
      opacity: widget.dimmed ? 0.5 : 1.0,
      alwaysIncludeSemantics: true,
      // 显式 MouseRegion 确保桌面端鼠标悬停立即触发，不依赖 FocusHighlightMode。
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) {
          if (!_hovered) {
            setState(() => _hovered = true);
            widget.onHoverChanged(true);
          }
        },
        onExit: (_) {
          if (_hovered) {
            setState(() => _hovered = false);
            widget.onHoverChanged(false);
          }
        },
        child: FocusableActionDetector(
          onShowFocusHighlight: (focus) {
            if (_focused != focus) {
              setState(() => _focused = focus);
            }
          },
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap();
                return null;
              },
            ),
          },
          child: GestureDetector(
            onTap: widget.onTap,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            behavior: HitTestBehavior.opaque,
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  left:
                      widget.hasLeftBorder
                          ? BorderSide(
                            color: DesktopCanvasTextTone.of(context).hairline,
                          )
                          : BorderSide.none,
                ),
                boxShadow:
                    _focused
                        ? [
                          BoxShadow(
                            color: widget.entry.tone,
                            spreadRadius: -4,
                            blurRadius: 0,
                          ),
                        ]
                        : null,
              ),
              child: inner,
            ),
          ),
        ),
      ),
    );
  }
}
