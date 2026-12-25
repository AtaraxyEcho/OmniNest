part of 'desktop_home_page.dart';

/// Quiet Space 首页两栏 Hero（样例 `Home.tsx:36-68` + `quiet.css:47-64, 154-180`）。
///
/// 左侧为日期眉标、衬线问候与主续播胶囊；右侧为 10px 圆角视窗卡与
/// 叠在右上角的毛玻璃天气卡。自定义壁纸在场时，右侧视窗自动退让背景并
/// 给左侧文案增加柔和底影保证可读性。
class _QuietHero extends StatelessWidget {
  const _QuietHero({
    required this.showSky,
    required this.contentFailed,
    required this.retryLabel,
    required this.onRetryContent,
    required this.dateLabel,
    required this.greeting,
    required this.firstName,
    required this.hour,
    required this.weather,
    required this.reduceMotion,
    required this.backdropActive,
    required this.compact,
    required this.weatherFahrenheit,
    required this.onStartListening,
    this.resumeTitle,
    this.resumeArtUrl,
    this.resumeSubtitle,
    this.resumeProgress = 0,
    this.onResume,
    this.onOpenWindow,
  });

  final bool showSky;
  final bool contentFailed;
  final String retryLabel;
  final VoidCallback onRetryContent;
  final String dateLabel;
  final String greeting;
  final String firstName;
  final double hour;
  final WeatherData? weather;
  final bool reduceMotion;
  final bool backdropActive;
  final bool compact;
  final bool weatherFahrenheit;
  final VoidCallback onStartListening;
  final String? resumeTitle;
  final String? resumeArtUrl;
  final String? resumeSubtitle;
  final double resumeProgress;
  final VoidCallback? onResume;
  final VoidCallback? onOpenWindow;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width <= 700;
    final medium = width <= 1180;
    final gap =
        compact
            ? 28.0
            : medium
            ? 25.0
            : 42.0;

    final intro = _QuietIntro(
      dateLabel: dateLabel,
      greeting: greeting,
      firstName: firstName,
      narrow: narrow,
      backdropActive: backdropActive,
      contentFailed: contentFailed,
      retryLabel: retryLabel,
      onRetryContent: onRetryContent,
      resumeTitle: resumeTitle,
      resumeProgress: resumeProgress,
      onResume: onResume,
      onFallbackAction: onStartListening,
    );

    final stage = _QuietStage(
      showSky: showSky,
      hour: hour,
      weather: weather,
      reduceMotion: reduceMotion,
      backdropActive: backdropActive,
      narrow: narrow,
      weatherFahrenheit: weatherFahrenheit,
      resumeTitle: resumeTitle,
      resumeArtUrl: resumeArtUrl,
      resumeSubtitle: resumeSubtitle,
      resumeProgress: resumeProgress,
      onOpenWindow: onOpenWindow,
    );

    final densityDuration = DesktopMotion.of(context, DesktopMotion.soft);

    if (narrow) {
      return AnimatedPadding(
        duration: densityDuration,
        curve: DesktopMotion.ease,
        padding: EdgeInsets.only(bottom: compact ? 16 : 34),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            intro,
            AnimatedContainer(
              duration: densityDuration,
              curve: DesktopMotion.ease,
              height: gap,
            ),
            stage,
          ],
        ),
      );
    }

    return AnimatedPadding(
      duration: densityDuration,
      curve: DesktopMotion.ease,
      padding: EdgeInsets.only(bottom: compact ? 16 : 34),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(flex: medium ? 90 : 85, child: intro),
          AnimatedContainer(
            duration: densityDuration,
            curve: DesktopMotion.ease,
            width: gap,
          ),
          Expanded(flex: medium ? 125 : 145, child: stage),
        ],
      ),
    );
  }
}

class _QuietIntro extends StatelessWidget {
  const _QuietIntro({
    required this.dateLabel,
    required this.greeting,
    required this.firstName,
    required this.narrow,
    required this.backdropActive,
    required this.contentFailed,
    required this.retryLabel,
    required this.onRetryContent,
    required this.onFallbackAction,
    this.resumeTitle,
    this.resumeProgress = 0,
    this.onResume,
  });

