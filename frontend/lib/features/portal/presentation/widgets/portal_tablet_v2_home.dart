part of 'portal_mobile_shell.dart';

/// 平板 Visual System v2 首页（严格对齐 `tablet-v2.css:682-1190` "Home 开窗"）。
///
/// - 首屏 `100dvh` 无顶栏：
///   - 横屏：`1fr : 372px` 底对齐（左列问候含斜体用户名 + 时钟 + 含体感天气；右列合一卡 `tb-home-card`
///     = 上 196px 继续观看剧照 + 下交互式在听控制台；底行 4 列发丝线统计条）；
///   - Solid（无自定义壁纸）：左列呈现 `r=20` 摄影相框窗（内置壁纸 + 底部渐变护底 + 粉彩斜体用户名）；
///   - 竖屏：`tb-home-card` 自动横排为 `1.15fr : 1fr`（左剧照 / 右在听）。
/// - 首屏以下（`tb-home-more`）：仅保留编辑化三轨（继续观看与阅读、晚间聆听、最近照片），
///   去除手机端冗余快捷格与系统动态堆叠。
class _TabletV2Home extends ConsumerWidget {
  const _TabletV2Home({required this.now, required this.onRefresh});

  final DateTime now;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(context, accent: accent);
    final backdropState =
        ref.watch(appBackdropControllerProvider).asData?.value;
    final selectedBackdrop =
        backdropState?.hasActiveBackdrop == true
            ? backdropState?.selectedBackdrop
            : null;
    final customBackdropUrl =
        selectedBackdrop != null && !selectedBackdrop.isBundled
            ? (selectedBackdrop.thumbnailPath?.isNotEmpty == true
                ? selectedBackdrop.thumbnailPath
                : selectedBackdrop.path)
            : null;
    // 对齐原型 tablet-v2.css:1097 [data-surface="solid"]:not(.has-backdrop)：
    // 仅实底模式且未启用自定义壁纸时用 r=20 圆角摄影窗承载内置壁纸；启用自定义壁纸时保持全屏开窗画布。
    final hasCustomBackdrop =
        selectedBackdrop != null && !selectedBackdrop.isBundled;
    final solidPhotoWindow = tb.isSolid && !hasCustomBackdrop;

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportW = MediaQuery.sizeOf(context).width;
        final viewportH = constraints.maxHeight;
        final isPortrait = viewportW < MediaQuery.sizeOf(context).height;
        final safeTop = MediaQuery.paddingOf(context).top;
        final safeBottom = MediaQuery.paddingOf(context).bottom;

        final EdgeInsets heroPadding;
        if (isPortrait) {
          heroPadding = EdgeInsets.fromLTRB(
            32,
            math.max(36.0, safeTop),
            32,
            28,
          );
        } else if (solidPhotoWindow) {
          heroPadding = EdgeInsets.fromLTRB(
            24,
            math.max(24.0, safeTop),
            28,
            30,
          );
        } else {
          heroPadding = EdgeInsets.fromLTRB(
            48,
            math.max(48.0, safeTop),
            48,
            32,
          );
        }

        final EdgeInsets morePadding =
            isPortrait
                ? EdgeInsets.fromLTRB(
                  32,
                  24,
                  32,
                  math.max(48.0, safeBottom + 24),
                )
                : (solidPhotoWindow
                    ? EdgeInsets.fromLTRB(
                      24,
                      20,
                      28,
                      math.max(56.0, safeBottom + 28),
                    )
                    : EdgeInsets.fromLTRB(
                      48,
                      28,
                      48,
                      math.max(56.0, safeBottom + 28),
                    ));

        final leftBlock = _TabletV2HomeLeft(
          now: now,
          tokens: tb,
          solidPhotoWindow: solidPhotoWindow,
          customBackdropUrl: customBackdropUrl,
          isPortrait: isPortrait,
        );
        final homeCard = _TabletV2HomeCard(
          tokens: tb,
          isPortrait: isPortrait,
          stretchWatch: solidPhotoWindow && !isPortrait,
        );
        final statsStrip = _TabletV2HomeStatsStrip(
          tokens: tb,
          solidPhotoWindow: solidPhotoWindow,
        );

