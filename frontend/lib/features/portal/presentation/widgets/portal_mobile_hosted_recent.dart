part of 'portal_mobile_shell.dart';

/// 高频动作行：查找任何内容 / 添加媒体。
///
/// ≥980 双栏档按原型 `.quick-line{max-width:420}` 收成左对齐窄条，
/// 避免两枚按钮在跨列下摊满整幅。
class _SpatialQuickLine extends StatelessWidget {
  const _SpatialQuickLine({required this.tier});

  final PortalMobileTier tier;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropVisual = BackdropVisualScope.of(context);
    final crystal = backdropVisual.isLightGlassOverDarkWallpaper(
      env,
      solidSurface: solidSurface,
    );
    final actionInk = backdropVisual.l1CardInk(env, solidSurface: solidSurface);
    Widget action(OmniIconsData icon, String label, VoidCallback onTap) {
      return Expanded(
        child: MobilePressable(
          semanticLabel: label,
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: DecoratedBox(
              decoration:
                  crystal
                      ? backdropVisual.l1CardDecoration(
                        env,
                        solidSurface: solidSurface,
                        borderRadius: BorderRadius.circular(16),
                      )
                      : BoxDecoration(
                        color:
                            solidSurface
                                ? (isLight ? env.surfaceGlass : env.sheetSolid)
                                : env.surfaceGlass,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isLight ? env.line07 : env.line09,
                        ),
                        boxShadow:
                            isLight && !solidSurface
                                ? [
                                  BoxShadow(
                                    color: env.cardGlow,
                                    blurRadius: 20,
                                    spreadRadius: -14,
                                    offset: const Offset(0, 8),
                                  ),
                                  BoxShadow(
                                    color: env.line07,
                                    blurRadius: 2,
                                    offset: const Offset(0, 1),
                                  ),
                                ]
                                : null,
                      ),
              child: SizedBox(
                height: MobileLayoutTokens.minimumTarget,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OmniIcon(icon: icon, size: 18, color: actionInk),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: actionInk,
                          fontSize: AppTypography.labelSmall,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final row = Row(
      children: [
        action(OmniIcons.search, l10n.spatialActionFind, () {
          context.push('/search');
        }),
        const SizedBox(width: 9),
        action(OmniIcons.plus, l10n.spatialActionAddMedia, () {
          unawaited(_showAddMediaSheet(context));
        }),
      ],
    );
    final maxWidth = tier.quickLineMaxWidth;
    if (maxWidth == null) {
      return row;
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: row,
      ),
    );
  }
}

/// 「添加媒体」快捷入口抽屉：直达文件上传队列、导入任务、音乐扫描或阅读器。
Future<void> _showAddMediaSheet(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final l10n = AppLocalizations.of(sheetContext);
      void openRoute(String route, {required bool push}) {
        Navigator.of(sheetContext).pop();
        if (router == null) {
          return;
        }
        if (push) {
          unawaited(router.push(route));
        } else {
          router.go(route);
        }
      }

      return MobileSheetSemantics(
        child: ambience.wrap(
          Builder(
            builder: (envContext) {
              final env = envContext.env;
              final isTablet = isMobileTabletModal(envContext);
              final safeBottom = MediaQuery.paddingOf(envContext).bottom;
              final maxSheetHeight =
                  MediaQuery.sizeOf(envContext).height * 0.85;
              return ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxSheetHeight),
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    isTablet ? 20 : 12,
                    18,
                    isTablet ? 20 : safeBottom + 16,
                  ),
                  decoration: BoxDecoration(
                    color: env.sheetSolid,
                    borderRadius:
                        isTablet
                            ? BorderRadius.circular(32)
                            : const BorderRadius.vertical(
                              top: Radius.circular(28),
                            ),
                    border:
                        isTablet
                            ? Border.all(color: env.line13)
                            : Border(top: BorderSide(color: env.line13)),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!isTablet) ...[
                          Center(
                            child: Container(
                              width: 40,
                              height: 5,
                              decoration: BoxDecoration(
                                color: env.line25,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.spatialActionAddMedia,
                                style: TextStyle(
                                  fontFamily: AppTypography.serifFamily,
                                  fontFamilyFallback:
                                      AppTypography.serifFamilyFallback,
                                  color: env.ink,
                                  // ignore: font_size_whitelist
                                  fontSize: isTablet ? 28 : 24,
                                  fontWeight: FontWeight.w400,
                                  height: 1.12,
                                ),
                              ),
                            ),
                            MobileGlassIconButton(
                              vector: OmniIcons.close,
                              tooltip: l10n.coreClose,
                              iconSize: 18,
                              onPressed: () => Navigator.of(sheetContext).pop(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _AddMediaSheetRow(
                          key: const ValueKey<String>(
                            'portal-add-media-upload',
                          ),
                          icon: OmniIcons.folder,
                          title: l10n.filesUploadFile,
                          subtitle: l10n.filesUploadQueue,
                          onTap:
                              () => openRoute(
                                '/files?section=uploadQueue',
                                push: false,
                              ),
                        ),
                        const SizedBox(height: 8),
                        _AddMediaSheetRow(
                          key: const ValueKey<String>(
                            'portal-add-media-import',
                          ),
                          icon: OmniIcons.download,
                          title: l10n.filesImportTasks,
                          subtitle: l10n.spatialRecentFiles,
                          onTap:
                              () => openRoute(
                                '/files?section=importTasks',
                                push: false,
                              ),
                        ),
                        const SizedBox(height: 8),
                        _AddMediaSheetRow(
                          key: const ValueKey<String>('portal-add-media-music'),
                          icon: OmniIcons.music,
                          title: l10n.desktopNavMusic,
                          subtitle: l10n.musicScanSubtitle,
                          onTap: () => openRoute('/music/scan', push: true),
                        ),
                        const SizedBox(height: 8),
                        _AddMediaSheetRow(
                          key: const ValueKey<String>(
                            'portal-add-media-reader',
                          ),
                          icon: OmniIcons.book,
                          title: l10n.readerImportBooks,
                          subtitle: l10n.desktopNavReader,
                          onTap: () => openRoute('/reader', push: false),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    },
  );
}

class _AddMediaSheetRow extends StatelessWidget {
  const _AddMediaSheetRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final OmniIconsData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return MobilePressable(
      semanticLabel: title,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: env.surfaceRaised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: env.line10),
        ),
        child: Row(
          children: [
            OmniIcon(icon: icon, size: 20, color: env.accentInk),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: env.ink,
                      fontSize: AppTypography.titleSmall,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: env.inkMuted,
                      fontSize: AppTypography.labelSmall,
                    ),
                  ),
                ],
              ),
            ),
            OmniIcon(icon: OmniIcons.chevron, size: 16, color: env.inkFaint),
          ],
        ),
      ),
    );
  }
}