  final String dateLabel;
  final String greeting;
  final String firstName;
  final bool narrow;
  final bool backdropActive;
  final bool contentFailed;
  final String retryLabel;
  final VoidCallback onRetryContent;
  final VoidCallback onFallbackAction;
  final String? resumeTitle;
  final double resumeProgress;
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(context, topZone: true);
    final l10n = AppLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final heroStyle = DesktopType.quietHeroTitle(
      tone.text,
      width,
    ).copyWith(shadows: tone.textShadows);
    final accentStyle = heroStyle.copyWith(
      color: tone.accent,
      fontStyle: FontStyle.italic,
      shadows: tone.textShadows,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          dateLabel.toUpperCase(),
          style: DesktopType.quietEyebrow(
            tone.text3,
          ).copyWith(shadows: tone.textShadows),
        ),
        SizedBox(height: narrow ? 15 : 23),
        Text.rich(
          TextSpan(
            style: heroStyle,
            children: [
              TextSpan(text: '$greeting,'),
              TextSpan(text: narrow ? ' ' : '\n'),
              if (firstName.isNotEmpty)
                TextSpan(text: '$firstName.', style: accentStyle),
            ],
          ),
        ),
        const SizedBox(height: 21),
        // 样例 quiet.css:51 `.quiet-intro p`：12px / line-height 1.9。
        Text(
          l10n.desktopHomeQuietSubtitle,
          style: DesktopType.caption(
            tone.text2,
          ).copyWith(height: 1.9, shadows: tone.textShadows),
        ),
        const SizedBox(height: 24),
        if (contentFailed)
          DesktopButton(
            label: retryLabel,
            icon: DesktopIcons.retry,
            variant: DesktopButtonVariant.soft,
            onPressed: onRetryContent,
          )
        else
          _QuietResumeButton(
            title:
                resumeTitle != null
                    ? l10n.desktopHomeQuietResumeTitle
                    : l10n.desktopStartListening,
            subtitle:
                resumeTitle != null
                    ? '$resumeTitle · ${resumeProgress.round()}%'
                    : l10n.desktopNavMusic,
            icon: resumeTitle != null ? DesktopIcons.play : DesktopIcons.music,
            onTap: onResume ?? onFallbackAction,
          ),
      ],
    );
  }
}

class _QuietResumeButton extends StatefulWidget {
  const _QuietResumeButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  State<_QuietResumeButton> createState() => _QuietResumeButtonState();
}

