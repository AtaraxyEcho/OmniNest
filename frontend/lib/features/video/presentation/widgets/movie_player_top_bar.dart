import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/app/theme/feature/residual_chrome_colors.dart';
import 'package:omninest/app/theme/feature/video_colors.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_controls.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_icons.dart';

/// 播放器顶部导航和影片上下文。
///
/// 不再在内部返回 `Positioned`，由外层 `Stack` 直接持有 `Positioned`，
/// 避免被 `AnimatedSlide` 包裹时触发 `Incorrect use of ParentDataWidget` 崩溃。
class MoviePlayerTopBar extends StatelessWidget {
  const MoviePlayerTopBar({
    required this.title,
    required this.onBack,
    required this.onInfoTap,
    required this.isMobile,
    this.subtitle,
    this.playbackSpeed = 1.0,
    this.isMuted = false,
    this.onToggleMute,
    this.onEpisodesTap,
    super.key,
  });

  final String title;
  final String? subtitle;
  final double playbackSpeed;
  final bool isMuted;
  final VoidCallback onBack;
  final VoidCallback onInfoTap;
  final bool isMobile;
  final VoidCallback? onToggleMute;
  final VoidCallback? onEpisodesTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.videoColors;
    final l10n = AppLocalizations.of(context);
    final isTabletMobile =
        isMobile &&
        ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context));
    final horizontalPadding = isMobile && !isTabletMobile ? 18.0 : 28.0;
    final speedTag =
        playbackSpeed != 1.0
            ? '${playbackSpeed.toStringAsFixed(playbackSpeed == playbackSpeed.roundToDouble() ? 0 : 2)}x'
            : null;
    final effectiveSubtitle = [
      if (subtitle != null && subtitle!.isNotEmpty) subtitle!,
      if (speedTag != null) speedTag,
    ].join(' · ');
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [MovieChromeColors.playerTopBarScrim, Colors.transparent],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          // 桌面端底部保留渐变过渡空间；顶栏主体保持 64px 最小高度并允许 2.0× 大字号自撑。
          padding: EdgeInsets.only(bottom: isMobile ? 8 : 40),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Positioned.fill(
                  child: DesktopWindowDragRegion(
                    behavior: HitTestBehavior.opaque,
                    child: SizedBox.expand(),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal:
                        isMobile && MediaQuery.sizeOf(context).width < 400
                            ? 14
                            : horizontalPadding,
                  ),
                  child: Builder(
                    builder: (context) {
                      final narrowPortrait =
                          isMobile && MediaQuery.sizeOf(context).width < 400;
                      final btnSize =
                          isMobile ? (narrowPortrait ? 42.0 : 48.0) : null;
                      // 360dp 竖屏剧集播放时把静音收纳至设置抽屉，避免 4 枚大钮把标题压至 ~106dp。
                      final showTopMute =
                          isMobile &&
                          onToggleMute != null &&
                          !(narrowPortrait && onEpisodesTap != null);
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (!isMobile) const DesktopMacOsTrafficLightGap(),
                          // 逃生返回钮恒定 ≥48dp，不受窄屏次级按钮压缩影响。
                          MoviePlayerIconButton(
                            glyph: MoviePlayerGlyphKind.back,
                            iconSize: isTabletMobile ? 24 : 22,
                            size: isMobile ? 48.0 : null,
                            glassCircle: isMobile,
                            tooltip: l10n.videoBackToDetail,
                            onPressed: onBack,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: IgnorePointer(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment:
                                    isMobile
                                        ? CrossAxisAlignment.center
                                        : CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign:
                                        isMobile
                                            ? TextAlign.center
                                            : TextAlign.start,
                                    style:
                                        isMobile
                                            ? TextStyle(
                                              color:
                                                  colors
                                                      .playerControlForeground,
                                              fontSize:
                                                  AppTypography.bodyMedium,
                                              fontWeight: FontWeight.w700,
                                            )
                                            : DesktopType.displaySm(
                                              colors.playerControlForeground,
                                            ),
                                  ),
                                  if (effectiveSubtitle.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      effectiveSubtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign:
                                          isMobile
                                              ? TextAlign.center
                                              : TextAlign.start,
                                      style:
                                          isMobile
                                              ? TextStyle(
                                                color:
                                                    colors.playerControlMuted,
                                                fontSize:
                                                    AppTypography.labelMicro,
                                              )
                                              : DesktopType.secondary(
                                                colors.playerControlMuted,
                                              ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          if (onEpisodesTap != null) ...[
                            const SizedBox(width: 6),
                            MoviePlayerIconButton(
                              icon: Icons.playlist_play_rounded,
                              iconSize: 22,
                              size: btnSize,
                              glassCircle: isMobile,
                              tooltip: l10n.videoEpisodeList,
                              onPressed: onEpisodesTap,
                            ),
                          ],
                          if (showTopMute) ...[
                            const SizedBox(width: 6),
                            MoviePlayerIconButton(
                              glyph:
                                  isMuted
                                      ? MoviePlayerGlyphKind.volumeMute
                                      : MoviePlayerGlyphKind.volumeHigh,
                              iconSize: 22,
                              size: btnSize,
                              glassCircle: true,
                              selected: isMuted,
                              tooltip:
                                  isMuted
                                      ? l10n.videoUnmuteToggle
                                      : l10n.videoMuteToggle,
                              onPressed: onToggleMute,
                            ),
                          ],
                          const SizedBox(width: 6),
                          MoviePlayerIconButton(
                            glyph:
                                isMobile
                                    ? MoviePlayerGlyphKind.settings
                                    : MoviePlayerGlyphKind.info,
                            iconSize: isMobile ? 22 : 21,
                            size: btnSize,
                            glassCircle: isMobile,
                            tooltip:
                                isMobile
                                    ? l10n.videoPlaybackSettings
                                    : l10n.videoPlaybackInfo,
                            onPressed: onInfoTap,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
