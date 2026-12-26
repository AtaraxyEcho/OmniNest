part of 'portal_mobile_shell.dart';

/// Spatial Home：个人数字空间的进入面。
///
/// 首页串联时间与环境状态、焦点内容、常用空间入口及各媒体的近期内容，
/// 让原型中的分区继续可见，同时避免回到统计仪表盘式堆卡。
/// 舞台限宽与列数按 600/720/980 三档切换，见 [PortalMobileTier]。
class _HostedPortalContent extends ConsumerStatefulWidget {
  const _HostedPortalContent({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  ConsumerState<_HostedPortalContent> createState() =>
      _HostedPortalContentState();
}

class _HostedPortalContentState extends ConsumerState<_HostedPortalContent> {
  final GlobalKey _stageKey = GlobalKey();
  final GlobalKey _heroClockKey = GlobalKey();
  final GlobalKey _weatherLineKey = GlobalKey();
  Timer? _ticker;
  DateTime _now = DateTime.now();
  bool _compactSent = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncCompactHeader({
    required bool shortLandscape,
    required double safeTop,
  }) {
    var nextCompact = false;
    if (!shortLandscape) {
      // 对齐原型 App.tsx:454-457：优先以 `.weather-line`（缺省回退 `.hero-time`）底缘
      // 滚到距顶部 `< 92 + safeTop` 触发左上角无框日期/天气标头淡入。
      final anchorRender =
          _weatherLineKey.currentContext?.findRenderObject() ??
          _heroClockKey.currentContext?.findRenderObject();
      final stageRender = _stageKey.currentContext?.findRenderObject();
      if (anchorRender is RenderBox &&
          stageRender is RenderBox &&
          anchorRender.attached &&
          stageRender.attached) {
        final anchorBottom =
            anchorRender
                .localToGlobal(
                  Offset(0, anchorRender.size.height),
                  ancestor: stageRender,
                )
                .dy;
        final threshold = 92.0 + math.max(0.0, safeTop - 20.0);
        nextCompact = anchorBottom < threshold;
      }
    }
    if (nextCompact == _compactSent) {
      return;
    }
    _compactSent = nextCompact;
    MobileHomeCompactHeaderNotification(compact: nextCompact).dispatch(context);
  }

  @override
  Widget build(BuildContext context) {
    // 平板 v2 72px 侧轨壳层内直接呈现 "Home 开窗" 全屏舞台（无顶栏 + 合一卡 + 发丝线统计条）。
    if (MobileShellScope.isTabletEmbedded(context)) {
      return MobileEnvironmentScope(
        child: _TabletV2Home(now: _now, onRefresh: widget.onRefresh),
      );
    }
    final shellInsets = MobileShellScope.overlayInsetsOf(context);
    final safeTop = MediaQuery.paddingOf(context).top;

    // 浅色版型按 `light.css` 统一落白纸卡片与深墨色字（仅写真瓦片维持暗覆层白字）。
    return MobileEnvironmentScope(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = constraints.maxHeight;
          // 原型媒体查询基于完整视口宽度判定，而非扣除侧边导轨后的剩余宽度。
          final tier = PortalMobileTier.resolveWidth(
            MediaQuery.sizeOf(context).width,
          );
          final shortLandscape =
              viewport <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
              constraints.maxWidth > viewport;
          final twoColumn = tier.twoColumnHome && !shortLandscape;
          final spacious = viewport > 640;
          final bottomInset = math.max(24.0, shellInsets.bottom + 24.0);
          final topInset =
              shellInsets.top > 0
                  ? (shortLandscape
                      ? shellInsets.top + 4.0
                      : MobileContentTopFade.scrollTopPadding(
                        context,
                        isHome: true,
                      ))
                  : 0.0;
          final headerTop =
              shellInsets.top > 0 || shortLandscape
                  ? 0.0
                  : (viewport * 0.05).clamp(20.0, 48.0);
          final horizontal = tier.homeHorizontalPadding;

          final header = _SpatialEnvironmentHeader(
            now: _now,
            heroClockKey: _heroClockKey,
            weatherLineKey: _weatherLineKey,
            topPadding: headerTop,
            leftAligned: twoColumn,
            hideGreeting: shortLandscape,
            heroMaxFontSize: shortLandscape ? 80.0 : tier.heroTimeMaxFontSize,
          );
          final focus = const _SpatialFocusCard();
          // 样例矮横屏左列放 4 列快捷入口，右列仅放续播/在听/近期相册/文件/动态（隐藏焦点卡与快捷行）。
          final lowerFeedSections = <Widget>[
            const _SpatialContinueSections(),
            const SizedBox(height: MobileLayoutTokens.sectionGap),
            const _SpatialListeningSection(),
            const SizedBox(height: MobileLayoutTokens.sectionGap),
            const _SpatialRecentPhotosSection(),
            const SizedBox(height: MobileLayoutTokens.sectionGap),
            const _SpatialRecentFilesSection(),
            const SizedBox(height: MobileLayoutTokens.sectionGap),
            const _SpatialActivitySection(),
          ];
          final lowerCore = <Widget>[
            const _SpatialShortcutGrid(),
            const SizedBox(height: MobileLayoutTokens.sectionGap),
            ...lowerFeedSections,
          ];
          final lower = <Widget>[
            ...lowerCore,
            const SizedBox(height: MobileLayoutTokens.sectionGap),
            _SpatialQuickLine(tier: tier),
          ];

          if (shortLandscape) {
            // 严格对齐 foundation.css:199-230 手机横屏独立双栏 Home：
            // 左栏（5fr）固定垂直居中显示大时钟/天气与 4 列快捷入口；
            // 右栏（6fr）独立滚动直通底边，上下留羽化遮罩并平滑滑过悬浮迷你播放器下方。
            final rightPad = math.max(
              16.0,
              MediaQuery.paddingOf(context).right,
            );
            final topPad = math.max(14.0, safeTop);
            final bottomPad = math.max(
              10.0,
              MediaQuery.paddingOf(context).bottom,
            );
            final rightPaneScroll = RefreshIndicator(
              color: context.env.accent,
              onRefresh: widget.onRefresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.only(
                      top: 56.0,
                      bottom: math.max(bottomInset, 74.0),
                    ),
                    sliver: SliverList.list(children: lowerFeedSections),
                  ),
                ],
              ),
            );
            final fadedRightPane = ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) {
                final h = bounds.height;
                if (h <= 0) {
                  return const LinearGradient(
                    colors: [Colors.black, Colors.black],
                  ).createShader(bounds);
                }
                final topEnd = (44.0 / h).clamp(0.02, 0.25);
                final bottomStart = (1.0 - 56.0 / h).clamp(topEnd + 0.1, 0.96);
                return LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: <double>[0.0, topEnd, bottomStart, 1.0],
                  colors: const <Color>[
                    Colors.transparent,
                    Colors.black,
                    Colors.black,
                    Colors.transparent,
                  ],
                ).createShader(bounds);
              },
              child: rightPaneScroll,
            );
            return KeyedSubtree(
              key: _stageKey,
              child: Padding(
                padding: EdgeInsets.fromLTRB(18, topPad, rightPad, bottomPad),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Center(
                        child: SingleChildScrollView(
                          physics: const ClampingScrollPhysics(),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              header,
                              const SizedBox(height: 16),
                              const _SpatialShortcutGrid(
                                compactLandscape: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(flex: 6, child: fadedRightPane),
                  ],
                ),
              ),
            );
          }

          final stageContentMinHeight = math.max(
            0.0,
            viewport - topInset - bottomInset,
          );
          final Widget scroll = CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              if (topInset > 0)
                SliverToBoxAdapter(child: SizedBox(height: topInset)),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  horizontal,
                  0,
                  horizontal,
                  bottomInset,
                ),
                sliver: SliverToBoxAdapter(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: stageContentMinHeight,
                    ),
                    child:
                        twoColumn
                            // 原型 ≥980：`.home-stage` 为 `1fr auto` 纵向两区，上排 1.1fr/.9fr，下行贴底。
                            ? Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 24),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(flex: 11, child: header),
                                      const SizedBox(width: 30),
                                      Expanded(flex: 9, child: focus),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const SizedBox(height: 36),
                                    ...lower,
                                  ],
                                ),
                              ],
                            )
                            : Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              // 必须是 stretch：start 会让时间块按"大时钟墨迹宽度"
                              // 收缩成自身尺寸再贴左，内部的 center 对齐只是在那条
                              // 窄带上居中，整块读起来仍是居左。
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                header,
                                // 原型 `.home-focus { margin-top: auto }`：窄屏高视口将焦点卡与最近条沉向底部。
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SizedBox(height: spacious ? 24 : 12),
                                    focus,
                                    SizedBox(height: spacious ? 36 : 24),
                                    ...lower,
                                  ],
                                ),
                              ],
                            ),
                  ),
                ),
              ),
            ],
          );

          final stageMaxWidth = tier.stageMaxWidth;
          final constrainedScroll =
              stageMaxWidth == null
                  ? scroll
                  : Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: stageMaxWidth),
                      child: scroll,
                    ),
                  );

          final maskedScroll = MobileContentTopFade(
            isHome: true,
            enabled: shellInsets.top > 0 && !shortLandscape,
            child: constrainedScroll,
          );

          // 对齐原型 foundation.css:319：平板与手机端均不显示底部 environment-note。
          final body = RefreshIndicator(
            color: context.env.accent,
            onRefresh: widget.onRefresh,
            child: maskedScroll,
          );

          return KeyedSubtree(
            key: _stageKey,
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.metrics.axis == Axis.vertical) {
                  _syncCompactHeader(
                    shortLandscape: shortLandscape,
                    safeTop: safeTop,
                  );
                }
                return false;
              },
              child: body,
            ),
          );
        },
      ),
    );
  }
}

