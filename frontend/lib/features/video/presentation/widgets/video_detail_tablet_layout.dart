import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/video/presentation/widgets/movie_poster_image.dart';

/// 影视 / 剧集详情页平板双栏布局骨架（对齐原型 `tablet.css:79-103` `.mx-d-top`）。
///
/// 顶部铺 `600px` 模糊氛围背景（`TileMode.clamp` 防硬边），前景居中 `maxWidth: 1120`：
/// 左栏 `230..320px` 2:3 海报卡，右栏标题/徽章 + 限宽 `520px` 动作区，下方接续宽幅正文区；
/// 滚动越过海报区后顶部平滑转入磨砂/实底顶栏并淡入片名，避免内容滚到返回钮下方产生重叠。
class VideoDetailTabletShell extends StatefulWidget {
  const VideoDetailTabletShell({
    required this.title,
    required this.backdropUrl,
    required this.backdropCacheKey,
    required this.posterUrl,
    required this.posterCacheKey,
    required this.canEdit,
    required this.onBack,
    required this.onEdit,
    required this.rightColumn,
    required this.bodyChildren,
    this.posterHeroTag,
    this.scrollController,
    super.key,
  });

  final String title;
  final String? backdropUrl;
  final String backdropCacheKey;
  final String? posterUrl;
  final String posterCacheKey;
  final String? posterHeroTag;
  final bool canEdit;
  final VoidCallback onBack;
  final VoidCallback onEdit;
  final Widget rightColumn;
  final List<Widget> bodyChildren;
  final ScrollController? scrollController;

  @override
  State<VideoDetailTabletShell> createState() => _VideoDetailTabletShellState();
}

class _VideoDetailTabletShellState extends State<VideoDetailTabletShell> {
  static const double _maxTrackedOffset = 200;

