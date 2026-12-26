import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/app/theme/feature/music_colors.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/app/theme/feature/music_chrome_colors.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';

/// Music Deck 封面内容模型。
class MusicDeckCoverItem {
  const MusicDeckCoverItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.imageUrl,
    this.platform = MusicPlatform.local,
    this.overlayPlatformBadge = false,
    this.icon = Icons.album_rounded,
    this.actions = const <MusicDeckCoverAction>[],
  });

  final String id;
  final String title;
  final String subtitle;
  final String? imageUrl;
  final MusicPlatform platform;
  final bool overlayPlatformBadge;
  final IconData icon;
  final List<MusicDeckCoverAction> actions;
  final VoidCallback onTap;
}

/// 封面卡片提供的上下文操作。
class MusicDeckCoverAction {
  const MusicDeckCoverAction({
    required this.label,
    required this.icon,
    required this.onSelected,
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onSelected;
  final bool destructive;
}

/// 使用稳定正方形封面的自适应内容网格。
class MusicDeckCoverGrid extends StatelessWidget {
  const MusicDeckCoverGrid({
    required this.items,
    this.minTileWidth = 142,
    this.maxTileWidth = 196,
    this.emptyTitle,
    this.emptyMessage,
    this.leadingTile,
    super.key,
  });

  final List<MusicDeckCoverItem> items;
  final double minTileWidth;
  final double maxTileWidth;

  /// 空态标题；为空且 items 为空时保持原状（零高度网格）。
  final String? emptyTitle;
  final String? emptyMessage;

  /// 网格首格前置卡片（如托管歌单的虚线「新建歌单」卡 `.mu-new`）。
  final Widget? leadingTile;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty && leadingTile == null && emptyTitle != null) {
      return _CoverGridEmpty(title: emptyTitle!, message: emptyMessage);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 800.0;
        final hosted = MobileShellScope.isHosted(context);
        final isTablet = ResponsiveBreakpoints.isTabletViewport(
          MediaQuery.sizeOf(context),
        );
        final effectiveMinTile = isTablet ? 180.0 : minTileWidth;
        final effectiveGap = isTablet ? 22.0 : 18.0;
        final minCols = hosted ? 2 : 1;
        final columns = (width / (effectiveMinTile + effectiveGap))
            .floor()
            .clamp(minCols, 8);
        final columnWidth = (width - (columns - 1) * effectiveGap) / columns;
        final textScale = MediaQuery.textScalerOf(
          context,
        ).scale(1.0).clamp(1.0, 1.6);
        final captionReserve = (54.0 * textScale).ceilToDouble();
        return GridView.builder(
          // 桌面态卡片已带播放条避让，仅留小余量；紧凑态保留完整避让。
          padding: EdgeInsets.only(
            bottom:
                MobileShellScope.isHosted(context) ||
                        MediaQuery.sizeOf(context).width < 760
                    ? 112
                    : 24,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: effectiveGap,
            mainAxisSpacing: isTablet ? 28 : 22,
            mainAxisExtent: columnWidth + captionReserve,
          ),
          itemCount: items.length + (leadingTile != null ? 1 : 0),
          itemBuilder: (context, index) {
            if (leadingTile != null) {
              if (index == 0) {
                return leadingTile!;
              }
              return _MusicDeckCoverTile(item: items[index - 1]);
            }
            return _MusicDeckCoverTile(item: items[index]);
          },
        );
      },
    );
  }
}

/// 封面网格空态：与曲目列表空态同构的图标 + 标题 + 说明。
class _CoverGridEmpty extends StatelessWidget {
  const _CoverGridEmpty({required this.title, this.message});

  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.library_music_outlined,
              size: 44,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 横向浏览少量封面内容的内容架。
class MusicDeckCoverShelf extends StatelessWidget {
  const MusicDeckCoverShelf({
    required this.items,
    this.itemWidth = 142,
    super.key,
  });

  final List<MusicDeckCoverItem> items;
  final double itemWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: itemWidth + 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (context, index) => const SizedBox(width: 16),
        itemBuilder: (context, index) {
          return SizedBox(
            width: itemWidth,
            child: _MusicDeckCoverTile(item: items[index]),
          );
        },
      ),
    );
  }
}

class _MusicDeckCoverTile extends StatefulWidget {
  const _MusicDeckCoverTile({required this.item});

  final MusicDeckCoverItem item;

  @override
  State<_MusicDeckCoverTile> createState() => _MusicDeckCoverTileState();
}