/// 环境头部：星期·日期、大时钟与天气，直接呈现在壁纸环境上。
///
/// 水平内衬由宿主 [SliverPadding] 统一给出，头部只保留顶部留白；
/// 双栏档按原型 `.time-block{text-align:left}` 左对齐。
class _SpatialEnvironmentHeader extends ConsumerWidget {
  const _SpatialEnvironmentHeader({
    required this.now,
    required this.heroClockKey,
    required this.weatherLineKey,
    required this.topPadding,
    required this.leftAligned,
    required this.heroMaxFontSize,
    this.hideGreeting = false,
  });

  final DateTime now;
  final GlobalKey heroClockKey;
  final GlobalKey weatherLineKey;

  /// 顶部内边距（样例 5vh 折算，由宿主按视口高度计算）。
  final double topPadding;

  /// 是否左对齐（≥980 双栏档）。
  final bool leftAligned;

  /// 大时钟字号上限（样例 108，≥980 档 130）。
  final double heroMaxFontSize;

  /// 手机矮横屏隐藏问候副题以压缩纵向高度（对齐 `foundation.css:213`）。
  final bool hideGreeting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weather = ref.watch(realtimeWeatherProvider);
    final fahrenheit = ref.watch(
      desktopAppearanceProvider.select((value) => value.weatherFahrenheit),
    );
    final localizations = MaterialLocalizations.of(context);
    // 原型眉标取 `toLocaleDateString(undefined, {weekday:'long', month:'long',
    // day:'numeric'})` 再整体大写，即 locale 原生顺序：zh-CN 为「12月4日星期五」，
    // en-US 为「Friday, December 4」。此前拼接成「星期 · 短日期」是误判。
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final monthDay = DateFormat.MMMMd(localeTag).format(now);
    final weekday = DateFormat.EEEE(localeTag).format(now);
    final eyebrow =
        localeTag.startsWith('zh')
            ? '$monthDay$weekday'
            : '$weekday, $monthDay';
    final timeOfDay = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(now),
      alwaysUse24HourFormat: true,
    );
    final l10n = AppLocalizations.of(context);
    final greeting = _greeting(l10n);
    final env = context.env;
    final backdropVisual = BackdropVisualScope.of(context);
    final heroEyebrowColor = backdropVisual.floatingEyebrowInk(
      env,
      topZone: true,
    );
    final heroGreetingColor = backdropVisual.floatingWhite70(
      env,
      topZone: true,
    );
    final heroClockColor = backdropVisual.floatingInk(env, topZone: true);
    final heroWeatherColor = backdropVisual.floatingWhite78(env, topZone: true);
    final heroDotColor = backdropVisual.floatingWhite52(env, topZone: true);
    final heroShadows = backdropVisual.floatingShadows(env, topZone: true);
    final clockShadows =
        backdropVisual.floatingShadows(env, topZone: true, strong: true) ??
        (env.brightness == Brightness.light && !backdropVisual.active
            ? null
            : <Shadow>[Shadow(color: env.heroGlow, blurRadius: 18)]);
    // 居中层里只有时钟会被 LayoutBuilder 拿到拉满宽的盒子（眉标与天气条是自己
    // 收缩宽度的），所以光靠 Column 的 crossAxisAlignment 不足以让它居中：
    // 盒子里的墨迹还要显式对齐。双栏档反过来贴着左侧栏。
    final inlineAlignment = leftAligned ? TextAlign.start : TextAlign.center;
    return Padding(
      padding: EdgeInsets.only(top: topPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            leftAligned ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Text(
            eyebrow.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: inlineAlignment,
            style: TextStyle(
              color: heroEyebrowColor,
              fontSize: AppTypography.labelMicro,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.65,
              height: 1.45,
              shadows: heroShadows,
            ),
          ),
          const SizedBox(height: 2),
          if (!hideGreeting) ...[
            // 样例 `.home-greet`：13px、tint 72% 的问候语，夹在日期眉标与大时钟之间。
            Text(
              greeting,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: inlineAlignment,
              style: TextStyle(
                color: heroGreetingColor,
                fontSize: AppTypography.bodyMedium,
                height: 1.3,
                shadows: heroShadows,
              ),
            ),
            const SizedBox(height: 2),
          ],
          LayoutBuilder(
            key: heroClockKey,
            builder: (context, constraints) {
              final scale =
                  hideGreeting
                      ? (constraints.maxWidth * 0.22).clamp(
                        56.0,
                        heroMaxFontSize,
                      )
                      : (constraints.maxWidth * 0.24).clamp(
                        72.0,
                        heroMaxFontSize,
                      );
              // 衬线大时钟是氛围元素，字号已由视口宽度推导（原型
              // clamp(72,24vw,108)）；再叠加无障碍字号会在 1.6x 下把
              // 时间块撑到视口外，故此处不随 textScaler 二次放大。
              return MediaQuery.withNoTextScaling(
                child: Text(
                  timeOfDay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: inlineAlignment,
                  style: TextStyle(
                    color: heroClockColor,
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: scale,
                    height: 1.0,
                    letterSpacing: -4,
                    shadows: clockShadows,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 5),
          KeyedSubtree(
            key: weatherLineKey,
            child: weather.when(
              data: (value) {
                // 原型 `weather-line` 在无天气数据时仍显示「太阳图标 + `--` + 分隔点 +
                // Reading the sky…」，点击打开天气详情；不静默消失也不改跳设置。
                if (value.updateTime.isEmpty) {
                  final l10n = AppLocalizations.of(context);
                  return _WeatherLinePill(
                    key: const ValueKey<String>('portal-weather-setup-pill'),
                    onTap:
                        () => showWeatherDetailSheet(context, weather: value),
                    semanticLabel: l10n.desktopWeatherReading,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OmniIcon(
                          icon: OmniIcons.sun,
                          size: 19,
                          color: heroWeatherColor,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          '--',
                          style: TextStyle(
                            color: heroWeatherColor,
                            fontSize: AppTypography.bodyMedium,
                            shadows: heroShadows,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Container(
                          width: 3,
                          height: 3,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: heroDotColor,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            l10n.desktopWeatherReading,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: heroWeatherColor,
                              fontSize: AppTypography.bodyMedium,
                              shadows: heroShadows,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        OmniIcon(
                          icon: OmniIcons.chevron,
                          size: 15,
                          color: heroWeatherColor,
                        ),
                      ],
                    ),
                  );
                }
                final location =
                    value.locationName.isNotEmpty
                        ? ' · ${value.locationName}'
                        : '';
                return _WeatherLinePill(
                  onTap: () => showWeatherDetailSheet(context, weather: value),
                  semanticLabel:
                      AppLocalizations.of(context).portalWeatherTitle,
                  // 样例 `.weather-line` 是 `justify-content:center` 的内容组：
                  // 图标、温度、天况与箭头作为一个整体居中，只有文本在超出时截断。
                  // Row 里放 Flexible 会让整行摊满可用宽度（有可伸缩子项时
                  // mainAxisSize.min 不生效），所以改用带预算的 ConstrainedBox，
                  // 让行按内容收缩后由外层 Column 居中。
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const fixedChrome = 102.0;
                      final textBudget = (constraints.maxWidth - fixedChrome)
                          .clamp(60.0, double.infinity);
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OmniIcon(
                            icon: OmniIcons.weatherFor(
                              int.tryParse(value.icon) ?? -1,
                            ),
                            size: 19,
                            color: heroWeatherColor,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            '${formatWeatherTempValue(value.temp, fahrenheit: fahrenheit)}°',
                            style: TextStyle(
                              color: heroWeatherColor,
                              fontSize: AppTypography.bodyMedium,
                              fontWeight: FontWeight.w400,
                              shadows: heroShadows,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            width: 3,
                            height: 3,
                            decoration: BoxDecoration(
                              color: heroDotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: textBudget),
                            child: Text(
                              '${value.text}$location',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: heroWeatherColor,
                                fontSize: AppTypography.bodyMedium,
                                shadows: heroShadows,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          // 箭头随 `.weather-line` 的字色继承（.88），圆点另有 .70。
                          OmniIcon(
                            icon: OmniIcons.chevron,
                            size: 15,
                            color: heroWeatherColor,
                          ),
                        ],
                      );
                    },
                  ),
                );
              },
              loading: () => const MobileSkeletonBlock(width: 168, height: 16),
              error:
                  (_, _) => MobilePressable(
                    semanticLabel: AppLocalizations.of(context).coreRetry,
                    onTap:
                        () => unawaited(
                          ref
                              .read(portalDashboardActionsProvider)
                              .retry(PortalDashboardSection.weather),
                        ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OmniIcon(
                          icon: OmniIcons.cloud,
                          size: 18,
                          color: heroWeatherColor,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          AppLocalizations.of(
                            context,
                          ).portalWeatherDisconnected,
                          style: TextStyle(
                            color: heroWeatherColor,
                            fontSize: AppTypography.bodyMedium,
                            shadows: heroShadows,
                          ),
                        ),
                      ],
                    ),
                  ),
            ),
          ),
        ],
      ),
    );
  }

  /// 样例 `greet`：凌晨「Still up」，其余按 12/18 点切三档。
  String _greeting(AppLocalizations l10n) {
    final hour = now.hour;
    if (hour < 5) {
      return l10n.desktopGreetingNight;
    }
    if (hour < 12) {
      return l10n.portalMobileGreetingMorning;
    }
    if (hour < 18) {
      return l10n.portalMobileGreetingAfternoon;
    }
    return l10n.portalMobileGreetingEvening;
  }
}

