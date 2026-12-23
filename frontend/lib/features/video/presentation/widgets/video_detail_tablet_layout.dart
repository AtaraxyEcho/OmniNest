import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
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
    this.scrollController,
    super.key,
  });

  final String title;
  final String? backdropUrl;
  final String backdropCacheKey;
  final String? posterUrl;
  final String posterCacheKey;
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
    final posterWidth = (size.width * 0.30).clamp(220.0, 310.0);
    final posterHeight = posterWidth * 1.5;
    final topPad = safeTop + (size.height * 0.09).clamp(76.0, 108.0);
    final horizPad = (size.width * 0.04).clamp(28.0, 52.0);
    final isLight = env.brightness == Brightness.light;
    final artUrl =
        widget.backdropUrl?.isNotEmpty == true
            ? widget.backdropUrl
            : widget.posterUrl;

    return Stack(
      fit: StackFit.expand,
      children: [
        // 顶部 600px 模糊环境背板（对齐 tablet.css:80-83），以 RepaintBoundary 隔离避免滚动重算。
        if (artUrl != null && artUrl.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 600,
            child: RepaintBoundary(
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                      opacity: isLight ? 0.36 : 0.62,
                      alwaysIncludeSemantics: true,
                      child: Transform.scale(
                        scale: 1.15,
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(
                            sigmaX: 28,
                            sigmaY: 28,
                            tileMode: TileMode.clamp,
                          ),
                          child: MoviePosterImage(
                            imageUrl: artUrl,
                            cacheKey: widget.backdropCacheKey,
                            cacheWidth: 480,
                            alignment: Alignment.topCenter,
                            fallback: ColoredBox(color: env.surfaceRaised),
                          ),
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
                            Colors.black.withValues(
                              alpha: isLight ? 0.22 : 0.38,
                            ),
                            Colors.transparent,
                            env.stage.withValues(alpha: 0.72),
                            env.stage,
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        // 主滚动容器：居中最大 1120px。
        CustomScrollView(
          controller: _effectiveController,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizPad,
                topPad,
                horizPad,
                40 + safeBottom,
              ),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 左栏：2:3 电影/剧集实体海报卡。
                            Container(
                              width: posterWidth,
                              height: posterHeight,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: isLight ? 0.22 : 0.55,
                                    ),
                                    blurRadius: 36,
                                    offset: const Offset(0, 18),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(22),
                                child: MoviePosterImage(
                                  imageUrl:
                                      widget.posterUrl ?? widget.backdropUrl,
                                  cacheKey: widget.posterCacheKey,
                                  cacheWidth: MoviePosterImage.decodeWidth(
                                    context,
                                    posterWidth,
                                    cap: 960,
                                  ),
                                  fallback: ColoredBox(
                                    color: env.surfaceRaised,
                                    child: Center(
                                      child: OmniIcon(
                                        icon: OmniIcons.film,
                                        size: 36,
                                        color: env.inkMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 32),
                            // 右栏：标题、徽章与操作区。
                            Expanded(child: widget.rightColumn),
                          ],
                        ),
                        const SizedBox(height: 28),
                        ...widget.bodyChildren,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        // 顶部浮动返回与编辑圆钮；滚动时跟手过渡磨砂/实底顶栏并平滑上浮淡入片名，零整页重建。
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: ValueListenableBuilder<double>(
            valueListenable: _scrollOffset,
            builder: (context, offset, _) {
              final barProgress = MobileScrolledBarChrome.ramp(
                offset,
                start: 10,
                end: 86,
              );
              final titleRaw = MobileScrolledBarChrome.ramp(
                offset,
                start: 84,
                end: 164,
              );
              final titleOpacity = Curves.easeOut.transform(titleRaw);
              final titleDy =
                  MotionToken.prefersReduced(context)
                      ? 0.0
                      : (1.0 - Curves.easeOutCubic.transform(titleRaw)) * 6.0;
              return MobileScrolledBarChrome(
                scrolled: barProgress > 0.5,
                scrollProgress: barProgress,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizPad,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        MobileGlassIconButton(
                          tooltip: l10n.coreBack,
                          vector: OmniIcons.chevronLeft,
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
                                  color: env.ink,
                                  fontSize: AppTypography.bodyMedium,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (widget.canEdit)
                          MobileGlassIconButton(
                            tooltip: l10n.videoDetailEdit,
                            vector: OmniIcons.edit,
                            iconSize: 18,
                            onPressed: widget.onEdit,
                          )
                        else
                          const SizedBox(width: 44),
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
