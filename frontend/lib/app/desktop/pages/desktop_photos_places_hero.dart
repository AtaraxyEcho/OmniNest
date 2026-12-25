part of 'desktop_photos_page.dart';

/// 地点行程摘要：由真实照片的拍摄时间聚合出起止日期与跨越天数（样例 `Photos.tsx:216-223`）。
class _PlaceTripSummary {
  const _PlaceTripSummary({
    required this.rangeText,
    required this.days,
    required this.earliest,
  });

  final String rangeText;
  final int days;
  final DateTime earliest;
}

_PlaceTripSummary? _computePlaceTripSummary(
  List<PhotoItem> photos,
  Locale locale,
) {
  DateTime? earliest;
  DateTime? latest;
  for (final photo in photos) {
    final dt = photo.dateTaken ?? photo.createdAt;
    if (dt == null) {
      continue;
    }
    final day = DateTime(dt.year, dt.month, dt.day);
    if (earliest == null || day.isBefore(earliest)) {
      earliest = day;
    }
    if (latest == null || day.isAfter(latest)) {
      latest = day;
    }
  }
  if (earliest == null || latest == null) {
    return null;
  }
  final fmt = DateFormat.MMMd(locale.toLanguageTag());
  final rangeText =
      earliest == latest
          ? fmt.format(earliest)
          : '${fmt.format(earliest)} – ${fmt.format(latest)}';
  final days = latest.difference(earliest).inDays + 1;
  return _PlaceTripSummary(
    rangeText: rangeText,
    days: days,
    earliest: earliest,
  );
}

/// 地点页沉浸式编辑部 Hero（完整对齐样例 `Photos.tsx:173-186` 与 `polish.css:751-830`）：
/// 左侧为编号眉标、超大衬线地名、区域/照片数/行程日期/经纬度、前后切换圆钮、
/// 可展开搜索框与带边缘渐变羽化且自动居中滚动的地点胶囊；右侧为 3D 点阵地球与浮动控制胶囊。
class _PlacesEditorialHero extends StatefulWidget {
  const _PlacesEditorialHero({
    required this.groups,
    required this.places,
    required this.routeOrder,
    required this.selectedName,
    required this.selectedGroup,
    required this.displayCount,
    required this.tripSummary,
    required this.resolvedCoords,
    required this.onSelect,
  });

  final List<PhotoGroup> groups;
  final List<DesktopGlobePlace> places;
  final List<String> routeOrder;
  final String selectedName;
  final PhotoGroup selectedGroup;
  final int displayCount;
  final _PlaceTripSummary? tripSummary;
  final ({double lat, double lon})? resolvedCoords;
  final ValueChanged<String> onSelect;

  @override
  State<_PlacesEditorialHero> createState() => _PlacesEditorialHeroState();
}