/// 焦点续接卡：样例 `.home-focus` 恒为当前播放曲目（`player.track`），
/// 眉标按一天中的时段措辞（CONTINUE YOUR EVENING）。
///
/// 没有在播曲目时回落到精选曲目；仍无则给音乐起步卡。样例从不用书籍或影视
/// 顶替这张卡——那两路内容由下方 Continue 轨承载。
class _SpatialFocusCard extends ConsumerWidget {
  const _SpatialFocusCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final music = ref.watch(portalMusicSnapshotProvider).asData?.value;

    final activeTrack = music?.activeTrack;

    Widget card;

    if (activeTrack != null) {
      card = _ActiveMusicFocusCard(
        title: activeTrack.title,
        artistName: activeTrack.artistName,
        albumTitle: activeTrack.albumTitle,
        durationSeconds: activeTrack.durationSeconds,
        imageUrl: activeTrack.listCoverUrl ?? activeTrack.coverUrl,
        isPlaying: music?.isPlaying == true,
        contextLine:
            music?.isPlaying == true
                ? (activeTrack.albumTitle.isNotEmpty
                    ? l10n.spatialPlayingFrom(activeTrack.albumTitle)
                    : l10n.spatialNowPlaying)
                : (activeTrack.albumTitle.isNotEmpty
                    ? '${l10n.spatialResume} · ${activeTrack.albumTitle}'
                    : l10n.spatialResume),
        onAction:
            () => unawaited(
              ref.read(portalMusicActionsProvider).togglePlayback(),
            ),
        onTap: () => context.push('/music/now-playing'),
      );
    } else if (music?.featuredTrack != null) {
      final featured = music!.featuredTrack!;
      card = _SpatialFocusTile(
        contextLine: l10n.spatialNowPlaying,
        title: featured.title,
        subtitle: featured.artistName,
        imageUrl: featured.listCoverUrl ?? featured.coverUrl,
        squareArt: true,
        actionIcon: OmniIcons.play,
        actionLabel: l10n.corePlay,
        onAction:
            () => unawaited(
              ref.read(portalMusicActionsProvider).playTrackById(featured.id),
            ),
        onTap: () => context.push('/music'),
      );
    } else {
      // 空库兜底：焦点栏目常驻（样例恒有 CONTINUE YOUR EVENING + 卡片）。
      card = _SpatialFocusTile(
        contextLine: l10n.spatialStartListening,
        title: l10n.spatialStartTitle,
        subtitle: l10n.spatialStartSubtitle,
        squareArt: true,
        actionIcon: OmniIcons.play,
        actionLabel: l10n.corePlay,
        onTap: () => context.push('/music'),
      );
    }

