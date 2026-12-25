part of 'admin_shell.dart';

/// 桌面统一壳承载下的管理台：页头 + 分区竖轨 + 分区内容。
///
/// 样例 `Admin.tsx` 用 `set-layout`（页头 + 左侧 `set-nav` + 右侧 `set-body`），
/// 与移动/工位外壳的「56px 顶栏 + 256px 侧栏」不是一套。托管时有桌面
/// 标题栏与侧栏，再画一层就是双顶栏双竖轨；因此这里只保留页面级导航，
/// 顶部品牌/搜索/通知/账户全部交给桌面壳。
class _DesktopAdminShell extends ConsumerWidget {
  const _DesktopAdminShell({
    required this.section,
    required this.onSectionChanged,
    required this.child,
  });

  final AdminSection section;
  final ValueChanged<AdminSection> onSectionChanged;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final user = ref.watch(authSessionProvider).value?.user;
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = (width * 0.03).clamp(
      DesktopMetrics.pageHorizontalMin,
      DesktopMetrics.pageHorizontalMax,
    );
    // 样例 `.set-nav` 是 5 个分区按钮，不再按组展开成 10 行。
    final primary = AdminSection.visiblePrimary(permissions);
    final summary = ref.watch(adminConsoleControllerProvider).asData?.value;
    final operationsIssueCount =
        summary == null ? 0 : summary.tasks.failed + summary.tasks.dlq;
    // 吸收页头与左侧导航栏下方空白点击，防止独立挂载时穿透到 ModalBarrier 响铃。
    return MetaData(
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 8),
            child: DesktopPageHead(
              eyebrow:
                  '${(user?.displayName ?? user?.username ?? '').toUpperCase()}'
                  ' · ${adminRoleDisplayName(l10n, user?.role ?? AdminRoles.superAdmin).toUpperCase()}',
              title: l10n.adminConsole,
              subtitle: l10n.adminConsoleSubtitle,
            ),
          ),
          Expanded(
            child:
                width <= 1180
                    // 对齐原型 desktop.css:493：视口 <= 1180px 折叠为顶部横排导航 + 单列内容。
                    ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            horizontal,
                            4,
                            horizontal,
                            10,
                          ),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final item in primary)
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: 112,
                                  ),
                                  child: _DesktopAdminNavItem(
                                    section: item,
                                    label: _sectionGroupLabel(l10n, item.group),
                                    selected: item.group == section.group,
                                    compactPill: true,
                                    badgeCount:
                                        item.group ==
                                                AdminSectionGroup.operations
                                            ? operationsIssueCount
                                            : 0,
                                    onTap: () => onSectionChanged(item),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(left: horizontal),
                            child: _AdminShellBody(
                              section: section,
                              isWide: true,
                              isUltraWide: false,
                              extraRightPadding: horizontal,
                              child: child,
                            ),
                          ),
                        ),
                      ],
                    )
                    : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 216,
                          child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(horizontal, 6, 14, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final item in primary)
                                  _DesktopAdminNavItem(
                                    section: item,
                                    label: _sectionGroupLabel(l10n, item.group),
                                    selected: item.group == section.group,
                                    badgeCount:
                                        item.group ==
                                                AdminSectionGroup.operations
                                            ? operationsIssueCount
                                            : 0,
                                    onTap: () => onSectionChanged(item),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          // 右缘呼吸位并入 _AdminShellBody 内边距，使右侧空白区也可响应滚轮与命中测试。
                          child: _AdminShellBody(
                            section: section,
                            isWide: true,
                            isUltraWide: width >= 1920,
                            extraRightPadding: horizontal,
                            child: child,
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

class _DesktopAdminNavItem extends StatelessWidget {
  const _DesktopAdminNavItem({
    required this.section,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
    this.compactPill = false,
  });

  final AdminSection section;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;
  final bool compactPill;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final solid = LowPerfScope.isSolidSurface(context);
    final rawBackdropActive = DesktopShellScope.isBackdropActive(context);
    final solidOverBd = solid && rawBackdropActive;
    final glassOverBd = !solid && rawBackdropActive;
    final overDarkBd = glassOverBd && tone.onDarkBackdrop;
    final overBrightBd = glassOverBd && !tone.onDarkBackdrop;
    final navIconColor =
        solidOverBd
            ? (selected ? skin.accent : skin.text2)
            : glassOverBd
            ? (selected ? tone.accent : tone.text2)
            : (selected ? skin.accent : skin.text2);
    final navTextColor =
        solidOverBd
            ? (selected ? skin.text : skin.text2)
            : glassOverBd
            ? (selected ? tone.text : tone.text2)
            : (selected ? skin.text : skin.text2);
    final shadows = glassOverBd ? tone.textShadows : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: DesktopFocusOutline(
        radius: DesktopMetrics.radiusButton,
        onActivate: onTap,
        child: DesktopHover(
          builder:
              (context, hovered) => GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    // 对齐 `.set-nav` + `legible.css:167-193`：浅色暗壁纸下切镜面水晶玻璃，
                    // Solid 实底开壁纸时补不透明面板底，避免深色字直接裸露在暗壁纸上。
                    color:
                        solidOverBd
                            ? (selected
                                ? skin.panelSolid
                                : hovered
                                ? skin.panelSolid.withValues(alpha: 0.92)
                                : skin.panelSolid.withValues(alpha: 0.78))
                            : overDarkBd
                            ? (selected
                                ? DesktopPalette.wallpaperControlGlassTop
                                : hovered
                                ? DesktopPalette.wallpaperControlGlassBottom
                                : Colors.transparent)
                            : overBrightBd
                            ? (selected
                                ? DesktopPalette.brightWallpaperControlGlass
                                : hovered
                                ? tone.hoverFill
                                : Colors.transparent)
                            : (selected
                                ? skin.raise2
                                : hovered
                                ? skin.raise
                                : skin.raise.withValues(alpha: 0)),
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusButton,
                    ),
                    border: Border.all(
                      color:
                          solidOverBd
                              ? (selected ? skin.line2 : skin.line)
                              : overDarkBd && selected
                              ? DesktopPalette.wallpaperControlBorder
                              : overBrightBd && selected
                              ? DesktopPalette.brightWallpaperControlBorder
                              : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    mainAxisSize:
                        compactPill ? MainAxisSize.min : MainAxisSize.max,
                    children: [
                      Icon(_iconFor(section), size: 16, color: navIconColor),
                      const SizedBox(width: 12),
                      if (compactPill)
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.bodyStrong(
                              navTextColor,
                            ).copyWith(shadows: shadows),
                          ),
                        )
                      else
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.bodyStrong(
                              navTextColor,
                            ).copyWith(shadows: shadows),
                          ),
                        ),
                      if (badgeCount > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: skin.bad.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(
                              DesktopMetrics.radiusPill,
                            ),
                            border: Border.all(
                              color: skin.bad.withValues(alpha: 0.36),
                            ),
                          ),
                          child: Text(
                            '$badgeCount',
                            style: DesktopType.caption(
                              skin.bad,
                            ).copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
        ),
      ),
    );
  }
}