class _PlacesEditorialHeroState extends State<_PlacesEditorialHero> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _chipsScroll = ScrollController();
  final Map<String, GlobalKey> _chipKeys = {};
  String _query = '';
  bool _searchFocused = false;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onFocusChange);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollChipToCenter());
  }

  @override
  void didUpdateWidget(covariant _PlacesEditorialHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedName != widget.selectedName) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollChipToCenter(),
      );
    }
  }

  void _scrollChipToCenter() {
    if (!mounted || !_chipsScroll.hasClients) {
      return;
    }
    final key = _chipKeys[widget.selectedName];
    final chipContext = key?.currentContext;
    if (chipContext == null) {
      return;
    }
    Scrollable.ensureVisible(
      chipContext,
      alignment: 0.5,
      duration: DesktopMotion.of(context, DesktopMotion.soft),
      curve: DesktopMotion.ease,
    );
  }

  void _onFocusChange() {
    if (mounted && _searchFocused != _searchFocus.hasFocus) {
      setState(() => _searchFocused = _searchFocus.hasFocus);
    }
  }

  @override
  void dispose() {
    _searchFocus
      ..removeListener(_onFocusChange)
      ..dispose();
    _searchController.dispose();
    _chipsScroll.dispose();
    super.dispose();
  }

  void _step(int delta) {
    if (widget.groups.isEmpty) {
      return;
    }
    final current = widget.groups.indexWhere(
      (g) => g.groupKey == widget.selectedName,
    );
    final base = current < 0 ? 0 : current;
    final next = (base + delta + widget.groups.length) % widget.groups.length;
    widget.onSelect(widget.groups[next].groupKey);
  }

  String? _formatCoords(({double lat, double lon})? coords) {
    if (coords == null) {
      return null;
    }
    final latDir = coords.lat >= 0 ? 'N' : 'S';
    final lonDir = coords.lon >= 0 ? 'E' : 'W';
    return '${coords.lat.abs().toStringAsFixed(1)}°$latDir '
        '${coords.lon.abs().toStringAsFixed(1)}°$lonDir';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isDark = skin.isDark;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final useGlassHero = backdropActive && !solidSurface;

    // 样例 polish.css:806-807 + legible.css:143-233 + surface.css:70-84 双态变量：
    // Glass + 壁纸态走半透明磨砂玻璃透出壁纸，Solid 或无壁纸态保持原实底对比度。
    final bg =
        isDark ? DesktopPalette.placesHeroDark : DesktopPalette.placesHeroLight;
    final fg = isDark ? DesktopPalette.onStage : const Color(0xFF111614);
    final fg2 =
        isDark
            ? DesktopPalette.onStage.withValues(alpha: 0.72)
            : const Color(0xFF2E3A34);
    final fg3 =
        isDark
            ? DesktopPalette.onStage.withValues(alpha: 0.55)
            : const Color(0xFF4D5A53);
    final glass =
        solidSurface
            ? (isDark ? DesktopPalette.panelSolidDark : Colors.white)
            : (isDark
                ? DesktopPalette.onStage.withValues(alpha: 0.08)
                : Colors.white.withValues(alpha: 0.74));
    final glass2 =
        solidSurface
            ? (isDark ? DesktopPalette.panelSolidDark : Colors.white)
            : (isDark
                ? DesktopPalette.onStage.withValues(alpha: 0.16)
                : Colors.white.withValues(alpha: 0.94));
    final line =
        isDark
            ? DesktopPalette.onStage.withValues(alpha: 0.12)
            : const Color(0xFF14201A).withValues(alpha: 0.15);
    final line2 =
        isDark
            ? DesktopPalette.onStage.withValues(alpha: 0.28)
            : const Color(0xFF14201A).withValues(alpha: 0.26);
    final chipOn = isDark ? DesktopPalette.onStage : const Color(0xFF141C18);
    final chipOnFg =
        isDark ? DesktopPalette.placesHeroChipInkDark : DesktopPalette.onStage;

    final rawName =
        widget.selectedName.isEmpty
            ? l10n.desktopPhotosLocation
            : widget.selectedName;
    final nameParts = rawName
        .split(RegExp(r'[,，]'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList(growable: false);
    final city = nameParts.isEmpty ? rawName : nameParts.first;
    final region = nameParts.length > 1 ? nameParts.skip(1).join(', ') : '';

    final selectedIndex = math.max(
      0,
      widget.groups.indexWhere((g) => g.groupKey == widget.selectedName),
    );
    final indexLabel =
        '${l10n.photosTabPlaces.toUpperCase()} · '
        '${(selectedIndex + 1).toString().padLeft(2, '0')} / '
        '${widget.groups.length.toString().padLeft(2, '0')}';

    final trip = widget.tripSummary;
    final tripLabel =
        trip == null
            ? null
            : l10n.desktopPhotosTripDays(trip.rangeText, trip.days);
    final coordsText = _formatCoords(widget.resolvedCoords);
    final subItems = <String>[
      if (region.isNotEmpty) region,
      l10n.desktopPhotosPlaceCount(widget.displayCount),
      if (tripLabel != null) tripLabel,
      if (coordsText != null) coordsText,
    ];

    final coverUrl = widget.selectedGroup.photos.firstOrNull?.coverUrl;
    final trimmedQuery = _query.trim().toLowerCase();
    final filteredGroups =
        trimmedQuery.isEmpty
            ? widget.groups
            : widget.groups
                .where((g) => g.groupKey.toLowerCase().contains(trimmedQuery))
                .toList(growable: false);

    final radius = BorderRadius.circular(DesktopMetrics.radiusHero);

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final globeWidth = (constraints.maxWidth * 0.45).clamp(320.0, 560.0);
        final globeHeight = wide ? 470.0 : 350.0;

        final copyColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            DesktopRise(
              key: ValueKey('pl-eyebrow-${widget.selectedName}'),
              child: Text(
                indexLabel,
                style: DesktopType.eyebrow(
                  isDark ? DesktopPalette.onStage.withValues(alpha: 0.70) : fg3,
                ),
              ),
            ),
            const SizedBox(height: 8),
            DesktopRise(
              key: ValueKey('pl-title-${widget.selectedName}'),
              delay: const Duration(milliseconds: 60),
              child: Text(
                city,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: DesktopType.placesHeroTitle(fg, constraints.maxWidth),
              ),
            ),
            const SizedBox(height: 10),
            DesktopRise(
              key: ValueKey('pl-sub-${widget.selectedName}'),
              delay: const Duration(milliseconds: 110),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (var i = 0; i < subItems.length; i++) ...[
                    if (i > 0)
                      Container(
                        width: 3,
                        height: 3,
                        decoration: BoxDecoration(
                          color: fg2.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                        ),
                      ),
                    Text(subItems[i], style: DesktopType.body(fg2)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PlacesStepButton(
                  icon: DesktopIcons.left,
                  tooltip: l10n.desktopPhotosPrevious,
                  fg: fg,
                  glass: glass,
                  glass2: glass2,
                  line: line,
                  onTap: widget.groups.length > 1 ? () => _step(-1) : null,
                ),
                const SizedBox(width: 8),
                _PlacesStepButton(
                  icon: DesktopIcons.chevron,
                  tooltip: l10n.desktopPhotosNext,
                  fg: fg,
                  glass: glass,
                  glass2: glass2,
                  line: line,
                  onTap: widget.groups.length > 1 ? () => _step(1) : null,
                ),
              ],
            ),
            const SizedBox(height: 20),
            AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.soft),
              curve: DesktopMotion.ease,
              width: wide ? (_searchFocused ? 280 : 196) : double.infinity,
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: _searchFocused ? glass2 : glass,
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
                border: Border.all(color: _searchFocused ? line2 : line),
              ),
              child: Row(
                children: [
                  Icon(DesktopIcons.search, size: 13, color: fg3),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      style: DesktopType.dense(fg),
                      cursorColor: skin.accent,
                      textAlignVertical: TextAlignVertical.center,
                      // 显式关闭全局 InputDecorationTheme 的 filled/hover/border，
                      // 避免在胶囊搜索框内再套出一层灰底圆角输入框。
                      decoration: InputDecoration(
                        isCollapsed: true,
                        isDense: true,
                        constraints: const BoxConstraints(),
                        filled: false,
                        fillColor: Colors.transparent,
                        hoverColor: Colors.transparent,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        hintText: l10n.desktopPhotosSearchPlaces,
                        hintStyle: DesktopType.dense(fg3),
                      ),
                      onChanged: (value) => setState(() => _query = value),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        child: Icon(DesktopIcons.close, size: 13, color: fg3),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (filteredGroups.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  l10n.desktopPhotosNoMatchingPlaces,
                  style: DesktopType.caption(fg3),
                ),
              )
            else
              // 样例 polish.css:789：地点胶囊横向滚动带左右渐隐边缘遮罩。
              SizedBox(
                height: 38,
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback:
                      (bounds) => LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: const [
                          Colors.transparent,
                          Colors.black,
                          Colors.black,
                          Colors.transparent,
                        ],
                        stops: [
                          0.0,
                          (16 / math.max(100, bounds.width)).clamp(0.02, 0.12),
                          (1 - 24 / math.max(100, bounds.width)).clamp(
                            0.85,
                            0.98,
                          ),
                          1.0,
                        ],
                      ).createShader(bounds),
                  child: SingleChildScrollView(
                    controller: _chipsScroll,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(left: 12, right: 24),
                    child: Row(
                      children: [
                        for (var i = 0; i < filteredGroups.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          _PlacesChip(
                            key: _chipKeys.putIfAbsent(
                              filteredGroups[i].groupKey,
                              GlobalKey.new,
                            ),
                            group: filteredGroups[i],
                            selected:
                                filteredGroups[i].groupKey ==
                                widget.selectedName,
                            fg2: fg2,
                            glass: glass,
                            glass2: glass2,
                            line: line,
                            chipOn: chipOn,
                            chipOnFg: chipOnFg,
                            onTap:
                                () =>
                                    widget.onSelect(filteredGroups[i].groupKey),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );

        final globeWidget = TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: 1.0),
          duration: DesktopMotion.of(context, DesktopMotion.slow),
          curve: DesktopMotion.ease,
          builder: (context, t, child) {
            final scale = 0.94 + 0.06 * t;
            final angle = -0.07 * (1.0 - t);
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              alwaysIncludeSemantics: true,
              child: Transform.rotate(
                angle: angle,
                child: Transform.scale(scale: scale, child: child),
              ),
            );
          },
          child: SizedBox(
            width: wide ? globeWidth : double.infinity,
            height: globeHeight,
            child: Center(
              child: DesktopPlacesGlobe(
                places: widget.places,
                selected: widget.selectedName,
                routeOrder: widget.routeOrder,
                autoRotateByDefault: true,
                heroTheme: true,
                onSelect: widget.onSelect,
              ),
            ),
          ),
        );

        final heroCard = Container(
          constraints: BoxConstraints(minHeight: wide ? 520 : 0),
          // 沉浸 Hero 卡不把 border 放在外层 decoration（Flutter 会给 child 内缩 1px，
          // 导致背景与暗纱遮罩露出一圈高亮细边）；Glass + 壁纸态改用半透明渐变底透出壁纸，
          // 边框放在 foregroundDecoration 叠轻描边避免收缩内部画布。
          decoration: BoxDecoration(
            color: useGlassHero ? null : bg,
            gradient:
                useGlassHero
                    ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors:
                          isDark
                              ? [
                                const Color(0xFF12181E).withValues(alpha: 0.28),
                                bg.withValues(alpha: 0.16),
                              ]
                              : [
                                Colors.white.withValues(alpha: 0.26),
                                bg.withValues(alpha: 0.14),
                              ],
                    )
                    : null,
          ),
          foregroundDecoration:
              useGlassHero
                  ? BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(
                      color: Colors.white.withValues(
                        alpha: isDark ? 0.14 : 0.42,
                      ),
                    ),
                  )
                  : isDark
                  ? null
                  : BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(
                      color: skin.line.withValues(alpha: 0.65),
                    ),
                  ),
          child: DesktopSurfaceContext(
            onCardSurface: true,
            child: Stack(
              children: [
                if (coverUrl != null && coverUrl.isNotEmpty)
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: ExcludeSemantics(
                        child: AnimatedSwitcher(
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.slow,
                          ),
                          layoutBuilder:
                              (currentChild, previousChildren) => Stack(
                                fit: StackFit.expand,
                                children: [
                                  ...previousChildren,
                                  if (currentChild != null) currentChild,
                                ],
                              ),
                          child: SizedBox.expand(
                            key: ValueKey('pl-bg-$coverUrl'),
                            child: Opacity(
                              opacity:
                                  useGlassHero
                                      ? (isDark ? 0.22 : 0.18)
                                      : (isDark ? 0.55 : 0.45),
                              alwaysIncludeSemantics: true,
                              child: Transform.scale(
                                scale: 1.12,
                                child: ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX:
                                        useGlassHero ? 8 : (isDark ? 24 : 16),
                                    sigmaY:
                                        useGlassHero ? 8 : (isDark ? 24 : 16),
                                    tileMode: TileMode.clamp,
                                  ),
                                  child: DesktopImage(
                                    url: coverUrl,
                                    fit: BoxFit.cover,
                                    cacheWidth: 256,
                                    fallbackIcon: DesktopIcons.image,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0.56, 0.0),
                          radius: 0.95,
                          colors: [
                            bg.withValues(alpha: 0.0),
                            bg.withValues(alpha: useGlassHero ? 0.18 : 0.58),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            bg.withValues(
                              alpha:
                                  useGlassHero
                                      ? (isDark ? 0.36 : 0.44)
                                      : (isDark ? 0.62 : 0.90),
                            ),
                            bg.withValues(
                              alpha:
                                  useGlassHero
                                      ? (isDark ? 0.0 : 0.06)
                                      : (isDark ? 0.0 : 0.35),
                            ),
                          ],
                          stops: const [0.0, 0.68],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 36 : 20,
                    vertical: wide ? 26 : 20,
                  ),
                  child:
                      wide
                          ? Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(child: copyColumn),
                              const SizedBox(width: 12),
                              globeWidget,
                            ],
                          )
                          : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              globeWidget,
                              const SizedBox(height: 12),
                              copyColumn,
                            ],
                          ),
                ),
              ],
            ),
          ),
        );

        return DesktopOutsetShadow(
          borderRadius: radius,
          shadows: isDark ? const <BoxShadow>[] : skin.shadow,
          child:
              useGlassHero
                  ? DesktopGlassSurface(
                    borderRadius: radius,
                    blur: 10,
                    saturation: isDark ? 1.20 : 1.18,
                    child: heroCard,
                  )
                  : ClipRRect(borderRadius: radius, child: heroCard),
        );
      },
    );
  }
}