    final env = context.env;
    final backdropVisual = BackdropVisualScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _dayPartEyebrow(l10n).toUpperCase(),
          style: TextStyle(
            color: backdropVisual.floatingEyebrowInk(env, topZone: true),
            fontSize: AppTypography.labelMicro,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.65,
            height: 1.45,
            shadows: backdropVisual.floatingShadows(env, topZone: true),
          ),
        ),
        const SizedBox(height: 10),
        card,
      ],
    );
  }

  /// 按当前时段切换眉标（早/午/晚），与上方问候语保持一致，避免早午间出现「继续你的夜晚」。
  String _dayPartEyebrow(AppLocalizations l10n) {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) {
      return l10n.spatialFocusMorning;
    }
    if (hour >= 12 && hour < 18) {
      return l10n.spatialFocusAfternoon;
    }
    return l10n.spatialFocusEvening;
  }
}

class _SpatialFocusTile extends StatelessWidget {
  const _SpatialFocusTile({
    required this.contextLine,
    required this.title,
    required this.subtitle,
    required this.actionIcon,
    required this.actionLabel,
    required this.onTap,
    this.imageUrl,
    this.squareArt = false,
    this.onAction,
  });

  /// 标题上方的语境行（如「正在播放 Evening Drift」）。
  final String contextLine;
  final String title;
  final String subtitle;
  final String? imageUrl;

