import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/core/widgets/mobile_ken_burns.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/video/application/movie_center_state.dart';
import 'package:omninest/features/video/presentation/theme/movie_redesign_theme.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';

/// 托管 Films/Series 段的排序 chip 行（样例 `.chip-row` 胶囊）：
/// 最新 / 评分 / 年份 + 收藏过滤 + 尾部状态筛选溢出入口
/// （All/Matched/Pending/Failed 收进底部玻璃面板，不占常驻行）。
///
/// 仅供托管态使用；桌面三处共用件是 [MovieRedesignFilterSortBar]
/// （宽屏分区/居中分区/管理列表），工位直角形态不随本件变化。
class MovieRedesignMobileChips extends StatelessWidget {
  const MovieRedesignMobileChips({
    required this.sortBy,
    required this.onSortBy,
    required this.favoritesOnly,
    required this.onFavoritesOnly,
    required this.filter,
    required this.onFilter,
    super.key,
  });

  final MovieSortBy sortBy;
  final ValueChanged<MovieSortBy> onSortBy;

  /// 收藏过滤为本地展示态（不写入控制器筛选枚举）。
  final bool favoritesOnly;
  final ValueChanged<bool> onFavoritesOnly;

  final MovieLibraryFilter filter;
  final ValueChanged<MovieLibraryFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    if (isTablet) {
      const sortValues = <MovieSortBy>[
        MovieSortBy.dateAdded,
        MovieSortBy.rating,
        MovieSortBy.releaseDate,
      ];
      final sortLabels = <String>[
        l10n.videoMobileSortRecent,
        l10n.videoRating,
        l10n.videoYear,
      ];
      final activeSortIdx = sortValues.indexOf(sortBy);
      return Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  TabletSegmentedTabs(
                    compact: true,
                    selectedIndex: activeSortIdx < 0 ? 0 : activeSortIdx,
                    items: [
                      for (final label in sortLabels)
                        TabletTabItem(label: label),
                    ],
                    onSelected: (index) => onSortBy(sortValues[index]),
                  ),
                  const SizedBox(width: 10),
                  TabletFilterChip(
                    label: l10n.videoSectionFavorites,
                    selected: favoritesOnly,
                    onTap: () => onFavoritesOnly(!favoritesOnly),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _StatusFilterEntry(filter: filter, onFilter: onFilter),
        ],
      );
    }
    final segWell = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: env.surfaceTint,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: env.line09),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _segment(
            env: env,
            label: l10n.videoMobileSortRecent,
            selected: sortBy == MovieSortBy.dateAdded,
            onTap: () => onSortBy(MovieSortBy.dateAdded),
          ),
          const SizedBox(width: 2),
          _segment(
            env: env,
            label: l10n.videoRating,
            selected: sortBy == MovieSortBy.rating,
            onTap: () => onSortBy(MovieSortBy.rating),
          ),
          const SizedBox(width: 2),
          _segment(
            env: env,
            label: l10n.videoYear,
            selected: sortBy == MovieSortBy.releaseDate,
            onTap: () => onSortBy(MovieSortBy.releaseDate),
          ),
        ],
      ),
    );
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: segWell,
                ),
                const SizedBox(width: 8),
                _chip(
                  env: env,
                  label: l10n.videoSectionFavorites,
                  selected: favoritesOnly,
                  onTap: () => onFavoritesOnly(!favoritesOnly),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        _StatusFilterEntry(filter: filter, onFilter: onFilter),
      ],
    );
  }

  Widget _segment({
    required MobileEnvPalette env,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final isLight = env.brightness == Brightness.light;
    final activeBg =
        isLight
            ? MobileSurfaceTokens.segSelectedLightSolid
            : MobileSurfaceTokens.segSelectedDarkGlass;
    return Material(
      color: selected ? activeBg : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 32,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: Text(
            label,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              height: 1.2,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? env.ink : env.inkMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip({
    required MobileEnvPalette env,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final accent = env.accentInk;
    return Material(
      color: selected ? accent.withValues(alpha: 0.10) : env.surfaceTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(
          color: selected ? accent.withValues(alpha: 0.38) : env.line09,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          height: 38,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            label,
            style: TextStyle(
              fontSize: AppTypography.labelMicro,
              height: 1.2,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? env.ink : env.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// 状态筛选溢出入口：点开底部面板选择刮削状态（收藏过滤激活时隐藏）。
class _StatusFilterEntry extends StatelessWidget {
  const _StatusFilterEntry({required this.filter, required this.onFilter});

  final MovieLibraryFilter filter;
  final ValueChanged<MovieLibraryFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final active = filter != MovieLibraryFilter.all;
    return Tooltip(
      message: l10n.videoMobileStatusFilter,
      child: InkWell(
        onTap: () => _openSheet(context),
        borderRadius: BorderRadius.circular(10),
        child: SizedBox.square(
          dimension: 38,
          child: Center(
            child: OmniIcon(
              icon: OmniIcons.sliders,
              size: 18,
              color: active ? context.env.accentInk : context.env.inkMuted,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openSheet(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final options = <(MovieLibraryFilter, String)>[
      (MovieLibraryFilter.all, l10n.videoRedesignFilterAll),
      (MovieLibraryFilter.matched, l10n.videoRedesignFilterMatched),
      (MovieLibraryFilter.pending, l10n.videoRedesignFilterPending),
      (MovieLibraryFilter.failed, l10n.videoRedesignFilterFailed),
    ];
    // 面板经根导航器呈现，默认落在壳层之外：捕获宿主环境再重放。
    final ambience = MobileSheetAmbience.capture(context);
    await showMobileModalSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: context.env.modalScrim,
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: ambience.wrap(
              _StatusFilterSheet(
                filter: filter,
                options: options,
                title: l10n.videoMobileStatusFilter,
                onSelected: (value) {
                  Navigator.of(sheetContext).pop();
                  onFilter(value);
                },
              ),
            ),
          ),
    );
  }
}

/// 状态筛选面板（样例 `.glass-sheet`：实底 #171E1C + 顶部 r28 + 把手）。
class _StatusFilterSheet extends StatelessWidget {
  const _StatusFilterSheet({
    required this.filter,
    required this.options,
    required this.title,
    required this.onSelected,
  });

  final MovieLibraryFilter filter;
  final List<(MovieLibraryFilter, String)> options;
  final String title;
  final ValueChanged<MovieLibraryFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    final isTablet = isMobileTabletModal(context);
    return Align(
      alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ClipRRect(
          borderRadius: mobileSheetBorderRadius(context),
          child: ColoredBox(
            color: context.env.sheetSolid,
            child: SafeArea(
              top: false,
              bottom: !isTablet,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const MobileSheetDragHandle(topMargin: 10, bottomMargin: 4),
                  MobileSheetTitleBar(
                    title: title,
                    padding: const EdgeInsets.fromLTRB(20, 4, 14, 8),
                  ),
                  for (final (value, label) in options)
                    _StatusFilterOptionRow(
                      label: label,
                      selected: value == filter,
                      onTap: () => onSelected(value),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 面板选项行：发丝线分隔、选中项酸绿勾。
class _StatusFilterOptionRow extends StatelessWidget {
  const _StatusFilterOptionRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MobilePressable(
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.env.line07)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12, // ignore: font_size_whitelist
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? context.env.ink : context.env.inkMuted,
                ),
              ),
            ),
            if (selected)
              OmniIcon(
                icon: OmniIcons.check,
                size: 18,
                color: context.env.accentInk,
              ),
          ],
        ),
      ),
    );
  }
}

/// 移动端 For you 段的影院 hero 卡（样例 cinema-hero）：精选项满宽
/// 压题图 + 渐变 + 等宽眉标 + 衬线标题 + 动作双钮。
///
/// 入参保持中性：续播项与非续播项（最近添加首项）都由调用方折算后传入，
/// 本件不感知进度与分集来源，避免兜底源一换就取到别条目的元数据。
class MovieMobileCinemaHero extends StatelessWidget {
  const MovieMobileCinemaHero({
    required this.title,
    required this.eyebrow,
    required this.primaryLabel,
    required this.onPlay,
    required this.onInfo,
    this.posterUrl,
    this.metaLine,
    this.badgeText,
    this.progress,
    super.key,
  });

  final String title;
  final String? posterUrl;

  /// 标题上方的等宽眉标：续播项是「继续观看 · 进度 · 剩余分钟」，
  /// 非续播项是样例的精选标注（`videoHeroFeatured · videoHeroMovie`）。
  final String eyebrow;

  /// 主按钮文案：有进度为「继续播放」，无进度为「立即播放」。
  final String primaryLabel;

  /// 元数据行（★ 评分 · 年份 · 时长 · 类型），由调用方从 hero 项自身的
  /// 影片元数据拼装；取不到时退化为分集标注，再取不到就不渲染该行。
  final String? metaLine;

  /// 右上角规格徽标（样例 cinema-badge：4K · HDR）。
  final String? badgeText;

  /// 底边 3px 播放进度条（0..1）；为空或不大于 0 时隐藏。
  final double? progress;

  final VoidCallback onPlay;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final photoPalette = MobileEnvPalette.dark;
    final viewport = MediaQuery.sizeOf(context);
    final shortLandscape =
        viewport.height <= 480 && viewport.width > viewport.height;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(viewport);
    final heroHeight =
        shortLandscape
            ? 250.0
            : isTablet
            ? (viewport.height * 0.34).clamp(256.0, 294.0)
            : 380.0;
    // 样例 .cinema-hero：高 380（矮横屏收紧至 250）、r26、KenBurns 缓移底图；文字与控制钮永远压在深渐变图面上。
    return SizedBox(
      height: heroHeight,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(isTablet ? 20 : 26),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (posterUrl != null)
              MobileKenBurns(
                // 签名 URL 的查询串每次刷新都会变：缓存键取不含查询串的路径，
                // 否则同一张题图每次进页都重新下载。
                child: CachedNetworkImage(
                  imageUrl: posterUrl!,
                  cacheKey: _posterCacheKey(posterUrl!),
                  fit: BoxFit.cover,
                  // 仅限宽度解码，避免双维度 exact 缩放拉伸剧照纵横比。
                  memCacheWidth: quantizedDecodeWidth(
                    logicalWidth: viewport.width,
                    devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                    max: 2560,
                  ),
                  errorWidget:
                      (_, _, _) => ColoredBox(color: photoPalette.stageSolid),
                ),
              )
            else
              ColoredBox(color: photoPalette.stageSolid),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.56),
                    Colors.black.withValues(alpha: 0.90),
                  ],
                  stops: const [0.15, 0.55, 1.0],
                ),
              ),
            ),
            // 点击 Hero 封面主体同样可进入详情页（实机走查反馈此前仅右下详情按钮可点）。
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: onInfo,
              ),
            ),
            if (badgeText != null && badgeText!.isNotEmpty)
              Positioned(
                right: 14,
                top: 14,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: MobileEnvBlur(
                    sigma: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: MovieOverlayColors.badgeFill,
                        borderRadius: BorderRadius.circular(8),
                        // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
                        border: Border.all(color: MovieOverlayColors.hairline),
                      ),
                      child: Text(
                        badgeText!,
                        style: _heroMonoStyle(
                          env: photoPalette,
                          size: AppTypography.labelMicro,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding:
                  isTablet
                      ? const EdgeInsets.fromLTRB(28, 14, 28, 24)
                      : const EdgeInsets.fromLTRB(22, 14, 22, 23),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eyebrow,
                    style: _heroMonoStyle(
                      env: photoPalette,
                      size: AppTypography.labelMicro,
                      // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
                      color: MovieOverlayColors.eyebrowOnImage,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _heroTitleStyle(
                      photoPalette,
                      fontSize:
                          isTablet
                              ? (viewport.width * 0.042).clamp(38.0, 50.0)
                              : 36.0,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (metaLine != null && metaLine!.isNotEmpty)
                    _HeroMetaText(metaLine: metaLine!, env: photoPalette),
                  const SizedBox(height: 15),
                  Wrap(
                    spacing: 9,
                    runSpacing: 8,
                    children: [
                      _HeroButton(
                        label: primaryLabel,
                        icon: OmniIcons.play,
                        iconFilled: true,
                        filled: true,
                        isTablet: isTablet,
                        onTap: onPlay,
                      ),
                      _HeroButton(
                        label: l10n.videoHeroInfo,
                        icon: OmniIcons.info,
                        isTablet: isTablet,
                        onTap: onInfo,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (progress != null && progress! > 0)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: LinearProgressIndicator(
                  value: progress!.clamp(0.0, 1.0),
                  minHeight: 3,
                  color:
                      isTablet
                          ? TabletV2Tokens.of(context).progAccent
                          : photoPalette.accent,
                  backgroundColor: MovieOverlayColors.hairline,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// hero 等宽眉标/徽标（样例 mono 10，字重 700/800）。
TextStyle _heroMonoStyle({
  required MobileEnvPalette env,
  required double size,
  Color? color,
  FontWeight weight = FontWeight.w700,
}) {
  return TextStyle(
    fontFamily: AppTypography.monoFamily,
    fontFamilyFallback: AppTypography.monoFamilyFallback,
    fontSize: size,
    letterSpacing: 1.5,
    height: 1.2,
    fontWeight: weight,
    color: color ?? env.ink,
  );
}

/// hero 标题：Instrument Serif 36（平板 38–50），样例 cinema-info h2。
TextStyle _heroTitleStyle(MobileEnvPalette env, {double fontSize = 36}) {
  return TextStyle(
    fontFamily: AppTypography.serifFamily,
    fontFamilyFallback: AppTypography.serifFamilyFallback,
    fontSize: fontSize,
    height: 1.05,
    fontWeight: FontWeight.w400,
    color: env.ink,
  );
}

/// hero 元数据行：单节点 Text.rich 保留整体文本匹配（★ 染金色）。
class _HeroMetaText extends StatelessWidget {
  const _HeroMetaText({required this.metaLine, required this.env});

  final String metaLine;
  final MobileEnvPalette env;

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontSize: AppTypography.bodySmall,
      height: 1.4,
      color: env.white70,
    );
    final starIndex = metaLine.indexOf('★');
    if (starIndex < 0) {
      return Text(
        metaLine,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }
    final prefix = metaLine.substring(0, starIndex);
    final suffix = metaLine.substring(starIndex + 1);
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          if (prefix.isNotEmpty) TextSpan(text: prefix),
          TextSpan(
            text: '★',
            style: baseStyle.copyWith(color: MovieOverlayColors.ratingGold),
          ),
          if (suffix.isNotEmpty) TextSpan(text: suffix),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// hero 动作钮：手机主钮米白实底深字，平板主钮对齐原型 `.mx-stage .mx-cta` 柔和粉彩填色（`btnAccent`）。
class _HeroButton extends ConsumerWidget {
  const _HeroButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.filled = false,
    this.iconFilled = false,
    this.isTablet = false,
  });

  final String label;
  final OmniIconsData icon;
  final VoidCallback onTap;
  final bool filled;
  final bool iconFilled;
  final bool isTablet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photoPalette = MobileEnvPalette.dark;
    final tb =
        isTablet
            ? TabletV2Tokens.of(
              context,
              accent: ref.watch(
                desktopAppearanceProvider.select((value) => value.accent),
              ),
            )
            : null;
    final fillColor =
        filled
            ? (tb?.btnAccent ?? photoPalette.buttonInk)
            : MovieOverlayColors.secondaryButtonFill;
    final foreground =
        filled
            ? (tb?.btnAccentInk ?? photoPalette.onButtonInk)
            : photoPalette.ink;
    final radius = isTablet ? 20.0 : 22.0;
    final button = Material(
      color: fillColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(
          // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
          color:
              filled
                  ? Colors.transparent
                  : MovieOverlayColors.secondaryButtonBorder,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: isTablet ? 40 : 43),
          padding: EdgeInsets.symmetric(
            horizontal: isTablet ? 18 : 17,
            vertical: isTablet ? 8 : 10,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OmniIcon(
                icon: icon,
                size: 16,
                color: foreground,
                filled: iconFilled,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: AppTypography.bodySmall,
                  fontWeight: FontWeight.w700,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (filled || LowPerfScope.disablesBlur(context)) {
      return button;
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: button,
      ),
    );
  }
}

/// 题图缓存键：去掉签名查询串，只保留路径。
String _posterCacheKey(String url) {
  final uri = Uri.tryParse(url);
  return uri == null ? url : uri.replace(query: '').toString();
}