class _PlacesStepButton extends StatelessWidget {
  const _PlacesStepButton({
    required this.icon,
    required this.tooltip,
    required this.fg,
    required this.glass,
    required this.glass2,
    required this.line,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color fg;
  final Color glass;
  final Color glass2;
  final Color line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return DesktopHover(
      builder: (context, hovered) {
        return Tooltip(
          message: tooltip,
          child: MouseRegion(
            cursor:
                enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
            child: GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: AnimatedScale(
                scale: enabled && hovered ? 1.08 : 1.0,
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                curve: DesktopMotion.ease,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: enabled && hovered ? glass2 : glass,
                    border: Border.all(color: line),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: 18,
                    color: enabled ? fg : fg.withValues(alpha: 0.35),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlacesChip extends StatelessWidget {
  const _PlacesChip({
    required this.group,
    required this.selected,
    required this.fg2,
    required this.glass,
    required this.glass2,
    required this.line,
    required this.chipOn,
    required this.chipOnFg,
    required this.onTap,
    super.key,
  });

  final PhotoGroup group;
  final bool selected;
  final Color fg2;
  final Color glass;
  final Color glass2;
  final Color line;
  final Color chipOn;
  final Color chipOnFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label =
        group.groupKey.isEmpty
            ? l10n.desktopPhotosLocation
            : group.groupKey.split(RegExp(r'[,，]')).first.trim();
    final coverUrl = group.photos.firstOrNull?.coverUrl;
    return DesktopHover(
      builder: (context, hovered) {
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              curve: DesktopMotion.ease,
              transform:
                  hovered && !selected
                      ? Matrix4.translationValues(0, -1, 0)
                      : Matrix4.identity(),
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
              decoration: BoxDecoration(
                color:
                    selected
                        ? chipOn
                        : hovered
                        ? glass2
                        : glass,
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
                border: Border.all(color: selected ? chipOn : line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipOval(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: DesktopImage(
                        url: coverUrl,
                        cacheWidth: 96,
                        fallbackIcon: DesktopIcons.pin,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: DesktopType.dense(selected ? chipOnFg : fg2),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${group.photoCount}',
                    style: DesktopType.caption(
                      (selected ? chipOnFg : fg2).withValues(alpha: 0.60),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