  final bool squareArt;
  final OmniIconsData actionIcon;
  final String actionLabel;
  final VoidCallback onTap;

  /// 圆形主按钮的独立动作；缺省与整卡一致。
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final artFallback = ColoredBox(
      color: context.env.surfaceTint,
      child: Center(
        child: OmniIcon(
          icon: squareArt ? OmniIcons.music : OmniIcons.film,
          size: 24,
          color: context.env.white46,
        ),
      ),
    );
    Widget art;
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      art = PortalMediaThumbnail(
        imageUrl: imageUrl!,
        fit: BoxFit.cover,
        cacheHeight: 176,
        borderRadius: BorderRadius.zero,
        fallback: artFallback,
      );
    } else {
      art = artFallback;
    }
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final backdropVisual = BackdropVisualScope.of(context);
    final crystalLightOnDark = backdropVisual.isLightGlassOverDarkWallpaper(
      env,
      solidSurface: solidSurface,
    );
    final cardInk = backdropVisual.l1CardInk(env, solidSurface: solidSurface);
    final cardMuted = backdropVisual.l1CardMutedInk(
      env,
      solidSurface: solidSurface,
    );
    final innerCard = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 92),
      child: DecoratedBox(
        decoration:
            crystalLightOnDark
                ? backdropVisual.l1CardDecoration(
                  env,
                  solidSurface: solidSurface,
                  borderRadius: BorderRadius.circular(22),
                )
                : BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  color:
                      solidSurface
                          ? (isLight ? env.surfaceGlass : env.sheetSolid)
                          : isLight
                          ? env.surfaceGlass
                          : null,
                  gradient:
                      solidSurface || isLight
                          ? null
                          : LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              env.focusGradientStart,
                              env.focusGradientEnd,
                            ],
                          ),
                  border: Border.all(color: isLight ? env.line07 : env.line15),
                  boxShadow:
                      solidSurface
                          ? null
                          : isLight
                          ? [
                            BoxShadow(
                              color: env.cardGlow,
                              blurRadius: 20,
                              spreadRadius: -14,
                              offset: const Offset(0, 8),
                            ),
                            BoxShadow(
                              color: env.line07,
                              blurRadius: 2,
                              offset: const Offset(0, 1),
                            ),
                          ]
                          : [
                            BoxShadow(
                              color: env.cardGlow,
                              blurRadius: 35,
                              offset: const Offset(0, 14),
                            ),
                          ],
                ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              SizedBox(
                width: squareArt ? 68 : 56,
                height: 68,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: art,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      contextLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: cardMuted,
                        fontSize: AppTypography.labelMicro,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: cardInk,
                        // ignore: font_size_whitelist
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: crystalLightOnDark ? cardMuted : env.white52,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              MobilePressable(
                semanticLabel: actionLabel,
                onTap: onAction ?? onTap,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    // 样例 `.home-space .focus-play` 在摄影面单独给了
                    // #dce9ae / #18382d，与全站主行动钮同用 actionFill 族
                    //（暗态两者与 accent 同值，像素不变）。
                    color: context.env.actionFill,
                    shape: BoxShape.circle,
                    boxShadow:
                        isLight
                            ? [
                              BoxShadow(
                                color: context.env.accent.withValues(
                                  alpha: 0.45,
                                ),
                                blurRadius: 18,
                                spreadRadius: -6,
                                offset: const Offset(0, 8),
                              ),
                            ]
                            : null,
                  ),
                  child: Center(
                    child: OmniIcon(
                      icon: actionIcon,
                      size: 21,
                      color: context.env.actionFillInk,
                      filled: actionIcon == OmniIcons.play,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return MobilePressable(
      semanticLabel: title,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: innerCard,
      ),
    );
  }
}