        final Widget heroContent;
        if (isPortrait) {
          heroContent = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 竖屏实底摄影窗必须给定明确 360dp 高度，否则 Align 仅包紧文字导致相框高度塌陷。
              if (solidPhotoWindow)
                SizedBox(height: 360.0, child: leftBlock)
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 320.0),
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: leftBlock,
                  ),
                ),
              const SizedBox(height: 24),
              homeCard,
              const SizedBox(height: 24),
              statsStrip,
            ],
          );
        } else {
          final rightCardWidth = (viewportW * 0.33).clamp(360.0, 440.0);
          final mainRow = Row(
            crossAxisAlignment:
                solidPhotoWindow
                    ? CrossAxisAlignment.stretch
                    : CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: solidPhotoWindow ? 24 : 28),
                  child: leftBlock,
                ),
              ),
              SizedBox(width: solidPhotoWindow ? 24 : 40),
              SizedBox(
                width: rightCardWidth,
                child: Padding(
                  padding: EdgeInsets.only(bottom: solidPhotoWindow ? 24 : 28),
                  child: homeCard,
                ),
              ),
            ],
          );
          heroContent = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Expanded(child: mainRow), statsStrip],
          );
        }

        return RefreshIndicator(
          color: tb.progAccent,
          onRefresh: onRefresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child:
                    isPortrait
                        ? ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: math.max(viewportH - 48.0, 560.0),
                          ),
                          child: Padding(
                            padding: heroPadding,
                            child: heroContent,
                          ),
                        )
                        : SizedBox(
                          height: math.max(viewportH - 48.0, 560.0),
                          child: Padding(
                            padding: heroPadding,
                            child: heroContent,
                          ),
                        ),
              ),
              SliverPadding(
                padding: morePadding,
                sliver: SliverList.list(
                  children: const [
                    _SpatialContinueSections(),
                    SizedBox(height: MobileLayoutTokens.sectionGap),
                    _SpatialListeningSection(),
                    SizedBox(height: MobileLayoutTokens.sectionGap),
                    _SpatialRecentPhotosSection(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TabletV2HomeLeft extends ConsumerWidget {
  const _TabletV2HomeLeft({
    required this.now,
    required this.tokens,
    required this.solidPhotoWindow,
    required this.isPortrait,
    this.customBackdropUrl,
  });

  final DateTime now;
  final TabletV2Tokens tokens;
  final bool solidPhotoWindow;
  final bool isPortrait;
  final String? customBackdropUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final weather = ref.watch(realtimeWeatherProvider);
    final fahrenheit = ref.watch(
      desktopAppearanceProvider.select((value) => value.weatherFahrenheit),
    );
    final user = ref.watch(authSessionProvider).value?.user;
    final rawDisplayName = user?.displayName?.trim() ?? '';
    final rawUsername = user?.username.trim() ?? '';
    final displayName =
        rawDisplayName.isNotEmpty ? rawDisplayName : rawUsername;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final monthDay = DateFormat.MMMMd(localeTag).format(now);
    final weekday = DateFormat.EEEE(localeTag).format(now);
    final eyebrow =
        localeTag.startsWith('zh')
            ? '$monthDay$weekday'
            : '$weekday, $monthDay';
    final timeOfDay = MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(now), alwaysUse24HourFormat: true);
    final greetingText = switch (now.hour) {
      < 5 => l10n.desktopGreetingNight,
      < 12 => l10n.portalMobileGreetingMorning,
      < 18 => l10n.portalMobileGreetingAfternoon,
      _ => l10n.portalMobileGreetingEvening,
    };
    final viewportW = MediaQuery.sizeOf(context).width;
    final greetSize = (viewportW * 0.062).clamp(54.0, 76.0);
    final clockSize = (viewportW * 0.048).clamp(46.0, 58.0);

    // Solid 无自定义壁纸时左列铺 20px 圆角摄影窗，窗内恒为白字 + 柔和粉彩斜体用户名。
    final Color ink =
        solidPhotoWindow ? TabletV2Tokens.photoWindowInk : tokens.canvasInk;
    final Color ink2 =
        solidPhotoWindow ? TabletV2Tokens.photoWindowInk2 : tokens.canvasInk2;
    final Color accentName =
        solidPhotoWindow ? tokens.btnAccent : tokens.canvasAccent;
    final List<Shadow>? shadows =
        solidPhotoWindow
            ? const <Shadow>[
              Shadow(
                color: TabletV2Tokens.photoWindowShadow,
                blurRadius: 3,
                offset: Offset(0, 1),
              ),
            ]
            : tokens.canvasShadows;

    final weatherData = weather.asData?.value;
    final hasLiveWeather = weatherData != null && !weatherData.isDegraded;
    final cityLabel = weatherData?.locationName.trim() ?? '';
    final weatherRow = MobilePressable(
      semanticLabel:
          hasLiveWeather ? weatherData.text : l10n.weatherSettingsTitle,
      pressedScale: 0.96,
      onTap: () {
        if (weatherData != null) {
          showWeatherDetailSheet(context, weather: weatherData);
        } else {
          context.push('/profile?section=appearance');
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OmniIcon(
              icon:
                  hasLiveWeather
                      ? OmniIcons.weatherFor(
                        int.tryParse(weatherData.icon) ?? -1,
                      )
                      : OmniIcons.sun,
              size: 16,
              color: ink,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text.rich(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                TextSpan(
                  style: TextStyle(
                    fontSize: AppTypography.bodySmall,
                    color: ink2,
                    shadows: shadows,
                  ),
                  children:
                      hasLiveWeather
                          ? [
                            TextSpan(
                              text:
                                  '${formatWeatherTempValue(weatherData.temp, fahrenheit: fahrenheit)}°',
                              style: TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(text: ' · ${weatherData.text}'),
                            if (cityLabel.isNotEmpty)
                              TextSpan(text: ' · $cityLabel'),
                            TextSpan(
                              text:
                                  ' · ${l10n.weatherSheetFeelsLike(formatWeatherTempValue(weatherData.feelsLike, fahrenheit: fahrenheit))}',
                            ),
                          ]
                          : [
                            TextSpan(
                              text: '--°',
                              style: TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(text: ' · ${l10n.weatherSettingsTitle}'),
                          ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          eyebrow.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppTypography.labelMicro,
            letterSpacing: 1.35,
            fontWeight: FontWeight.w600,
            color: ink2,
            shadows: shadows,
          ),
        ),
        const SizedBox(height: 14),
        Text.rich(
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          TextSpan(
            style: TextStyle(
              fontFamily: AppTypography.serifFamily,
              fontFamilyFallback: AppTypography.serifFamilyFallback,
              fontSize: greetSize,
              height: 0.98,
              letterSpacing: -1.2,
              fontWeight: FontWeight.w400,
              color: ink,
              shadows: shadows,
            ),
            children: [
              TextSpan(
                text:
                    displayName.isNotEmpty
                        ? '$greetingText${localeTag.startsWith('zh') ? '，' : ','}\n'
                        : greetingText,
              ),
              if (displayName.isNotEmpty)
                TextSpan(
                  text:
                      localeTag.startsWith('zh')
                          ? displayName
                          : '$displayName.',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: accentName,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          timeOfDay,
          maxLines: 1,
          style: TextStyle(
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            fontSize: clockSize,
            height: 1.0,
            letterSpacing: -1.0,
            color: ink,
            fontFeatures: const [FontFeature.tabularFigures()],
            shadows: shadows,
          ),
        ),
        const SizedBox(height: 10),
        weatherRow,
      ],
    );

    if (!solidPhotoWindow) {
      return copy;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (customBackdropUrl != null && customBackdropUrl!.isNotEmpty)
            PortalMediaThumbnail(
              imageUrl: customBackdropUrl,
              fit: BoxFit.cover,
              borderRadius: BorderRadius.zero,
              fallback: const BundledWallpaperPoster(),
            )
          else
            const BundledWallpaperPoster(),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.30, 1.0],
                colors: [
                  TabletV2Tokens.photoWindowScrimTop,
                  TabletV2Tokens.photoWindowScrimBottom,
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                isPortrait ? 32 : 40,
                24,
                isPortrait ? 32 : 40,
                isPortrait ? 28 : 36,
              ),
              child: copy,
            ),
          ),
        ],
      ),
    );
  }
}

/// 平板首页右侧合一卡：上 196px 继续观看剧照 + 下交互式在听控制台；竖屏自动切换为 1.15:1 横排双栏。
class _TabletV2HomeCard extends ConsumerWidget {
  const _TabletV2HomeCard({
    required this.tokens,
    required this.isPortrait,
    required this.stretchWatch,
  });

  final TabletV2Tokens tokens;
  final bool isPortrait;
  final bool stretchWatch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final movies = ref.watch(portalMovieDashboardProvider).asData?.value;
    final continueItem = movies?.continueWatching.firstOrNull;
    final recentItem = movies?.recentlyAdded.firstOrNull;
    final watchId = continueItem?.id ?? recentItem?.id;
    final watchTitle =
        continueItem?.title ?? recentItem?.title ?? l10n.moduleMoviesTitle;
    final watchPoster = continueItem?.posterUrl ?? recentItem?.posterUrl;
    final progress =
        continueItem != null
            ? (continueItem.progressPercent / 100.0).clamp(0.0, 1.0)
            : 0.0;
    final watchSubtitle =
        continueItem != null
            ? _continueDetailLabel(
              l10n,
              continueItem.durationSeconds,
              continueItem.positionSeconds,
              continueItem.progressPercent,
            )
            : (recentItem?.year ?? l10n.moduleMoviesTitle);

    final watchTile = MobilePressable(
      semanticLabel: watchTitle,
      pressedScale: 0.99,
      onTap: () {
        if (watchId != null) {
          context.push(
            movieDetailRouteFromIds(
              videoItemId: watchId,
              seriesId: continueItem?.seriesId ?? recentItem?.seriesId,
            ),
          );
        } else {
          context.go('/tablet/movies');
        }
      },
      child: Container(
        height: isPortrait || stretchWatch ? null : 196,
        constraints: BoxConstraints(
          minHeight: isPortrait ? 210 : (stretchWatch ? 200 : 196),
        ),
        color: TabletV2Tokens.watchStillBg,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (watchPoster != null && watchPoster.isNotEmpty)
              Positioned.fill(
                child: PortalMediaThumbnail(
                  imageUrl: watchPoster,
                  fit: BoxFit.cover,
                  cacheWidth: 1024,
                  borderRadius: BorderRadius.zero,
                  fallback: const ColoredBox(
                    color: TabletV2Tokens.watchStillBg,
                  ),
                ),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.25, 1.0],
                  colors: [
                    TabletV2Tokens.watchStillScrimTop,
                    TabletV2Tokens.watchStillScrimBottom,
                  ],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.videoSectionContinueWatching.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppTypography.labelMicro,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w600,
                      color: TabletV2Tokens.watchStillEyebrow,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    watchTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppTypography.serifFamily,
                      fontFamilyFallback: AppTypography.serifFamilyFallback,
                      // ignore: font_size_whitelist
                      fontSize: 32,
                      height: 1.02,
                      color: TabletV2Tokens.photoWindowInk,
                      shadows: [
                        Shadow(
                          color: TabletV2Tokens.photoWindowShadow,
                          blurRadius: 8,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                  if (watchSubtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      watchSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: AppTypography.bodySmall,
                        color: TabletV2Tokens.watchStillSubtitle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (progress > 0)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 3,
                child: ColoredBox(
                  color: TabletV2Tokens.watchStillTrack,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: progress,
                      child: ColoredBox(
                        color: tokens.btnAccent,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    final nowPlaying = TabletHomeNowPlayingSection(
      onOpenNowPlaying: () => context.push('/music/now-playing'),
      onOpenMusic: () => context.go('/tablet/music'),
    );

    // 竖屏合一卡使用 IntrinsicHeight 按字号自适应高度（minHeight 210），避免固定 224 在放大字号下裁剪。
    final cardContent =
        isPortrait
            ? ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 210),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 115, child: watchTile),
                    Expanded(flex: 100, child: Center(child: nowPlaying)),
                  ],
                ),
              ),
            )
            : Column(
              mainAxisSize: stretchWatch ? MainAxisSize.max : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (stretchWatch) Expanded(child: watchTile) else watchTile,
                nowPlaying,
              ],
            );

    final noBlur = tokens.isSolid || LowPerfScope.disablesBlur(context);
    const radius = BorderRadius.all(Radius.circular(20));
    final decorated = Container(
      key: const ValueKey<String>('omninest.tablet.home-card'),
      decoration: tokens.panelDecoration(borderRadius: radius, dense: true),
      child: cardContent,
    );

    return ClipRRect(
      borderRadius: radius,
      child:
          noBlur
              ? decorated
              : MobileEnvBlur(
                sigma: tokens.blurSigma,
                saturation: tokens.blurSaturation,
                child: decorated,
              ),
    );
  }
}

/// 首页底部 4 列发丝线统计条（对齐 `tablet-v2.css:1049-1096` `.tb-home-stats`）。
class _TabletV2HomeStatsStrip extends ConsumerWidget {
  const _TabletV2HomeStatsStrip({
    required this.tokens,
    required this.solidPhotoWindow,
  });

  final TabletV2Tokens tokens;
  final bool solidPhotoWindow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final numberFormat = NumberFormat.decimalPattern();
    final movieData = ref.watch(portalMovieDashboardProvider).asData?.value;
    final movieStats = movieData?.stats;
    final movieCount =
        movieStats == null
            ? null
            : movieStats.movieCount + movieStats.seriesCount;
    final movieDetail =
        movieData != null && movieData.continueWatching.isNotEmpty
            ? '${movieData.continueWatching.length} ${l10n.readerStatsInProgress}'
            : l10n.videoSectionFilms;

    final musicData = ref.watch(portalMusicSnapshotProvider).asData?.value;
    final trackCount = musicData?.trackCount;
    final musicDetail =
        musicData != null && musicData.recentTracks.isNotEmpty
            ? l10n.musicDeckTrackCount(musicData.recentTracks.length)
            : l10n.moduleMusicTitle;

    final photoData = ref.watch(portalPhotoDashboardProvider).asData?.value;
    final photoCount = photoData?.totalPhotos;
    final photoDetail =
        photoData != null && photoData.totalAlbums > 0
            ? '${photoData.totalAlbums} ${l10n.photosTabAlbums}'
            : l10n.modulePhotosTitle;

    final readerData = ref.watch(portalReaderDashboardProvider).asData?.value;
    final bookCount = readerData?.overview.totalItems;
    final readerDetail =
        readerData != null && readerData.continueReading.isNotEmpty
            ? '${readerData.continueReading.length} ${l10n.readerStatsInProgress}'
            : l10n.mobileNavReader;

    final items =
        <({String label, int? count, String detail, VoidCallback onTap})>[
          (
            label: l10n.moduleMoviesTitle,
            count: movieCount,
            detail: movieDetail,
            onTap: () => context.go('/tablet/movies'),
          ),
          (
            label: l10n.moduleMusicTitle,
            count: trackCount,
            detail: musicDetail,
            onTap: () => context.go('/tablet/music'),
          ),
          (
            label: l10n.modulePhotosTitle,
            count: photoCount,
            detail: photoDetail,
            onTap: () => context.go('/tablet/photos'),
          ),
          (
            label: l10n.mobileNavReader,
            count: bookCount,
            detail: readerDetail,
            onTap: () => context.go('/reader'),
          ),
        ];

    final borderColor = solidPhotoWindow ? tokens.line : tokens.canvasLine;
    final ink = solidPhotoWindow ? tokens.panelInk : tokens.canvasInk;
    final ink2 = solidPhotoWindow ? tokens.panelInk2 : tokens.canvasInk2;
    final muted = solidPhotoWindow ? tokens.panelMuted : tokens.canvasMuted;
    final shadows = solidPhotoWindow ? null : tokens.canvasShadows;

    return Container(
      key: const ValueKey<String>('omninest.tablet.home-stats'),
      padding: EdgeInsets.symmetric(horizontal: solidPhotoWindow ? 4 : 0),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: MobilePressable(
                  semanticLabel: '${items[i].label} ${items[i].count ?? '—'}',
                  pressedScale: 0.98,
                  onTap: items[i].onTap,
                  child: Container(
                    padding: EdgeInsets.fromLTRB(i == 0 ? 0 : 22, 16, 8, 2),
                    decoration:
                        i == 0
                            ? null
                            : BoxDecoration(
                              border: Border(
                                left: BorderSide(color: borderColor),
                              ),
                            ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          items[i].label.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppTypography.labelMicro,
                            letterSpacing: 1.25,
                            fontWeight: FontWeight.w600,
                            color: ink2,
                            shadows: shadows,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          items[i].count == null
                              ? '—'
                              : numberFormat.format(items[i].count),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppTypography.serifFamily,
                            fontFamilyFallback:
                                AppTypography.serifFamilyFallback,
                            // ignore: font_size_whitelist
                            fontSize: 34,
                            height: 1.0,
                            color: ink,
                            shadows: shadows,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          items[i].detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppTypography.labelSmall,
                            color: muted,
                            shadows: shadows,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
