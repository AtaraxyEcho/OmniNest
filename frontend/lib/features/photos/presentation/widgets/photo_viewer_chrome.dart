import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/photos_colors.dart';
import 'package:omninest/app/theme/feature/photos_chrome_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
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
    super.key,
  });

  final String title;

  /// 已本地化的位置与拍摄时间组合文案。
  final String subtitle;
  final VoidCallback onBack;
  final VoidCallback onSlideshow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
    if (isTablet) {
      final topSafe = MediaQuery.paddingOf(context).top;
      final solid = LowPerfScope.isSolidSurface(context);
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              MobileEnvPalette.dark.stage.withValues(alpha: 0.54),
              Colors.transparent,
            ],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            topSafe > 0 ? topSafe + 10 : 18,
            20,
            10,
          ),
          child: Row(
            children: [
              _HostedViewerActionButton(
                vector: OmniIcons.close,
                tooltip: l10n.coreClose,
                compact: true,
                elevatedGlass: true,
                onTap: onBack,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: MobileEnvBlur(
                      sigma: solid ? 0 : 20,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: MobileEnvPalette.dark.stageSolid.withValues(
                            alpha: solid ? 0.92 : 0.72,
                          ),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: MobileEnvPalette.dark.line15,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: MobileEnvPalette.dark.ink,
                                fontSize: AppTypography.bodyMedium,
                                fontWeight: FontWeight.w600,
                                height: 1.15,
                              ),
                            ),
                            if (subtitle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: MobileEnvPalette.dark.inkMuted,
                                  fontSize: AppTypography.labelSmall,
                                  height: 1.1,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              _HostedViewerActionButton(
                vector: OmniIcons.play,
                tooltip: l10n.photosSlideshow,
                compact: true,
                elevatedGlass: true,
                onTap: onSlideshow,
              ),
            ],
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
    this.elevatedGlass = false,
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
  final bool elevatedGlass;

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
        borderless
            ? Colors.transparent
            : (elevatedGlass
                ? MobileEnvPalette.dark.stageSolid.withValues(alpha: 0.72)
                : MobileEnvPalette.dark.iconButtonGlass);
    final borderColor =
        active
            ? resolvedActive.withValues(alpha: 0.45)
            : (elevatedGlass
                ? MobileEnvPalette.dark.line15
                : MobileEnvPalette.dark.line10);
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
            size: elevatedGlass ? 19 : 21,
            color: foreground,
            filled: filled,
          ),
          style: IconButton.styleFrom(
            backgroundColor: bgColor,
            foregroundColor: foreground,
            side: borderless ? BorderSide.none : BorderSide(color: borderColor),
            minimumSize: Size.square(buttonSize),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ),
    );
  }
}
