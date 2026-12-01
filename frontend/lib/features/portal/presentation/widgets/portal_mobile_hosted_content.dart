part of 'portal_mobile_shell.dart';

/// Spatial Home：个人数字空间的进入面。
///
/// 首页只承担「进入 OmniNest」：时间与环境状态、一个最重要的续接
/// 内容、少量最近动态与高频动作；不再堆叠仪表盘卡片。
/// 舞台限宽与列数按 600/720/980 三档切换，见 [PortalMobileTier]。
class _HostedPortalContent extends ConsumerWidget {
  const _HostedPortalContent({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 首页在浅态仍是摄影面：样例把 `.home-space` 单独留在照片上
    //（浅字 + 深玻璃卡 + 墨色压暗渐变），媒体库/阅读/文件才换成纸面画布。
    return MobileEnvironmentScope(
      photographic: true,
      child: RefreshIndicator(
        color: context.env.accent,
        onRefresh: onRefresh,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final viewport = constraints.maxHeight;
            final tier = PortalMobileTier.resolveWidth(constraints.maxWidth);
            final spacious = viewport > 640;
            // 样例 home-stage 顶部内边距为 5vh：时钟从视口顶部 5% 处开始，
            // 不再使用固定高度盒子沉底（会在眉标上方堆出大片死空间）。
            final headerTop = (viewport * 0.05).clamp(20.0, 48.0);
            final horizontal = tier.homeHorizontalPadding;
            // 首屏各槽位都在等数时给一条区级线：槽位占位是静态块，若不补
            // 这条线，整屏在首屏没有任何加载反馈（一屏至多一处加载动画，
            // 这里就是那一处）。
            final anySlotLoading =
                ref.watch(realtimeWeatherProvider).isLoading ||
                ref.watch(portalMusicSnapshotProvider).isLoading ||
                ref.watch(portalReaderDashboardProvider).isLoading ||
                ref.watch(portalMovieDashboardProvider).isLoading ||
                ref.watch(portalPhotoDashboardProvider).isLoading ||
                ref.watch(fileRecentEntriesProvider).isLoading;
            final header = _SpatialEnvironmentHeader(
              topPadding: headerTop,
              leftAligned: tier.twoColumnHome,
              heroMaxFontSize: tier.heroTimeMaxFontSize,
            );
            final focus = const _SpatialFocusCard();
            final lower = <Widget>[
              const _SpatialRecentHeading(),
              const SizedBox(height: 12),
              _SpatialRecentStrip(tier: tier),
              const SizedBox(height: 12),
              _SpatialQuickLine(tier: tier),
              const SizedBox(height: 20),
              const _SpatialModuleStats(),
              const SizedBox(height: 20),
              const _SpatialUtilityCards(),
            ];

            final scroll = CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                if (anySlotLoading)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: horizontal),
                      child: const MobileLoadingLine(top: true),
                    ),
                  ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: horizontal),
                  sliver: SliverToBoxAdapter(
                    child:
                        tier.twoColumnHome
                            // 原型 ≥980：`.home-stage` 为 1.1fr/.9fr 双栏，
                            // 时间块左对齐、焦点卡同排右侧。
                            ? Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(flex: 11, child: header),
                                const SizedBox(width: 30),
                                Expanded(flex: 9, child: focus),
                              ],
                            )
                            : Column(
                              // 必须是 stretch：start 会让时间块按"大时钟墨迹宽度"
                              // 收缩成自身尺寸再贴左，内部的 center 对齐只是在那条
                              // 窄带上居中，整块读起来仍是居左。
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                header,
                                // 样例手机档 time-block 与 home-focus 近乎相连
                                //（auto-margin 余量很小），高屏略增。
                                SizedBox(height: spacious ? 24 : 12),
                                focus,
                              ],
                            ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontal,
                    tier.twoColumnHome ? 36 : 0,
                    horizontal,
                    24,
                  ),
                  sliver: SliverList.list(
                    children:
                        tier.twoColumnHome
                            ? lower
                            : <Widget>[
                              SizedBox(height: spacious ? 36 : 24),
                              ...lower,
                            ],
                  ),
                ),
              ],
            );

            final stageMaxWidth = tier.stageMaxWidth;
            if (stageMaxWidth == null) {
              return scroll;
            }
            // 原型 `.app-frame` 限宽：720-979 收 760，≥980 由壳层侧栏轨
            // 约束舞台，本模块沿用基线上限避免内容摊满超宽视口。
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: stageMaxWidth),
                child: scroll,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 环境头部：星期·日期、大时钟与天气，直接呈现在壁纸环境上。
