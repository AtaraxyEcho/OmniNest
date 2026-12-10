import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/video/presentation/widgets/movie_poster_image.dart';

/// 影视 / 剧集详情页平板双栏布局骨架（对齐原型 `tablet.css:79-103` `.mx-d-top`）。
///
/// 顶部铺 `600px` 模糊氛围背景（`TileMode.clamp` 防硬边），前景居中 `maxWidth: 1120`：
/// 左栏 `230..320px` 2:3 海报卡，右栏标题/徽章 + 限宽 `520px` 动作区，下方接续宽幅正文区。
class VideoDetailTabletShell extends StatelessWidget {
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
    final artUrl = backdropUrl?.isNotEmpty == true ? backdropUrl : posterUrl;

    return Stack(
      fit: StackFit.expand,
      children: [
        // 顶部 600px 模糊环境背板（对齐 tablet.css:80-83）。
        if (artUrl != null && artUrl.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 600,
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
                          cacheKey: backdropCacheKey,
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
                          Colors.black.withValues(alpha: isLight ? 0.22 : 0.38),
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
        // 主滚动容器：居中最大 1120px。
        CustomScrollView(
          controller: scrollController,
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
                                  imageUrl: posterUrl ?? backdropUrl,
                                  cacheKey: posterCacheKey,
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
                            Expanded(child: rightColumn),
                          ],
                        ),
                        const SizedBox(height: 28),
                        ...bodyChildren,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        // 顶部浮动返回与编辑圆钮。
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizPad, vertical: 10),
              child: Row(
                children: [
                  MobileGlassIconButton(
                    tooltip: l10n.coreBack,
                    vector: OmniIcons.chevronLeft,
                    iconSize: 20,
                    onPressed: onBack,
                  ),
                  const Spacer(),
                  if (canEdit)
                    MobileGlassIconButton(
                      tooltip: l10n.videoDetailEdit,
                      vector: OmniIcons.edit,
                      iconSize: 18,
                      onPressed: onEdit,
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
