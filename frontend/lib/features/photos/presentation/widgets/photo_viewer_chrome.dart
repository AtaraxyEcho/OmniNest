import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/photos_colors.dart';
import 'package:omninest/app/theme/feature/photos_chrome_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_palette.dart';
import 'package:omninest/features/photos/domain/photo.dart';

/// 详情页顶部栏：设计稿 PhotoViewer 样式的半透明浮层。
class PhotoViewerTopBar extends StatelessWidget {
  const PhotoViewerTopBar({
    super.key,
    required this.photo,
    required this.onClose,
    required this.onToggleFavorite,
    required this.onDelete,
    required this.onToggleInfo,
    required this.onAddToAlbum,
    required this.onEdit,
    this.onRotate,
    required this.onSlideshow,
    required this.onDownload,
    required this.onShare,
    required this.showInfo,
    required this.compact,
    this.countText,
  });

  final PhotoItem photo;
  final VoidCallback onClose;
  final VoidCallback onToggleFavorite;
  final VoidCallback onDelete;
  final VoidCallback onToggleInfo;
  final VoidCallback onAddToAlbum;
  final VoidCallback onEdit;
  final VoidCallback? onRotate;
  final VoidCallback onSlideshow;
  final VoidCallback onDownload;
  final VoidCallback onShare;
  final bool showInfo;
  final bool compact;

  /// 当前位置计数（如 3 / 24）；紧凑档提供时替换日期行（信息减法）。
  final String? countText;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barColor =
        isDark
            ? Colors.black.withValues(alpha: 0.38)
            : context.photosColors.surfaceContainer.withValues(alpha: 0.92);
    final iconColor =
        isDark
            ? Colors.white.withValues(alpha: 0.70)
            : context.photosColors.onSurfaceVariant;
    final activeColor = context.frameColors.accent;
    final titleColor =
        isDark
            ? Colors.white.withValues(alpha: 0.90)
            : context.photosColors.onSurface;
    final dateColor =
        isDark
            ? Colors.white.withValues(alpha: 0.50)
            : context.photosColors.onSurfaceVariant;
    final centerTitle =
        photo.locationDisplay(preferZh: _isZhLocale(context)) ?? photo.title;
    final date = photo.dateTaken ?? photo.createdAt;