class _QuietResumeButtonState extends State<_QuietResumeButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final hoverBg = Color.lerp(skin.panel, skin.accent, 0.08)!;
    final hoverBorder = Color.lerp(skin.line2, skin.accent, 0.60)!;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          duration: DesktopMotion.of(context, DesktopMotion.fast),
          curve: DesktopMotion.ease,
          scale: _pressed ? 0.98 : 1.0,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: _hovered ? 1.0 : 0.0),
            duration: DesktopMotion.of(context, DesktopMotion.soft),
            curve: DesktopMotion.ease,
            builder: (context, hoverT, child) {
              // 使用标量 hoverT 驱动悬停染色，背景与描边随 AnimatedTheme 同步变色，不二次滞后。
              final bg = Color.lerp(skin.panel, hoverBg, hoverT)!;
              final border = Color.lerp(skin.line2, hoverBorder, hoverT)!;
              final shadowColor =
                  Color.lerp(
                    Colors.black.withValues(alpha: skin.isDark ? 0.50 : 0.16),
                    Color.lerp(
                      Colors.black,
                      skin.accent,
                      0.70,
                    )!.withValues(alpha: skin.isDark ? 0.60 : 0.32),
                    hoverT,
                  )!;
              return Transform.translate(
                offset: Offset(0, -2.0 * hoverT),
                child: Container(
                  decoration: BoxDecoration(
                    // 样例 quiet.css:154-155：纯 panel 材质 + hover 8% 强调色染底与 60% 强调色描边。
                    color: bg,
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusPill,
                    ),
                    border: Border.all(color: border),
                    boxShadow: [
                      BoxShadow(
                        color: shadowColor,
                        blurRadius: 24 + 4 * hoverT,
                        spreadRadius: -18,
                        offset: Offset(0, 10 + 6 * hoverT),
                      ),
                    ],
                  ),
                  child: child,
                ),
              );
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
              child: Stack(
                children: [
                  // 样例 quiet.css:154 `inset 0 1px 0 color-mix(#fff 40%, transparent)` 顶边微光。
                  Positioned(
                    top: 0,
                    left: 16,
                    right: 16,
                    height: 1,
                    child: IgnorePointer(
                      child: ColoredBox(
                        color: Colors.white.withValues(
                          alpha: skin.isDark ? 0.14 : 0.40,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedScale(
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.soft,
                          ),
                          curve: DesktopMotion.spring,
                          scale: _hovered ? 1.08 : 1.0,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: skin.accent,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  left:
                                      widget.icon == DesktopIcons.play ? 2 : 0,
                                ),
                                child: Icon(
                                  widget.icon,
                                  size: 14,
                                  color: skin.accentInk,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 13),
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 220),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // 样例 quiet.css:162-163：主标题 12px w600，副标题 10px text3。
                                Text(
                                  widget.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.caption(
                                    skin.text,
                                  ).copyWith(
                                    fontWeight: FontWeight.w600,
                                    height: 1.25,
                                    letterSpacing: -0.06,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.quietMicro(skin.text3),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        AnimatedContainer(
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.soft,
                          ),
                          curve: DesktopMotion.ease,
                          transform: Matrix4.translationValues(
                            _hovered ? 4 : 0,
                            0,
                            0,
                          ),
                          child: Icon(
                            DesktopIcons.east,
                            size: 16,
                            color: _hovered ? skin.accent : skin.text3,
                          ),
                        ),
                      ],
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

class _QuietStage extends StatelessWidget {
  const _QuietStage({
    required this.showSky,
    required this.hour,
    required this.weather,
    required this.reduceMotion,
    required this.backdropActive,
    required this.narrow,
    required this.weatherFahrenheit,
    this.resumeTitle,
    this.resumeArtUrl,
    this.resumeSubtitle,
    this.resumeProgress = 0,
    this.onOpenWindow,
  });

  final bool showSky;
  final double hour;
  final WeatherData? weather;
  final bool reduceMotion;
  final bool backdropActive;
  final bool narrow;
  final bool weatherFahrenheit;
  final String? resumeTitle;
  final String? resumeArtUrl;
  final String? resumeSubtitle;
  final double resumeProgress;
  final VoidCallback? onOpenWindow;

  @override
  Widget build(BuildContext context) {
    final isDay = hour >= 5.5 && hour < 20.5;
    final window = _QuietWindow(
      showSky: showSky,
      hour: hour,
      isDay: isDay,
      weather: weather,
      reduceMotion: reduceMotion,
      narrow: narrow,
      resumeTitle: resumeTitle,
      resumeArtUrl: resumeArtUrl,
      resumeSubtitle: resumeSubtitle,
      resumeProgress: resumeProgress,
      onTap: onOpenWindow,
    );

    final weatherCard = _QuietWeatherGlass(
      weather: weather,
      isDay: isDay,
      compact: narrow,
      backdropActive: backdropActive,
      fahrenheit: weatherFahrenheit,
      onTap: () => desktopGo(context, DesktopRoutes.settingsAppearance),
    );

    if (narrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          window,
          Transform.translate(
            offset: const Offset(0, -48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: weatherCard,
            ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final weatherWidth = math.min(280.0, constraints.maxWidth - 36.0);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            window,
            if (weatherWidth >= 180)
              Positioned(
                top: 18,
                right: 22,
                width: weatherWidth,
                child: weatherCard,
              ),
          ],
        );
      },
    );
  }
}

class _QuietWindow extends StatefulWidget {
  const _QuietWindow({
    required this.showSky,
    required this.hour,
    required this.isDay,
    required this.weather,
    required this.reduceMotion,
    required this.narrow,
    this.resumeTitle,
    this.resumeArtUrl,
    this.resumeSubtitle,
    this.resumeProgress = 0,
    this.onTap,
  });

  final bool showSky;
  final double hour;
  final bool isDay;
  final WeatherData? weather;
  final bool reduceMotion;
  final bool narrow;
  final String? resumeTitle;
  final String? resumeArtUrl;
  final String? resumeSubtitle;
  final double resumeProgress;
  final VoidCallback? onTap;

  @override
  State<_QuietWindow> createState() => _QuietWindowState();
}

class _QuietWindowState extends State<_QuietWindow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final height =
        widget.narrow ? 300.0 : (viewportWidth * 0.29).clamp(310.0, 430.0);
    final hasArt =
        widget.resumeArtUrl != null && widget.resumeArtUrl!.isNotEmpty;
    final condition =
        widget.weather == null
            ? DesktopSkyCondition.clear
            : desktopSkyConditionOf(
              iconCode: widget.weather!.icon,
              text: widget.weather!.text,
            );

    return MouseRegion(
      cursor:
          widget.onTap != null
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: DesktopOutsetShadow(
          borderRadius: BorderRadius.circular(10),
          shadows: const [
            BoxShadow(
              color: Color(0xCC000000),
              blurRadius: 65,
              spreadRadius: -40,
              offset: Offset(0, 25),
            ),
          ],
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: height,
              // 有海报图时底色压暗为 stageBlack，避免悬停放大期间非整数 DPI
              // 抗锯齿把浅灰绿 quietWindowBase 渗到卡片左侧形成亮边痕迹。
              color:
                  hasArt
                      ? DesktopPalette.stageBlack
                      : DesktopPalette.quietWindowBase,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasArt)
                    Positioned(
                      left: -2,
                      top: -2,
                      right: -2,
                      bottom: -2,
                      child: AnimatedScale(
                        duration: DesktopMotion.of(
                          context,
                          DesktopMotion.quietWindowHover,
                        ),
                        curve: Curves.ease,
                        scale: _hovered ? 1.035 : 1.0,
                        child: ColorFiltered(
                          colorFilter: desktopColorGrade(
                            saturation: 0.65,
                            brightness: 0.80,
                          ),
                          child: DesktopImage(
                            url: widget.resumeArtUrl!,
                            cacheWidth: (viewportWidth * 1.2).round().clamp(
                              960,
                              1800,
                            ),
                            fit: BoxFit.cover,
                            fallbackIcon: DesktopIcons.film,
                          ),
                        ),
                      ),
                    )
                  else if (widget.showSky)
                    Positioned(
                      left: -2,
                      top: -2,
                      right: -2,
                      bottom: -2,
                      child: RepaintBoundary(
                        child: ColorFiltered(
                          colorFilter: desktopColorGrade(saturation: 0.82),
                          child: DesktopSky(
                            condition: condition,
                            hour: widget.hour,
                            isDay: widget.isDay,
                            reduceMotion: widget.reduceMotion,
                          ),
                        ),
                      ),
                    ),
                  // quiet.css:55 底部与顶部两道暗纱，外扩 2px 避免边缘亚像素漏底。
                  const Positioned(
                    left: -2,
                    top: -2,
                    right: -2,
                    bottom: -2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Color(0xD40F1613), Color(0x000F1613)],
                          stops: [0.0, 0.70],
                        ),
                      ),
                    ),
                  ),
                  const Positioned(
                    left: -2,
                    top: -2,
                    right: -2,
                    bottom: -2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x3B0A120F), Color(0x000A120F)],
                          stops: [0.0, 0.35],
                        ),
                      ),
                    ),
                  ),
                  // 右上角自然羽化暗角（挂在整幅视窗层上而非裁切小盒，供纯透明天气排版托底）。
                  const Positioned(
                    left: -2,
                    top: -2,
                    right: -2,
                    bottom: -2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(0.95, -0.95),
                          radius: 0.92,
                          colors: [
                            DesktopPalette.quietWindowCornerScrimNear,
                            DesktopPalette.quietWindowCornerScrimMid,
                            DesktopPalette.quietWindowCornerScrimClear,
                          ],
                          stops: [0.0, 0.44, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 23,
                    left: 25,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 4,
                          height: 4,
                          decoration: const BoxDecoration(
                            color: DesktopPalette.quietWindowDot,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          (widget.resumeTitle != null
                                  ? l10n.desktopContinueWatching
                                  : l10n.desktopHomeQuietMoment)
                              .toUpperCase(),
                          style: DesktopType.quietMicro(
                            DesktopPalette.quietWindowInk,
                          ),
                        ),
                        if (widget.resumeTitle != null &&
                            widget.resumeProgress > 0) ...[
                          const SizedBox(width: 8),
                          Text(
                            '· ${widget.resumeProgress.round()}%',
                            style: DesktopType.quietMicro(
                              DesktopPalette.quietWindowInk.withValues(
                                alpha: 0.82,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Positioned(
                    left: 28,
                    right: 28,
                    bottom: 29,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                l10n.desktopHomeQuietFromMovies.toUpperCase(),
                                style: DesktopType.quietMicro(
                                  DesktopPalette.quietWindowInk.withValues(
                                    alpha: 0.65,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 9),
                              Text(
                                widget.resumeTitle ?? l10n.desktopNavMovies,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.quietWindowTitle(
                                  DesktopPalette.quietWindowInk,
                                  viewportWidth,
                                ),
                              ),
                              if (widget.resumeSubtitle != null &&
                                  widget.resumeSubtitle!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  widget.resumeSubtitle!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.quietMicro(
                                    DesktopPalette.quietWindowInk.withValues(
                                      alpha: 0.60,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 15),
                        Container(
                          width: 35,
                          height: 35,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.27),
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              DesktopIcons.east,
                              size: 19,
                              color: DesktopPalette.quietWindowInk,
                            ),
                          ),
                        ),
                      ],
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