///
/// 水平内衬由宿主 [SliverPadding] 统一给出，头部只保留顶部留白；
/// 双栏档按原型 `.time-block{text-align:left}` 左对齐。
class _SpatialEnvironmentHeader extends ConsumerStatefulWidget {
  const _SpatialEnvironmentHeader({
    required this.topPadding,
    required this.leftAligned,
    required this.heroMaxFontSize,
  });

  /// 顶部内边距（样例 5vh 折算，由宿主按视口高度计算）。
  final double topPadding;

  /// 是否左对齐（≥980 双栏档）。
  final bool leftAligned;

  /// 大时钟字号上限（样例 108，≥980 档 130）。
  final double heroMaxFontSize;

  @override
  ConsumerState<_SpatialEnvironmentHeader> createState() =>
      _SpatialEnvironmentHeaderState();
}

class _SpatialEnvironmentHeaderState
    extends ConsumerState<_SpatialEnvironmentHeader> {
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final weather = ref.watch(realtimeWeatherProvider);
    final fahrenheit = ref.watch(
      desktopAppearanceProvider.select((value) => value.weatherFahrenheit),
    );
    final localizations = MaterialLocalizations.of(context);
    // 原型眉标为「星期 · 短日期」，拉丁文案统一大写。
    // DateFormat 不传 locale 会走 Intl.defaultLocale（未设置即 en_US），
    // 中文界面下眉标就会变成英文星期。
    final eyebrow =
        '${DateFormat('EEEE', Localizations.localeOf(context).toLanguageTag()).format(_now)} · ${localizations.formatShortMonthDay(_now)}';
    final timeOfDay = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(_now),
      alwaysUse24HourFormat: true,
    );
    // 居中层里只有时钟会被 LayoutBuilder 拿到拉满宽的盒子（眉标与天气条是自己
    // 收缩宽度的），所以光靠 Column 的 crossAxisAlignment 不足以让它居中：
    // 盒子里的墨迹还要显式对齐。双栏档反过来贴着左侧栏。
    final inlineAlignment =
        widget.leftAligned ? TextAlign.start : TextAlign.center;
    return Padding(
      padding: EdgeInsets.only(top: widget.topPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            widget.leftAligned
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
        children: [
          Text(
            eyebrow.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: inlineAlignment,
            style: TextStyle(
              color: context.env.eyebrowInk,
              fontSize: AppTypography.labelMicro,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.65,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 2),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = (constraints.maxWidth * 0.24).clamp(
                72.0,
                widget.heroMaxFontSize,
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
                    color: context.env.ink,
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: scale,
                    height: 1.0,
                    letterSpacing: -4,
                    shadows: [
                      Shadow(color: context.env.heroGlow, blurRadius: 18),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          weather.when(
            data: (value) {
              // 后端未配置天气时展示轻引导胶囊，点击直达天气设置而非静默消失。
              if (value.updateTime.isEmpty) {
                final l10n = AppLocalizations.of(context);
                return _WeatherLinePill(
                  key: const ValueKey<String>('portal-weather-setup-pill'),
                  onTap:
                      () => unawaited(context.push('/profile?section=weather')),
                  semanticLabel: l10n.weatherSettingsTitle,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OmniIcon(
                        icon: OmniIcons.cloud,
                        size: 18,
                        color: context.env.white78,
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          l10n.weatherSettingsLocation,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.env.white78,
                            fontSize: AppTypography.bodyMedium,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      OmniIcon(
                        icon: OmniIcons.chevron,
                        size: 15,
                        color: context.env.white78,
                      ),
                    ],
                  ),
                );
              }
              final location =
                  value.locationName.isNotEmpty ? ' ${value.locationName}' : '';
              return _WeatherLinePill(
                onTap: () => showWeatherDetailSheet(context, weather: value),
                semanticLabel: AppLocalizations.of(context).portalWeatherTitle,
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
                          color: context.env.white78,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          '${formatWeatherTempValue(value.temp, fahrenheit: fahrenheit)}°${fahrenheit ? 'F' : ''}',
                          style: TextStyle(
                            color: context.env.white78,
                            fontSize: AppTypography.bodyMedium,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 3,
                          height: 3,
                          decoration: BoxDecoration(
                            color: context.env.white52,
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
                              color: context.env.white78,
                              fontSize: AppTypography.bodyMedium,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        // 箭头随 `.weather-line` 的字色继承（.88），圆点另有 .70。
                        OmniIcon(
                          icon: OmniIcons.chevron,
                          size: 15,
                          color: context.env.white78,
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
                        color: context.env.white78,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        AppLocalizations.of(context).portalWeatherDisconnected,
                        style: TextStyle(
                          color: context.env.white78,
                          fontSize: AppTypography.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
          ),
        ],
      ),
    );
  }
}

/// 焦点续接卡：当前最重要的一个「继续」内容。
///
/// 优先级：正在播放 → 继续阅读 → 继续观看 → 推荐曲目（跳音乐模块）。
/// 眉标按一天中的时段措辞，与原型「CONTINUE YOUR EVENING」同语义。
class _SpatialFocusCard extends ConsumerWidget {
  const _SpatialFocusCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final music = ref.watch(portalMusicSnapshotProvider).asData?.value;
    final reader = ref.watch(portalReaderDashboardProvider).asData?.value;
    final movie = ref.watch(portalMovieDashboardProvider).asData?.value;

    final activeTrack = music?.activeTrack;
    final continueReading = reader?.continueReading.firstOrNull;
    final continueWatching = movie?.continueWatching.firstOrNull;

    Widget? card;
    final isWatchingFocused =
        activeTrack == null &&
        continueReading == null &&
        continueWatching != null;
    final isMusicFocused =
        activeTrack != null ||
        (continueReading == null &&
            continueWatching == null &&
            music?.featuredTrack != null);

    if (activeTrack != null) {
      card = _SpatialFocusTile(
        contextLine:
            activeTrack.albumTitle.isNotEmpty
                ? l10n.spatialPlayingFrom(activeTrack.albumTitle)
                : l10n.spatialNowPlaying,
        title: activeTrack.title,
        subtitle:
            activeTrack.artistName.isEmpty
                ? activeTrack.albumTitle
                : activeTrack.artistName,
        imageUrl: activeTrack.listCoverUrl ?? activeTrack.coverUrl,
        squareArt: true,
        actionIcon: music?.isPlaying == true ? OmniIcons.pause : OmniIcons.play,
        actionLabel: music?.isPlaying == true ? l10n.corePause : l10n.corePlay,
        onAction:
            () => unawaited(
              ref.read(portalMusicActionsProvider).togglePlayback(),
            ),
        onTap: () => context.push('/music/now-playing'),
      );
    } else if (continueReading != null) {
      final fraction = continueReading.progressPercent ?? 0;
      card = _SpatialFocusTile(
        contextLine: l10n.readerSpaceContinueEyebrow,
        title: continueReading.title,
        subtitle:
            fraction > 0
                ? '${continueReading.authorName ?? ''} · ${(fraction * 100).round()}%'
                : (continueReading.authorName ?? ''),
        readerItemId: continueReading.hasCover ? continueReading.id : null,
        actionIcon: OmniIcons.arrow,
        actionLabel: l10n.spatialResume,
        onTap: () => context.push('/reader/items/${continueReading.id}'),
        progress: fraction,
      );
    } else if (continueWatching != null) {
      card = _SpatialFocusTile(
        contextLine: l10n.libraryContinueWatchingTitle,
        title: continueWatching.title,
        subtitle: l10n.spatialFocusWatchingSub(
          continueWatching.progressPercent.round(),
        ),
        imageUrl: continueWatching.posterUrl,
        actionIcon: OmniIcons.play,
        actionLabel: l10n.corePlay,
        onTap: () => context.push(moviePlayRoute(continueWatching.id)),
        progress: continueWatching.progressPercent / 100,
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

    final recentTrack = music?.recentTracks.firstOrNull;
    final secondaryEntries = <_SecondaryResumeEntry>[
      if (continueWatching != null && !isWatchingFocused)
        _SecondaryResumeEntry(
          key: const ValueKey<String>('portal-home-resume-video'),
          icon: OmniIcons.film,
          eyebrow: l10n.libraryContinueWatchingTitle,
          title: continueWatching.title,
          trailing: '${continueWatching.progressPercent.round()}%',
          onTap:
              () =>
                  unawaited(context.push(moviePlayRoute(continueWatching.id))),
        ),
      if (recentTrack != null && !isMusicFocused)
        _SecondaryResumeEntry(
          key: const ValueKey<String>('portal-home-resume-music'),
          icon: OmniIcons.music,
          eyebrow: l10n.spatialNowPlaying,
          title: recentTrack.title,
          trailing: recentTrack.artistName,
          onTap:
              () => unawaited(
                ref
                    .read(portalMusicActionsProvider)
                    .playRecentTrack(recentTrack.id),
              ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _dayPartEyebrow(l10n).toUpperCase(),
          style: TextStyle(
            color: context.env.eyebrowInk,
            fontSize: AppTypography.labelMicro,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.65,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 10),
        card,
        if (secondaryEntries.isNotEmpty) ...[
          const SizedBox(height: 10),
          _SpatialSecondaryResumeRow(entries: secondaryEntries),
        ],
      ],
    );
  }

  String _dayPartEyebrow(AppLocalizations l10n) {
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return l10n.spatialFocusMorning;
    }
    if (hour < 18) {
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
    this.readerItemId,
    this.squareArt = false,
    this.progress,
    this.onAction,
  });

  /// 标题上方的语境行（如「正在播放 Evening Drift」）。
  final String contextLine;
  final String title;
  final String subtitle;
  final String? imageUrl;

  /// 阅读条目封面（需鉴权下载）。
  final String? readerItemId;
  final bool squareArt;
  final OmniIconsData actionIcon;
  final String actionLabel;
  final VoidCallback onTap;

  /// 圆形主按钮的独立动作；缺省与整卡一致。
  final VoidCallback? onAction;

  /// 0-1 的进度；null 不显示。
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final artFallback = ColoredBox(
      color: context.env.surfaceTint,
      child: Center(
        child: OmniIcon(
          icon:
              readerItemId != null
                  ? OmniIcons.book
                  : squareArt
                  ? OmniIcons.music
                  : OmniIcons.film,
          size: 24,
          color: context.env.white46,
        ),
      ),
    );
    Widget art;
    if (readerItemId != null) {
      art = AuthCoverImage(
        itemId: readerItemId!,
        coverUrl: imageUrl,
        fit: BoxFit.cover,
        fallback: artFallback,
      );
    } else if (imageUrl != null && imageUrl!.isNotEmpty) {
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
    return MobilePressable(
      semanticLabel: title,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  context.env.focusGradientStart,
                  context.env.focusGradientEnd,
                ],
              ),
              border: Border.all(color: context.env.line15),
              boxShadow: [
                BoxShadow(
                  color: context.env.cardGlow,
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
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          art,
                          if (progress != null)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: LinearProgressIndicator(
                                value: progress!.clamp(0, 1),
                                minHeight: 3,
                                color: context.env.accentInk,
                                backgroundColor: Colors.black45,
                              ),
                            ),
                        ],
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
                          contextLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.env.inkMuted,
                            fontSize: AppTypography.labelMicro,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.env.ink,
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
                            color: context.env.white52,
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
                        boxShadow: [
                          BoxShadow(
                            color: context.env.actionFill.withValues(
                              alpha: 0.35,
                            ),
                            blurRadius: 14,
                          ),
                        ],
                      ),
                      child: Center(
                        child: OmniIcon(
                          icon: actionIcon,
                          size: 21,
                          color: context.env.actionFillInk,
                        ),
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