    // 装饰面铺满含状态栏，SafeArea 只避让内容，避免顶栏与系统栏断层。
    return DecoratedBox(
      decoration: BoxDecoration(
        color: barColor,
        border:
            isDark
                ? null
                : Border(
                  bottom: BorderSide(
                    color: context.photosColors.outlineVariant.withValues(
                      alpha: 0.32,
                    ),
                  ),
                ),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                IconButton(
                  tooltip: AppLocalizations.of(context).coreClose,
                  onPressed: onClose,
                  icon: Icon(Icons.close_rounded, color: iconColor),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        centerTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: titleColor,
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (compact && countText != null)
                        Text(
                          countText != null && date != null
                              ? '$countText · ${viewerShortDate(date)}'
                              : countText!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: dateColor,
                            fontSize: AppTypography.labelSmall,
                          ),
                        )
                      else if (date != null)
                        Text(
                          viewerShortDate(date),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: dateColor,
                            fontSize: AppTypography.labelSmall,
                          ),
                        ),
                    ],
                  ),
                ),
                // 紧凑档：溢出菜单收编为底部动作行，头部仅留幻灯片直达。
                if (compact)
                  IconButton(
                    tooltip: AppLocalizations.of(context).photosSlideshow,
                    onPressed: onSlideshow,
                    icon: Icon(
                      Icons.play_arrow_rounded,
                      color: iconColor,
                      size: 22,
                    ),
                    visualDensity: VisualDensity.compact,
                  )
                else ...[
                  IconButton(
                    tooltip:
                        photo.favorite
                            ? AppLocalizations.of(context).photosUnfavorite
                            : AppLocalizations.of(context).photosFavorite,
                    onPressed: onToggleFavorite,
                    icon: Icon(
                      photo.favorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: photo.favorite ? activeColor : iconColor,
                      size: 20,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  // Heart/Share/Download 前置组与设计稿（幻灯片顶栏）一致。
                  IconButton(
                    tooltip: AppLocalizations.of(context).photosSharePhoto,
                    onPressed: onShare,
                    icon: Icon(
                      Icons.share_outlined,
                      color: iconColor,
                      size: 20,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: AppLocalizations.of(context).photosDownloadPhoto,
                    onPressed: onDownload,
                    icon: Icon(
                      Icons.download_outlined,
                      color: iconColor,
                      size: 20,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  if (!photo.isVideo)
                    IconButton(
                      tooltip: AppLocalizations.of(context).photosEdit,
                      onPressed: onEdit,
                      icon: Icon(
                        Icons.edit_outlined,
                        color: iconColor,
                        size: 20,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (!photo.isVideo && onRotate != null)
                    IconButton(
                      tooltip: AppLocalizations.of(context).photosRotate,
                      onPressed: onRotate,
                      icon: Icon(
                        Icons.rotate_right_rounded,
                        color: iconColor,
                        size: 20,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  IconButton(
                    tooltip: AppLocalizations.of(context).photosSlideshow,
                    onPressed: onSlideshow,
                    icon: Icon(
                      Icons.play_arrow_rounded,
                      color: iconColor,
                      size: 22,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: AppLocalizations.of(context).photosAddToAlbum,
                    onPressed: onAddToAlbum,
                    icon: Icon(
                      Icons.create_new_folder_outlined,
                      color: iconColor,
                      size: 20,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip:
                        showInfo
                            ? AppLocalizations.of(context).photosHideInfo
                            : AppLocalizations.of(context).photosShowInfo,
                    onPressed: onToggleInfo,
                    icon: Icon(
                      Icons.info_outline_rounded,
                      color: showInfo ? activeColor : iconColor,
                      size: 20,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    tooltip: AppLocalizations.of(context).photosDelete,
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: iconColor,
                      size: 20,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

bool _isZhLocale(BuildContext context) {
  return Localizations.localeOf(context).languageCode == 'zh';
}

String viewerShortDate(DateTime date) {
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

/// 紧凑档底部动作行（样例 photo-actions）：心/分享/下载/编辑/加相册/
/// 信息/删除 七钮，玻璃渐变横贯底部，替代原溢出菜单。
class PhotoViewerBottomActions extends StatelessWidget {
  const PhotoViewerBottomActions({
    super.key,
    required this.photo,
    required this.onToggleFavorite,
    required this.onShare,
    required this.onDownload,
    required this.onEdit,
    this.onRotate,
    required this.onAddToAlbum,
    required this.onToggleInfo,
    required this.onDelete,
    required this.showInfo,
  });

  final PhotoItem photo;
  final VoidCallback onToggleFavorite;
  final VoidCallback onShare;
  final VoidCallback onDownload;
  final VoidCallback onEdit;
  final VoidCallback? onRotate;
  final VoidCallback onAddToAlbum;
  final VoidCallback onToggleInfo;
  final VoidCallback onDelete;
  final bool showInfo;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTablet =
        MediaQuery.sizeOf(context).width >=
        ResponsiveBreakpoints.tabletRailStart;
    final iconColor =
        isDark
            ? Colors.white.withValues(alpha: 0.78)
            : context.photosColors.onSurfaceVariant;
    final activeColor = context.frameColors.accent;
    final l10n = AppLocalizations.of(context);
    final actionRow = Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        IconButton(
          tooltip: photo.favorite ? l10n.photosUnfavorite : l10n.photosFavorite,
          onPressed: onToggleFavorite,
          icon: Icon(
            photo.favorite
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            color: photo.favorite ? activeColor : iconColor,
            size: 22,
          ),
        ),
        IconButton(
          tooltip: l10n.photosSharePhoto,
          onPressed: onShare,
          icon: Icon(Icons.share_outlined, color: iconColor, size: 22),
        ),
        IconButton(
          tooltip: l10n.photosDownloadPhoto,
          onPressed: onDownload,
          icon: Icon(Icons.download_outlined, color: iconColor, size: 22),
        ),
        if (!photo.isVideo && onRotate != null)
          IconButton(
            tooltip: l10n.photosRotate,
            onPressed: onRotate,
            icon: Icon(Icons.rotate_right_rounded, color: iconColor, size: 22),
          ),
        IconButton(
          tooltip: l10n.photosAddToAlbum,
          onPressed: onAddToAlbum,
          icon: Icon(
            Icons.create_new_folder_outlined,
            color: iconColor,
            size: 22,
          ),
        ),
        IconButton(
          tooltip: showInfo ? l10n.photosHideInfo : l10n.photosShowInfo,
          onPressed: onToggleInfo,
          icon: Icon(
            Icons.info_outline_rounded,
            color: showInfo ? activeColor : iconColor,
            size: 22,
          ),
        ),
        IconButton(
          tooltip: l10n.photosDelete,
          onPressed: onDelete,
          icon: Icon(Icons.delete_outline_rounded, color: iconColor, size: 22),
        ),
      ],
    );
    if (isTablet) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: MobileEnvBlur(
                  sigma: 20,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color:
                          isDark
                              ? MobileEnvPalette.dark.stageSolid.withValues(
                                alpha: 0.55,
                              )
                              : context.photosColors.surfaceContainer
                                  .withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color:
                            isDark
                                ? MobileEnvPalette.dark.line12
                                : context.photosColors.outlineVariant,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: actionRow,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors:
              isDark
                  ? [Colors.transparent, Colors.black.withValues(alpha: 0.55)]
                  : [
                    Colors.transparent,
                    context.photosColors.surfaceContainer.withValues(
                      alpha: 0.92,
                    ),
                  ],
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: actionRow,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Frame 查看器左右切换按钮：44px 圆形、半透明底、白色线形图标（样例 photo-nav）。
class PhotoViewerArrowButton extends StatelessWidget {
  const PhotoViewerArrowButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.alignRight,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool alignRight;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scrim =
        isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.black.withValues(alpha: 0.35);
    final border =
        isDark
            ? Colors.white.withValues(alpha: 0.24)
            : Colors.white.withValues(alpha: 0.10);
    final iconColor =
        isDark
            ? Colors.white.withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.88);
    return Positioned.fill(
      child: Align(
        alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Material(
            color: scrim,
            shape: CircleBorder(side: BorderSide(color: border)),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Tooltip(
                message: tooltip,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(icon, size: 22, color: iconColor),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 托管查看器舞台底色（样例 `.photo-viewer` 的 #050807 实底）。
const Color photoViewerHostedStageColor = FramePalette.stage;

/// 托管查看器横幅（样例 photo-viewer > header）：关闭圆钮 + 居中的
/// 地名与「N of M · 时间」副题 + 幻灯片直达圆钮。
class PhotoViewerHostedHeader extends StatelessWidget {
  const PhotoViewerHostedHeader({
    required this.title,
    required this.subtitle,
    required this.onBack,
    required this.onSlideshow,
    this.rightInset = 0.0,
    super.key,
  });

  final String title;

  /// 已本地化的位置与拍摄时间组合文案。
  final String subtitle;
  final VoidCallback onBack;
  final VoidCallback onSlideshow;

  /// 平板横屏右侧抽屉展开时的内部让位边距（保持外层渐变全宽无缝）。
  final double rightInset;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
    if (isTablet) {
      final topSafe = MediaQuery.paddingOf(context).top;
      final solid = LowPerfScope.isSolidSurface(context);
      const textShadows = <Shadow>[
        Shadow(
          color: PhotosChromeColors.shadow66,
          blurRadius: 8,
          offset: Offset(0, 1),
        ),
      ];
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              MobileEnvPalette.dark.stage.withValues(alpha: 0.62),
              Colors.transparent,
            ],
          ),
        ),
        child: AnimatedPadding(
          duration: MotionToken.reduced(context, MotionToken.sheetEnter),
          curve: MotionToken.curve,
          padding: EdgeInsets.fromLTRB(
            20,
            topSafe > 0 ? topSafe + 10 : 18,
            20 + rightInset,
            12,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // 顶部操作区可用宽充裕时右侧展示「播放图标 + 幻灯片」轻透玻璃胶囊，窄幅自动收拢为圆钮。
              final showSlideshowLabel = constraints.maxWidth >= 520;
              final sideReserve = showSlideshowLabel ? 124.0 : 56.0;
              return SizedBox(
                height: 40,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _ViewerHeaderGlassButton(
                        tooltip: l10n.coreClose,
                        solid: solid,
                        onTap: onBack,
                        child: const OmniIcon(
                          icon: OmniIcons.close,
                          size: 17,
                          color: PhotosChromeColors.whiteEB,
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: sideReserve),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: MobileEnvPalette.dark.ink,
                              fontSize: AppTypography.bodyLarge,
                              fontWeight: FontWeight.w600,
                              height: 1.18,
                              shadows: textShadows,
                            ),
                          ),
                          if (subtitle.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: MobileEnvPalette.dark.inkMuted,
                                fontSize: AppTypography.labelSmall,
                                height: 1.15,
                                shadows: textShadows,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _ViewerHeaderGlassButton(
                        tooltip: l10n.photosSlideshow,
                        solid: solid,
                        pillLabel:
                            showSlideshowLabel ? l10n.photosSlideshow : null,
                        onTap: onSlideshow,
                        child: Padding(
                          padding: EdgeInsets.only(
                            left: showSlideshowLabel ? 0.0 : 2.0,
                          ),
                          child: OmniIcon(
                            icon: OmniIcons.play,
                            size: showSlideshowLabel ? 13 : 15,
                            filled: true,
                            color: PhotosChromeColors.whiteEB,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black.withValues(alpha: 0.72), Colors.transparent],
        ),
      ),
      child: MobileModuleHeader(
        title: title,
        subtitle: subtitle,
        backTooltip: l10n.coreClose,
        horizontalPadding: 14.0,
        onBack: onBack,
        actions: [
          MobileGlassIconButton(
            tooltip: l10n.photosSlideshow,
            vector: OmniIcons.play,
            onPressed: onSlideshow,
          ),
        ],
      ),
    );
  }
}

/// 托管查看器动作行（样例 `.photo-actions`）：7 个 48 玻璃圆钮居中排布，
/// 手机宽度横向滚动，平板（≥700）收拢为居中的磨砂胶囊底栏。
class PhotoViewerHostedActions extends StatelessWidget {
  const PhotoViewerHostedActions({
    required this.photo,
    required this.onToggleFavorite,
    required this.onShare,
    required this.onDownload,
    required this.onEdit,
    this.onRotate,
    required this.onAddToAlbum,
    required this.onToggleInfo,
    required this.onDelete,
    required this.showInfo,
    super.key,
  });

  final PhotoItem photo;
  final VoidCallback onToggleFavorite;
  final VoidCallback onShare;
  final VoidCallback onDownload;
  final VoidCallback onEdit;
  final VoidCallback? onRotate;
  final VoidCallback onAddToAlbum;
  final VoidCallback onToggleInfo;
  final VoidCallback onDelete;
  final bool showInfo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vp = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(vp);
    // 原型 photos.css:204-208 & PhotoViewer.tsx:169-203：统一使用线性矢量 OmniIcons，矮横屏收缩 44px 并避让刘海。
    final shortLandscape = vp.height <= 480 && vp.width > vp.height;
    final actions = <Widget>[
      _HostedViewerActionButton(
        vector: OmniIcons.heart,
        filled: photo.favorite,
        tooltip: photo.favorite ? l10n.photosUnfavorite : l10n.photosFavorite,
        active: photo.favorite,
        activeColor: PhotosChromeColors.likedCoral,
        borderless: true,
        compact: shortLandscape,
        onTap: onToggleFavorite,
      ),
      _HostedViewerActionButton(
        vector: OmniIcons.share,
        tooltip: l10n.photosSharePhoto,
        borderless: true,
        compact: shortLandscape,
        onTap: onShare,
      ),
      _HostedViewerActionButton(
        vector: OmniIcons.download,
        tooltip: l10n.photosDownloadPhoto,
        borderless: true,
        compact: shortLandscape,
        onTap: onDownload,
      ),
      _HostedViewerActionButton(
        vector: OmniIcons.plus,
        tooltip: l10n.photosAddToAlbum,
        borderless: true,
        compact: shortLandscape,
        onTap: onAddToAlbum,
      ),
      if (!photo.isVideo)
        _HostedViewerActionButton(
          vector: OmniIcons.edit,
          tooltip: l10n.photosEdit,
          borderless: true,
          compact: shortLandscape,
          onTap: onEdit,
        ),
      if (!photo.isVideo && onRotate != null)
        _HostedViewerActionButton(
          vector: OmniIcons.rotate,
          tooltip: l10n.photosRotate,
          borderless: true,
          compact: shortLandscape,
          onTap: onRotate!,
        ),
      _HostedViewerActionButton(
        vector: OmniIcons.info,
        tooltip: showInfo ? l10n.photosHideInfo : l10n.photosShowInfo,
        active: showInfo,
        borderless: true,
        compact: shortLandscape,
        onTap: onToggleInfo,
      ),
      _HostedViewerActionButton(
        vector: OmniIcons.trash,
        tooltip: l10n.photosDelete,
        isDanger: true,
        borderless: true,
        compact: shortLandscape,
        onTap: onDelete,
      ),
    ];

    if (isTablet) {
      final solid = LowPerfScope.isSolidSurface(context);
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(30),
                child: MobileEnvBlur(
                  sigma: solid ? 0 : 20,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: MobileEnvPalette.dark.stageSolid.withValues(
                        alpha: solid ? 0.96 : 0.72,
                      ),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: MobileEnvPalette.dark.line15),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: actions,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      // 样例动作行不实铺底栏，靠底部渐变把照片与钮群分层。
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [FramePalette.stageFadeStart, FramePalette.stageFadeEnd],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // 8 枚 48dp 按钮最小宽 384dp，在 360-390dp 竖屏手机上包一层水平滚动防溢出，
              // 宽屏则以 minWidth 铺满保持均匀分布。
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: actions,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 平板查看器顶部轻透玻璃动作钮（关闭圆钮 / 幻灯片胶囊共用）：
/// 采用真实 `MobileEnvBlur` 通透玻璃、克制高光细边与悬停/按压微反馈，取代旧版浑浊暗块。
class _ViewerHeaderGlassButton extends StatefulWidget {
  const _ViewerHeaderGlassButton({
    required this.tooltip,
    required this.solid,
    required this.onTap,
    required this.child,
    this.pillLabel,
  });

  final String tooltip;
  final bool solid;
  final VoidCallback onTap;
  final Widget child;
  final String? pillLabel;

  @override
  State<_ViewerHeaderGlassButton> createState() =>
      _ViewerHeaderGlassButtonState();
}

class _ViewerHeaderGlassButtonState extends State<_ViewerHeaderGlassButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isPill = widget.pillLabel != null && widget.pillLabel!.isNotEmpty;
    final duration = MotionToken.reduced(context, MotionToken.fast);
    final fillColor =
        widget.solid
            ? PhotosChromeColors.tabletDrawerSolidFill.withValues(
              alpha: _hovered ? 0.96 : 0.88,
            )
            : Colors.black.withValues(alpha: _hovered ? 0.50 : 0.36);
    final borderColor =
        _hovered
            ? PhotosChromeColors.tabletDrawerRim
            : PhotosChromeColors.white14;
    final radius = BorderRadius.circular(999);

    // 胶囊态严禁给 AnimatedContainer 设 alignment 且 width: null，否则 Flutter 会将其
    // 撑满整条顶栏宽度并与标题、关闭钮重叠；用 Center(widthFactor: 1) 让胶囊紧贴内容伸缩。
    final body = AnimatedContainer(
      duration: duration,
      curve: MotionToken.curve,
      height: 40,
      width: isPill ? null : 40,
      padding:
          isPill ? const EdgeInsets.fromLTRB(13, 0, 15, 0) : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: radius,
        border: Border.all(color: borderColor),
      ),
      alignment: isPill ? null : Alignment.center,
      child:
          isPill
              ? Center(
                widthFactor: 1.0,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    widget.child,
                    const SizedBox(width: 7),
                    Text(
                      widget.pillLabel!,
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(
                        color: PhotosChromeColors.whiteEB,
                        fontSize: AppTypography.labelSmall,
                        fontWeight: FontWeight.w600,
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              )
              : widget.child,
    );

    final glass = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow:
            widget.solid
                ? null
                : const <BoxShadow>[
                  BoxShadow(
                    color: PhotosChromeColors.shadow66,
                    blurRadius: 16,
                    spreadRadius: -4,
                    offset: Offset(0, 4),
                  ),
                ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child:
            widget.solid
                ? body
                : MobileEnvBlur(sigma: 18, saturation: 1.35, child: body),
      ),
    );

    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        label: widget.tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onTap,
            child: AnimatedScale(
              scale: _pressed ? 0.94 : 1.0,
              duration: duration,
              curve: MotionToken.curve,
              child: glass,
            ),
          ),
        ),
      ),
    );
  }
}

/// 托管动作行圆钮：样例 `.icon-button` 48 圆（矮横屏 44）+ 线性矢量图标；激活项与危险项按原型着色。
class _HostedViewerActionButton extends StatelessWidget {
  const _HostedViewerActionButton({
    required this.vector,
    required this.tooltip,
    required this.onTap,
    this.filled = false,
    this.active = false,
    this.activeColor,
    this.isDanger = false,
    this.borderless = false,
    this.compact = false,
  });

  final OmniIconsData vector;
  final bool filled;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;
  final Color? activeColor;
  final bool isDanger;
  final bool borderless;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final resolvedActive = activeColor ?? context.env.accent;
    final foreground =
        isDanger
            ? PhotosChromeColors.dangerCoral
            : active
            ? resolvedActive
            : MobileEnvPalette.dark.ink;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final buttonSize = compact ? 42.0 : (isTablet ? 50.0 : 48.0);
    final bgColor =
        borderless ? Colors.transparent : MobileEnvPalette.dark.iconButtonGlass;
    final borderColor =
        active
            ? resolvedActive.withValues(alpha: 0.45)
            : MobileEnvPalette.dark.line10;
    return SizedBox.square(
      dimension: buttonSize,
      child: Tooltip(
        message: tooltip,
        child: IconButton(
          onPressed: onTap,
          // 激活态（已收藏/面板展开）必须进入无障碍语义，仅换颜色读屏用户无法感知。
          isSelected: active,
          icon: OmniIcon(
            icon: vector,
            size: 21,
            color: foreground,
            filled: filled,
          ),
          style: IconButton.styleFrom(
            backgroundColor: bgColor,
            foregroundColor: foreground,
            shape: const CircleBorder(),
            side: borderless ? BorderSide.none : BorderSide(color: borderColor),
            minimumSize: Size.square(buttonSize),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ),
    );
  }
}