class _MusicDeckCoverTileState extends State<_MusicDeckCoverTile> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final platform = Theme.of(context).platform;
    final hosted = MobileShellScope.isHosted(context);
    final mobile =
        hosted ||
        platform == TargetPlatform.android ||
        platform == TargetPlatform.iOS;
    final actionsVisible = !mobile && item.actions.isNotEmpty;
    final sourceLabel =
        item.platform == MusicPlatform.local
            ? ''
            : musicDeckSourceLabel(AppLocalizations.of(context), item.platform);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tb = hosted && isTablet ? TabletV2Tokens.of(context) : null;
    final coverRadius = mobile ? (isTablet ? 14.0 : 18.0) : 6.0;
    return Semantics(
      button: true,
      label: [
        item.title,
        item.subtitle,
        if (item.platform != MusicPlatform.local) sourceLabel,
      ].join(', '),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: item.onTap,
          onLongPress:
              mobile && item.actions.isNotEmpty
                  ? () => _showMobileActions(context)
                  : null,
          onFocusChange: (value) => setState(() => _focused = value),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: AnimatedScale(
                  scale: _hovered ? 1.018 : 1,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MusicDeckArtwork(
                        title: item.title,
                        imageUrl: item.imageUrl,
                        icon: item.icon,
                        borderRadius: coverRadius,
                      ),
                      if (item.overlayPlatformBadge &&
                          item.platform != MusicPlatform.local)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: MusicDeckSourceBadge(
                            platform: item.platform,
                            overlay: true,
                          ),
                        ),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: AnimatedOpacity(
                          opacity: _hovered ? 1 : 0,
                          duration: const Duration(milliseconds: 150),
                          alwaysIncludeSemantics: true,
                          child: DecoratedBox(
                            decoration: const BoxDecoration(
                              color: MusicChromeColors.goldBorder,
                              shape: BoxShape.circle,
                            ),
                            child: const SizedBox.square(
                              dimension: 34,
                              child: Icon(
                                Icons.arrow_forward_rounded,
                                size: 17,
                                color: MusicChromeColors.coverCardBg,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (actionsVisible)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: IgnorePointer(
                            ignoring: !_hovered && !_focused,
                            child: AnimatedOpacity(
                              opacity: _hovered || _focused ? 1 : 0,
                              duration: const Duration(milliseconds: 140),
                              alwaysIncludeSemantics: true,
                              child: _buildDesktopActions(context),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 9),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color:
                      tb != null
                          ? tb.canvasInk
                          : hosted
                          ? context.env.ink
                          : context.musicColors.onSurface,
                  fontSize: AppTypography.bodyLarge,
                  fontWeight: FontWeight.w700,
                  shadows: tb?.canvasShadows,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color:
                            tb != null
                                ? tb.canvasMuted
                                : hosted
                                ? context.env.inkMuted
                                : context.musicColors.onSurfaceVariant,
                        fontSize: AppTypography.bodySmall,
                        shadows: tb?.canvasShadows,
                      ),
                    ),
                  ),
                  if (item.platform != MusicPlatform.local &&
                      !item.overlayPlatformBadge) ...[
                    const SizedBox(width: 6),
                    MusicDeckSourceBadge(platform: item.platform),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopActions(BuildContext context) {
    final l10n = MaterialLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.musicColors.surfaceContainerHigh,
        shape: BoxShape.circle,
        border: Border.all(color: context.musicColors.outline),
      ),
      child: PopupMenuButton<int>(
        tooltip: l10n.showMenuTooltip,
        padding: EdgeInsets.zero,
        icon: const Icon(Icons.more_horiz_rounded, size: 19),
        onSelected: (index) => widget.item.actions[index].onSelected(),
        itemBuilder:
            (context) => [
              for (var index = 0; index < widget.item.actions.length; index++)
                PopupMenuItem<int>(
                  value: index,
                  child: _ActionLabel(action: widget.item.actions[index]),
                ),
            ],
      ),
    );
  }

  Future<void> _showMobileActions(BuildContext context) {
    final ambience = MobileSheetAmbience.capture(context);
    return showMobileModalSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: ambience.wrap(
              Builder(
                builder: (ctx) {
                  final env = ctx.env;
                  return ClipRRect(
                    borderRadius: mobileSheetBorderRadius(ctx),
                    child: Material(
                      color: env.sheetSolid,
                      child: SafeArea(
                        top: false,
                        bottom: !isMobileTabletModal(ctx),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const MobileSheetDragHandle(
                                topMargin: 10,
                                bottomMargin: 4,
                              ),
                              MobileSheetTitleBar(title: widget.item.title),
                              Divider(height: 1, color: env.line09),
                              for (final action in widget.item.actions)
                                ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                  leading: Icon(
                                    action.icon,
                                    color:
                                        action.destructive
                                            ? env.statusDanger
                                            : env.ink,
                                  ),
                                  title: Text(
                                    action.label,
                                    style: TextStyle(
                                      color:
                                          action.destructive
                                              ? env.statusDanger
                                              : env.ink,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  onTap: () {
                                    Navigator.of(sheetContext).pop();
                                    action.onSelected();
                                  },
                                ),
                            ],
                          ),
                        ),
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

class _ActionLabel extends StatelessWidget {
  const _ActionLabel({required this.action});

  final MusicDeckCoverAction action;

  @override
  Widget build(BuildContext context) {
    final color =
        action.destructive
            ? MusicChromeColors.brandRed
            : MusicChromeColors.actionBarBg;
    return Row(
      children: [
        Icon(action.icon, size: 18, color: color),
        const SizedBox(width: 10),
        Text(action.label, style: TextStyle(color: color)),
      ],
    );
  }
}