/// 首页时间块下方的轻量化天气胶囊，点击打开天气详情抽屉。
class _WeatherLinePill extends StatelessWidget {
  const _WeatherLinePill({
    required this.onTap,
    required this.semanticLabel,
    required this.child,
    super.key,
  });

  final VoidCallback onTap;
  final String semanticLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MobilePressable(
      semanticLabel: semanticLabel,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 42),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Center(widthFactor: 1, child: child),
        ),
      ),
    );
  }
}

/// 活跃音乐焦点卡：实时订阅播放进度，在副标题显示 `{艺术家} · 剩余 {m:ss}`。
class _ActiveMusicFocusCard extends ConsumerWidget {
  const _ActiveMusicFocusCard({
    required this.title,
    required this.artistName,
    required this.albumTitle,
    required this.durationSeconds,
    required this.imageUrl,
    required this.isPlaying,
    required this.contextLine,
    required this.onAction,
    required this.onTap,
  });

  final String title;
  final String artistName;
  final String albumTitle;
  final int? durationSeconds;
  final String? imageUrl;
  final bool isPlaying;
  final String contextLine;
  final VoidCallback onAction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final artist = artistName.isEmpty ? albumTitle : artistName;
    final totalSeconds = durationSeconds;
    if (totalSeconds == null || totalSeconds <= 0) {
      return _SpatialFocusTile(
        contextLine: contextLine,
        title: title,
        subtitle: artist,
        imageUrl: imageUrl,
        squareArt: true,
        actionIcon: isPlaying ? OmniIcons.pause : OmniIcons.play,
        actionLabel: isPlaying ? l10n.corePause : l10n.corePlay,
        onAction: onAction,
        onTap: onTap,
      );
    }
    final timeline = ref.watch(portalMusicPlaybackTimelineProvider);
    return StreamBuilder<Duration>(
      initialData: timeline.position,
      stream: timeline.positionStream,
      builder: (context, snapshot) {
        final pos = snapshot.data ?? timeline.position;
        final remaining = math.max(0, totalSeconds - pos.inSeconds);
        final remLabel =
            '${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}';
        final remainingText = l10n.desktopBookRemainingTime(remLabel);
        final subtitle =
            artist.isEmpty ? remainingText : '$artist · $remainingText';
        return _SpatialFocusTile(
          contextLine: contextLine,
          title: title,
          subtitle: subtitle,
          imageUrl: imageUrl,
          squareArt: true,
          actionIcon: isPlaying ? OmniIcons.pause : OmniIcons.play,
          actionLabel: isPlaying ? l10n.corePause : l10n.corePlay,
          onAction: onAction,
          onTap: onTap,
        );
      },
    );
  }
}
