part of 'file_browser_page.dart';

/// 单行工具入口（原型 `.tool-shortcuts > button`：58 高 r15 卡面 +
/// 酸绿首图标 + 名称/说明 + 弱化箭头）。
class _HomeToolShortcutRow extends StatelessWidget {
  const _HomeToolShortcutRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
    this.hairline = false,
  });

  final OmniIconsData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;
  final bool hairline;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return MobilePressable(
      semanticLabel: title,
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: hairline ? 64 : 58),
        padding: EdgeInsets.symmetric(
          horizontal: hairline ? 2 : 12,
          vertical: hairline ? 10 : 8,
        ),
        decoration:
            hairline
                ? BoxDecoration(
                  border: Border(bottom: BorderSide(color: env.line07)),
                )
                : BoxDecoration(
                  color: env.surfaceTint,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: env.line07),
                ),
        child: Row(
          children: [
            if (hairline)
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color:
                      BackdropVisualScope.of(
                            context,
                          ).isLightGlassOverDarkWallpaper(
                            env,
                            solidSurface: LowPerfScope.isSolidSurface(context),
                          )
                          ? MobileEnvPalette.dark.line15
                          : env.surfaceTint,
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: OmniIcon(
                  icon: icon,
                  size: 18,
                  color:
                      BackdropVisualScope.of(
                            context,
                          ).isLightGlassOverDarkWallpaper(
                            env,
                            solidSurface: LowPerfScope.isSolidSurface(context),
                          )
                          ? MobileEnvPalette.dark.accent
                          : env.accentInk,
                ),
              )
            else
              OmniIcon(
                icon: icon,
                size: 18,
                color:
                    BackdropVisualScope.of(
                          context,
                        ).isLightGlassOverDarkWallpaper(
                          env,
                          solidSurface: LowPerfScope.isSolidSurface(context),
                        )
                        ? MobileEnvPalette.dark.accent
                        : env.accentInk,
              ),
            const SizedBox(width: 11),
            Expanded(
              child: Builder(
                builder: (context) {
                  final solidSurface = LowPerfScope.isSolidSurface(context);
                  final backdropVisual = BackdropVisualScope.of(context);
                  final titleInk = backdropVisual.l1CardInk(
                    env,
                    solidSurface: solidSurface,
                  );
                  final detailInk = backdropVisual.l1CardMutedInk(
                    env,
                    solidSurface: solidSurface,
                  );
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w600,
                          color: titleInk,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTypography.labelMicro,
                          color: detailInk,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(width: 11),
            OmniIcon(
              icon: OmniIcons.chevron,
              size: 16,
              color: BackdropVisualScope.of(context).l1CardMutedInk(
                env,
                solidSurface: LowPerfScope.isSolidSurface(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 目录原地展开态的可点击面包屑栏（对齐原型 Files.tsx 面包屑交互）：
/// 展示 `根目录 > 子目录 A > 子目录 B`，点击任意层级直接跳转。
class _InlineGoUpBar extends StatelessWidget {
  const _InlineGoUpBar({required this.state, required this.controller});

  final FileBrowserState state;
  final FileBrowserController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropVisual = BackdropVisualScope.of(context);
    final panelFill = backdropVisual.workspaceSurfaceFill(
      env,
      solidSurface: solidSurface,
    );
    final panelBorder = backdropVisual.workspaceSurfaceBorder(
      env,
      solidSurface: solidSurface,
    );
    final crystal = backdropVisual.isLightGlassOverDarkWallpaper(
      env,
      solidSurface: solidSurface,
    );
    final rootInk = crystal ? MobileEnvPalette.dark.accent : env.accentInk;
    final crumbActiveInk = backdropVisual.l1CardInk(
      env,
      solidSurface: solidSurface,
    );
    final crumbMutedInk = backdropVisual.l1CardMutedInk(
      env,
      solidSurface: solidSurface,
    );
    final crumbs = state.breadcrumbs;
    final rootLabel =
        state.spaceType == 'SHARED'
            ? l10n.filesSharedSpace
            : l10n.filesHomeTabMyFiles;
    return DecoratedBox(
      decoration:
          panelFill != null
              ? BoxDecoration(
                color: panelFill,
                borderRadius: BorderRadius.circular(14),
                border:
                    panelBorder != null ? Border.all(color: panelBorder) : null,
              )
              : BoxDecoration(
                border: Border(bottom: BorderSide(color: env.line07)),
              ),
      child: SizedBox(
        height: 44,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: panelFill != null ? 6 : 0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                InkWell(
                  onTap: () => unawaited(controller.goToRoot()),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OmniIcon(
                          icon: OmniIcons.folder,
                          size: 14,
                          color: rootInk,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          rootLabel,
                          style: TextStyle(
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w600,
                            color: rootInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                for (var i = 0; i < crumbs.length; i++) ...[
                  OmniIcon(
                    icon: OmniIcons.chevron,
                    size: 12,
                    color: crumbMutedInk,
                  ),
                  InkWell(
                    onTap:
                        i == crumbs.length - 1
                            ? null
                            : () => unawaited(controller.goToBreadcrumb(i)),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      child: Text(
                        crumbs[i].name,
                        style: TextStyle(
                          fontSize: AppTypography.labelSmall,
                          fontWeight:
                              i == crumbs.length - 1
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                          color:
                              i == crumbs.length - 1
                                  ? crumbActiveInk
                                  : crumbMutedInk,
                        ),
                      ),
                    ),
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

/// 更多分区抽屉行（环境皮肤：36r11 图标盒 + 标题 + chevron + 发丝线）。
class _MoreSheetRow extends StatelessWidget {
  const _MoreSheetRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.env.line07)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.env.accentInk.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 17, color: context.env.accentInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12, // ignore: font_size_whitelist
                    fontWeight: FontWeight.w600,
                    color: context.env.ink,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: context.env.inkFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 计数行动作胶囊：逃生控件使用 48dp，其余沿用 35dp 次级触控档。
class _HostedPillAction extends StatelessWidget {
  const _HostedPillAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.minHeight = 35,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.env.surfaceTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(color: context.env.line09),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: context.env.ink),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: AppTypography.labelNano,
                  color: context.env.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