  ScrollController? _ownedController;
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0.0);

  ScrollController get _effectiveController =>
      widget.scrollController ?? (_ownedController ??= ScrollController());

  @override
  void initState() {
    super.initState();
    _effectiveController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant VideoDetailTabletShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      (oldWidget.scrollController ?? _ownedController)?.removeListener(
        _onScroll,
      );
      _effectiveController.addListener(_onScroll);
      _onScroll();
    }
  }

  @override
  void dispose() {
    (widget.scrollController ?? _ownedController)?.removeListener(_onScroll);
    _ownedController?.dispose();
    _scrollOffset.dispose();
    super.dispose();
  }

  void _onScroll() {
    final next =
        _effectiveController.hasClients
            ? _effectiveController.offset.clamp(0.0, _maxTrackedOffset)
            : 0.0;
    if ((next - _scrollOffset.value).abs() > 0.5) {
      _scrollOffset.value = next;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final size = MediaQuery.sizeOf(context);
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final tokens = TabletV2Tokens.of(context);
    // 对齐原型 tablet-v2.css:2456-2472 & 3465-3469：横屏 224px 海报，窄屏 184px 海报。
    final posterWidth = size.width < 900 ? 184.0 : 224.0;
    final posterHeight = posterWidth * 1.5;
    final topPad = safeTop + (size.height * 0.09).clamp(72.0, 96.0);
    final horizPad = (size.width * 0.04).clamp(28.0, 52.0);
    final isLight = env.brightness == Brightness.light;
    final baseTheme = Theme.of(context);
    final stagePalette = isLight ? MobileEnvPalette.dark : env;
    final darkStageTheme =
        isLight
            ? baseTheme.copyWith(
              brightness: Brightness.dark,
              extensions: (Map<Object, ThemeExtension<dynamic>>.from(
                  baseTheme.extensions,
                )
                ..[MobileEnvPalette] =
                    stagePalette).values.toList(growable: false),
            )
            : baseTheme;
    final artUrl =
        widget.backdropUrl?.isNotEmpty == true
            ? widget.backdropUrl
            : widget.posterUrl;

    Widget posterCard = Container(
      width: posterWidth,
      height: posterHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TabletV2Tokens.stageChipBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.78),
            blurRadius: 60,
            spreadRadius: -16,
            offset: const Offset(0, 28),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 20,
            spreadRadius: -8,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            MoviePosterImage(
              imageUrl: widget.posterUrl ?? widget.backdropUrl,
              cacheKey: widget.posterCacheKey,
              cacheWidth: MoviePosterImage.decodeWidth(
                context,
                posterWidth,
                cap: 960,
              ),
              fallback: ColoredBox(
                color: stagePalette.surfaceRaised,
                child: Center(
                  child: OmniIcon(
                    icon: OmniIcons.film,
                    size: 36,
                    color: stagePalette.inkMuted,
                  ),
                ),
              ),
            ),
            // 顶部 1px 内高光（对齐原型 tablet-v2.css:3926-3932）。
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border(
                    top: BorderSide(
                      color: Colors.white.withValues(alpha: 0.30),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (widget.posterHeroTag != null) {
      posterCard = Hero(tag: widget.posterHeroTag!, child: posterCard);
    }

    final isLightSolidStageCard = isLight && tokens.isSolid;
    return Stack(
      fit: StackFit.expand,
      children: [
        // 平板 v2 暗调剧场舞台：浅色 Solid 模式下以带边距的 r=20 独立影院卡呈现在浅纸画布上
        // （对齐桌面 _FocusHero），消除半屏死黑直切半屏白纸的生硬断层。
        CustomScrollView(
          controller: _effectiveController,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: Theme(
                data: darkStageTheme,
                child: Padding(
                  padding:
                      isLightSolidStageCard
                          ? EdgeInsets.fromLTRB(
                            horizPad,
                            safeTop + 14,
                            horizPad,
                            8,
                          )
                          : EdgeInsets.zero,
                  child: ClipRRect(
                    borderRadius:
                        isLightSolidStageCard
                            ? BorderRadius.circular(20)
                            : BorderRadius.zero,
                    child: Container(
                      decoration: BoxDecoration(
                        color: TabletV2Tokens.stageDarkBg,
                        border:
                            isLight && !isLightSolidStageCard
                                ? Border(bottom: BorderSide(color: tokens.line))
                                : null,
                      ),
                      foregroundDecoration:
                          isLightSolidStageCard
                              ? BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: TabletV2Tokens.stageSolidGlassBorder,
                                ),
                              )
                              : null,
                      child: Stack(
                        children: [
                          if (artUrl != null && artUrl.isNotEmpty)
                            Positioned.fill(
                              child: RepaintBoundary(
                                child: ClipRect(
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Opacity(
                                        opacity: 0.86,
                                        alwaysIncludeSemantics: true,
                                        child: Transform.scale(
                                          scale: 1.04,
                                          child: MoviePosterImage(
                                            imageUrl: artUrl,
                                            cacheKey: widget.backdropCacheKey,
                                            cacheWidth: 1280,
                                            alignment: const Alignment(
                                              0,
                                              -0.48,
                                            ),
                                            fallback: const ColoredBox(
                                              color: TabletV2Tokens.stageDarkBg,
                                            ),
                                          ),
                                        ),
                                      ),
                                      // 双向影院灯光遮罩（对齐 tablet-v2.css:2434-2447）。
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.centerLeft,
                                            end: Alignment.centerRight,
                                            stops: const [0.0, 0.48, 1.0],
                                            colors: [
                                              TabletV2Tokens.stageDarkBg
                                                  .withValues(alpha: 0.74),
                                              TabletV2Tokens.stageDarkBg
                                                  .withValues(alpha: 0.38),
                                              TabletV2Tokens.stageDarkBg
                                                  .withValues(alpha: 0.16),
                                            ],
                                          ),
                                        ),
                                      ),
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            stops: const [0.0, 0.28, 0.72, 1.0],
                                            colors: [
                                              TabletV2Tokens.stageDarkBg
                                                  .withValues(alpha: 0.44),
                                              TabletV2Tokens.stageDarkBg
                                                  .withValues(alpha: 0.16),
                                              TabletV2Tokens.stageDarkBg
                                                  .withValues(alpha: 0.76),
                                              isLight
                                                  ? TabletV2Tokens.stageDarkBg
                                                      .withValues(alpha: 0.92)
                                                  : tokens.pageBg,
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              horizPad,
                              isLightSolidStageCard ? 58.0 : topPad,
                              horizPad,
                              38,
                            ),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1180,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    posterCard,
                                    SizedBox(width: size.width < 900 ? 28 : 40),
                                    Expanded(child: widget.rightColumn),
                                  ],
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
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizPad,
                36,
                horizPad,
                56 + safeBottom,
              ),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: widget.bodyChildren,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        // 顶部浮动返回与编辑圆钮；滚动时跟手过渡磨砂/实底顶栏并平滑上浮淡入 22px Serif 片名。
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: ValueListenableBuilder<double>(
            valueListenable: _scrollOffset,
            builder: (context, offset, _) {
              final barProgress = MobileScrolledBarChrome.ramp(
                offset,
                start: 140,
                end: 200,
              );
              final titleRaw = MobileScrolledBarChrome.ramp(
                offset,
                start: 150,
                end: 200,
              );
              final titleOpacity = Curves.easeOut.transform(titleRaw);
              final titleDy =
                  MotionToken.prefersReduced(context)
                      ? 0.0
                      : (1.0 - Curves.easeOutCubic.transform(titleRaw)) * 6.0;
              final onDarkStage = barProgress < 0.5;
              final noBlur =
                  tokens.isSolid || LowPerfScope.disablesBlur(context);
              Widget circleBtn({
                required String tooltip,
                required OmniIconsData icon,
                required double iconSize,
                required VoidCallback onPressed,
              }) {
                // 浅色玻璃下 panelColor 为 null（底色在 panelGradient），统一用 DecoratedBox 承接渐变/实底并套模糊。
                final surface = Container(
                  width: 42,
                  height: 42,
                  decoration:
                      onDarkStage
                          ? BoxDecoration(
                            color: TabletV2Tokens.stageGlassBtnBg,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: TabletV2Tokens.stageGlassBtnBorder,
                            ),
                          )
                          : BoxDecoration(
                            color: tokens.panelColor,
                            gradient: tokens.panelGradient,
                            shape: BoxShape.circle,
                            border: Border.all(color: tokens.line2),
                          ),
                  alignment: Alignment.center,
                  child: OmniIcon(
                    icon: icon,
                    size: iconSize,
                    color: onDarkStage ? Colors.white : tokens.panelInk,
                  ),
                );
                return Tooltip(
                  message: tooltip,
                  child: MobilePressable(
                    semanticLabel: tooltip,
                    pressedScale: 0.92,
                    onTap: onPressed,
                    child: ClipOval(
                      child:
                          noBlur
                              ? surface
                              : MobileEnvBlur(
                                sigma: onDarkStage ? 18 : tokens.blurSigma,
                                saturation:
                                    onDarkStage ? 1.4 : tokens.blurSaturation,
                                child: surface,
                              ),
                    ),
                  ),
                );
              }

              return MobileScrolledBarChrome(
                scrolled: barProgress > 0.5,
                scrollProgress: barProgress,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizPad,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        circleBtn(
                          tooltip: l10n.coreBack,
                          icon: OmniIcons.chevronLeft,
                          iconSize: 20,
                          onPressed: widget.onBack,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Opacity(
                            opacity: titleOpacity,
                            alwaysIncludeSemantics: true,
                            child: Transform.translate(
                              offset: Offset(0, titleDy),
                              child: Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: AppTypography.serifFamily,
                                  fontFamilyFallback:
                                      AppTypography.serifFamilyFallback,
                                  color: tokens.panelInk,
                                  fontSize: AppTypography.loginOtpDigit,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (widget.canEdit)
                          circleBtn(
                            tooltip: l10n.videoDetailEdit,
                            icon: OmniIcons.edit,
                            iconSize: 18,
                            onPressed: widget.onEdit,
                          )
                        else
                          const SizedBox(width: 42),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 平板 14A 影院舞台单行紧凑操作药丸组（对齐原型 `tablet-v2.css:2513-2580`）：
/// 44px 柔鼠尾草主药丸 + 44px 毛玻璃想看药丸 + 44×44 圆心 + 44×44 圆更多，同排不拉伸。
class VideoDetailTabletActionRow extends StatelessWidget {
  const VideoDetailTabletActionRow({
    required this.primaryLabel,
    required this.onPlay,
    required this.watchlisted,
    required this.favorited,
    required this.busy,
    required this.onMore,
    this.onToggleWatchlist,
    this.onToggleFavorite,
    this.busyPlay = false,
    super.key,
  });

  final String primaryLabel;
  final VoidCallback? onPlay;
  final bool watchlisted;
  final bool favorited;
  final bool busy;
  final bool busyPlay;
  final VoidCallback onMore;
  final VoidCallback? onToggleWatchlist;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = TabletV2Tokens.of(context);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton.icon(
          onPressed: busyPlay ? null : onPlay,
          icon:
              busyPlay
                  ? Icon(
                    Icons.hourglass_top_rounded,
                    size: 16,
                    color: tokens.btnAccentInk,
                  )
                  : OmniIcon(
                    icon: OmniIcons.play,
                    size: 16,
                    color: tokens.btnAccentInk,
                    filled: true,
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
            backgroundColor: tokens.btnAccent,
            foregroundColor: tokens.btnAccentInk,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 24),
            shape: const StadiumBorder(),
          ),
        ),
        if (onToggleWatchlist != null)
          Semantics(
            button: true,
            toggled: watchlisted,
            label:
                watchlisted
                    ? l10n.desktopMoviesInWatchlist
                    : l10n.desktopMoviesAddWatchlist,
            child: InkWell(
              onTap: busy ? null : onToggleWatchlist,
              borderRadius: BorderRadius.circular(22),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  color:
                      watchlisted
                          ? TabletV2Tokens.stageWatchlistOnBg
                          : TabletV2Tokens.stageChipBg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color:
                        watchlisted
                            ? TabletV2Tokens.stageWatchlistOnBorder
                            : TabletV2Tokens.stageChipBorder,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OmniIcon(
                      icon: watchlisted ? OmniIcons.check : OmniIcons.plus,
                      size: 16,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      watchlisted
                          ? l10n.desktopMoviesInWatchlist
                          : l10n.desktopMoviesAddWatchlist,
                      style: const TextStyle(
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (onToggleFavorite != null)
          _StageCircleIconButton(
            tooltip: l10n.videoFavorite,
            toggled: favorited,
            onTap: busy ? null : onToggleFavorite,
            icon: OmniIcon(
              icon: OmniIcons.heart,
              size: 18,
              color: Colors.white,
              filled: favorited,
            ),
          ),
        _StageCircleIconButton(
          tooltip: l10n.coreMore,
          onTap: onMore,
          icon: const OmniIcon(
            icon: OmniIcons.more,
            size: 20,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _StageCircleIconButton extends StatelessWidget {
  const _StageCircleIconButton({
    required this.tooltip,
    required this.onTap,
    required this.icon,
    this.toggled = false,
  });

  final String tooltip;
  final VoidCallback? onTap;
  final Widget icon;
  final bool toggled;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        toggled: toggled,
        label: tooltip,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  toggled
                      ? Colors.white.withValues(alpha: 0.28)
                      : TabletV2Tokens.stageChipBg,
              border: Border.all(
                color:
                    toggled
                        ? Colors.white.withValues(alpha: 0.52)
                        : TabletV2Tokens.stageChipBorder,
              ),
            ),
            child: icon,
          ),
        ),
      ),
    );
  }
}

/// 平板 14A 右侧垂直发丝线 `DETAILS` 元数据卡（对齐原型 `tablet-v2.css:2735-2788`）。
class VideoDetailTabletSideDetailsCard extends StatelessWidget {
  const VideoDetailTabletSideDetailsCard({
    required this.eyebrow,
    required this.entries,
    super.key,
  });

  final String eyebrow;
  final List<(String, String)> entries;

  @override
  Widget build(BuildContext context) {
    final tokens = TabletV2Tokens.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 12),
      decoration: BoxDecoration(
        color:
            tokens.isLight && !tokens.isSolid
                ? Colors.white.withValues(alpha: 0.86)
                : tokens.panelColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              eyebrow.toUpperCase(),
              style: TextStyle(
                fontSize: AppTypography.labelMicro,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
                color: tokens.panelMuted,
              ),
            ),
          ),
          for (final entry in entries)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: tokens.line)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    entry.$1,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      fontWeight: FontWeight.w500,
                      color: tokens.panelMuted,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      entry.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                        color: tokens.panelInk,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 平板 14A 植物淡彩演职员肖像卡网格（对齐原型 `tablet-v2.css:2690-2733, 3951-3978`）。
class VideoDetailTabletCastGrid extends StatelessWidget {
  const VideoDetailTabletCastGrid({required this.entries, super.key});

  /// `(name, role, profileUrl)`
  final List<(String, String, String?)> entries;

  @override
  Widget build(BuildContext context) {
    final tokens = TabletV2Tokens.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = (constraints.maxWidth / 192).floor().clamp(2, 4);
        const gap = 14.0;
        final itemWidth = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: 12,
          children: [
            for (var i = 0; i < entries.length; i++)
              SizedBox(
                width: itemWidth,
                child: _TabletCastCard(
                  name: entries[i].$1,
                  role: entries[i].$2,
                  profileUrl: entries[i].$3,
                  index: i,
                  tokens: tokens,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TabletCastCard extends StatelessWidget {
  const _TabletCastCard({
    required this.name,
    required this.role,
    required this.profileUrl,
    required this.index,
    required this.tokens,
  });

  final String name;
  final String role;
  final String? profileUrl;
  final int index;
  final TabletV2Tokens tokens;

  @override
  Widget build(BuildContext context) {
    final tint = TabletV2Tokens.castMonogramTint(
      index,
      isLight: tokens.isLight,
    );
    final initials = _initialsOf(name);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
      decoration: BoxDecoration(
        color: tokens.panelColor,
        gradient: tokens.panelGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.line),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [tint.start, tint.end],
              ),
              border: Border.all(color: tint.border),
            ),
            child:
                profileUrl != null && profileUrl!.isNotEmpty
                    ? MoviePosterImage(
                      imageUrl: profileUrl,
                      cacheKey: 'cast-tablet-$name',
                      cacheWidth: 96,
                      fallback: Center(
                        child: Text(
                          initials,
                          style: TextStyle(
                            fontFamily: AppTypography.serifFamily,
                            fontFamilyFallback:
                                AppTypography.serifFamilyFallback,
                            fontSize: AppTypography.titleMedium,
                            color: tint.ink,
                          ),
                        ),
                      ),
                    )
                    : Center(
                      child: Text(
                        initials,
                        style: TextStyle(
                          fontFamily: AppTypography.serifFamily,
                          fontFamilyFallback: AppTypography.serifFamilyFallback,
                          fontSize: AppTypography.titleMedium,
                          color: tint.ink,
                        ),
                      ),
                    ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w600,
                    color: tokens.panelInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  role,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: tokens.panelMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _initialsOf(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return '?';
    final parts = clean.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first.characters.first}${parts[1].characters.first}'
          .toUpperCase();
    }
    return clean.characters.first.toUpperCase();
  }
}
