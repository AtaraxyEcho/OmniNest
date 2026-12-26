part of 'profile_page.dart';

enum _BackdropCategoryFilter { all, staticImage, motion, mine }

/// 背景：使用 `.select` 隔离素材列表与滑杆 `settings`，避免拖滑杆每帧重建缩略图；
/// 进入页面时主动同步一次服务端素材列表，避免跨端新上传壁纸需重启才可见。
class _PmBackdropSection extends ConsumerStatefulWidget {
  const _PmBackdropSection();

  @override
  ConsumerState<_PmBackdropSection> createState() => _PmBackdropSectionState();
}

class _PmBackdropSectionState extends ConsumerState<_PmBackdropSection> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(
        ref.read(appBackdropControllerProvider.notifier).syncFromServer(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isLoading = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.isLoading && !value.hasValue,
      ),
    );
    final hasError = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.hasError && !value.hasValue,
      ),
    );
    final hPad = _pmSectionHPad(context);
    if (isLoading) {
      return ListView(
        padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 24),
        children: [
          _PmGroupLabel(l10n.desktopBackdropLibrary),
          const MobileSkeletonBlock(height: 180),
        ],
      );
    }
    if (hasError) {
      return ListView(
        padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 24),
        children: [
          _PmGroupLabel(l10n.desktopBackdropLibrary),
          Text(
            l10n.portalLocalBackdropLoadFailed,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              color: context.env.statusDanger,
            ),
          ),
          const SizedBox(height: 12),
          _PmSecondaryButton(
            label: l10n.coreRetry,
            onPressed: () => ref.invalidate(appBackdropControllerProvider),
          ),
        ],
      );
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(
        hPad,
        8,
        hPad,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: const [
        _PmBackdropPreviewCard(),
        SizedBox(height: 22),
        _PmBackdropLibraryPane(),
        SizedBox(height: 22),
        MobileBackdropControls(showEnableToggle: false, wrapInCard: true),
      ],
    );
  }
}

/// 顶部实时预览卡（对齐原型 `Backdrop.tsx:58-76`）：主开关 + 16:10 预览窗 + 暗化/模糊状态副题。
class _PmBackdropPreviewCard extends ConsumerWidget {
  const _PmBackdropPreviewCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final settings = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.asData?.value.settings,
      ),
    );
    final selected = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.asData?.value.selectedBackdrop,
      ),
    );
    if (settings == null) {
      return const SizedBox.shrink();
    }
    final controller = ref.read(appBackdropControllerProvider.notifier);
    final dimPct = (settings.dimAmount * 100).round();
    final blurPx = settings.blurAmount.round();
    final caption =
        settings.enabled
            ? '${selected?.title ?? l10n.desktopBackdropUseOn} · ${l10n.portalLocalBackdropDim} $dimPct% · ${l10n.portalLocalBackdropBlur} ${blurPx}px'
            : l10n.desktopBackdropUseOff;
    final boxFit = switch (settings.fit) {
      AppBackdropFit.cover => BoxFit.cover,
      AppBackdropFit.contain => BoxFit.contain,
      AppBackdropFit.fill => BoxFit.fill,
    };
    final boxAlignment = switch (settings.alignment) {
      AppBackdropAlignment.top => Alignment.topCenter,
      AppBackdropAlignment.center => Alignment.center,
      AppBackdropAlignment.bottom => Alignment.bottomCenter,
    };
    final previewBlur =
        settings.enabled && selected?.isVideo != true
            ? settings.blurAmount
            : 0.0;
    return MobileSettingsGroupCard(
      showDividers: false,
      children: [
        _PmRow(
          icon: Icons.wallpaper_rounded,
          label: l10n.portalLocalBackdropEnable,
          subtitle:
              settings.enabled
                  ? l10n.desktopBackdropUseOn
                  : l10n.desktopBackdropUseOff,
          showChevron: false,
          showDivider: false,
          trailing: _PmSwitch(
            value: settings.enabled,
            onChanged: controller.setEnabled,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight:
                        ResponsiveBreakpoints.isTabletViewport(
                              MediaQuery.sizeOf(context),
                            )
                            ? 240
                            : double.infinity,
                  ),
                  child: AspectRatio(
                    aspectRatio: 16 / 10,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: env.stageSolid),
                        Opacity(
                          opacity: settings.enabled ? 1.0 : 0.28,
                          alwaysIncludeSemantics: true,
                          child:
                              selected == null
                                  ? BundledWallpaperPoster(
                                    fit: boxFit,
                                    alignment: boxAlignment,
                                  )
                                  : BackdropTilePreview(
                                    backdrop: selected,
                                    blurSigma: previewBlur,
                                    fit: boxFit,
                                    alignment: boxAlignment,
                                    maxDecodeWidth: 720,
                                  ),
                        ),
                        if (settings.enabled && settings.dimAmount > 0.01)
                          ColoredBox(
                            color: Colors.black.withValues(
                              alpha: settings.dimAmount.clamp(0.0, 0.9),
                            ),
                          ),
                        if (!settings.enabled)
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: env.stageSolid.withValues(alpha: 0.78),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: env.line12),
                              ),
                              child: Text(
                                l10n.desktopBackdropUseOff,
                                style: TextStyle(
                                  fontSize: AppTypography.labelSmall,
                                  fontWeight: FontWeight.w600,
                                  color: env.ink,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppTypography.labelMicro,
                  color: env.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 独立订阅素材列表与当前选中 ID（不订阅暗化/模糊滑杆 settings）。
class _PmBackdropLibraryPane extends ConsumerStatefulWidget {
  const _PmBackdropLibraryPane();

  @override
  ConsumerState<_PmBackdropLibraryPane> createState() =>
      _PmBackdropLibraryPaneState();
}

const int _kBackdropPageSize = 6;

List<({int index, bool edge})> _backdropDotWindow(int total, int current) {
  const maxDots = 7;
  if (total <= maxDots) {
    return List<({int index, bool edge})>.generate(
      total,
      (i) => (index: i, edge: false),
      growable: false,
    );
  }
  final lo = (current - 3).clamp(0, total - maxDots);
  return List<({int index, bool edge})>.generate(maxDots, (k) {
    final i = lo + k;
    final edge =
        (k == 0 && lo > 0) || (k == maxDots - 1 && lo + maxDots < total);
    return (index: i, edge: edge);
  }, growable: false);
}

class _PmBackdropLibraryPaneState
    extends ConsumerState<_PmBackdropLibraryPane> {
  _BackdropCategoryFilter _filter = _BackdropCategoryFilter.all;
  final PageController _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _selectFilter(_BackdropCategoryFilter value) {
    if (_filter == value) return;
    setState(() {
      _filter = value;
      _page = 0;
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
  }

  void _goToPage(int target, int totalPages) {
    final next = target.clamp(0, totalPages - 1);
    if (next == _page) return;
    setState(() => _page = next);
    if (!_pageController.hasClients) return;
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);
    if (duration == Duration.zero) {
      _pageController.jumpToPage(next);
    } else {
      unawaited(
        _pageController.animateToPage(
          next,
          duration: duration,
          curve: MotionToken.easeOutMobile,
        ),
      );
    }
  }

  List<AppBackdropAsset> _applyFilter(List<AppBackdropAsset> backdrops) {
    return switch (_filter) {
      _BackdropCategoryFilter.all => backdrops,
      _BackdropCategoryFilter.staticImage => backdrops
          .where((asset) => asset.mediaType == AppBackdropMediaType.image)
          .toList(growable: false),
      _BackdropCategoryFilter.motion => backdrops
          .where(
            (asset) =>
                asset.mediaType == AppBackdropMediaType.video ||
                asset.mediaType == AppBackdropMediaType.gif ||
                asset.mediaType == AppBackdropMediaType.live,
          )
          .toList(growable: false),
      _BackdropCategoryFilter.mine => backdrops
          .where((asset) => asset.sourceType == AppBackdropSourceType.server)
          .toList(growable: false),
    };
  }

  Future<void> _confirmDelete(AppBackdropAsset asset) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.portalLocalBackdropRemoveConfirmTitle,
      message: l10n.portalLocalBackdropRemoveConfirmMessage,
      confirmLabel: l10n.portalLocalBackdropRemove,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref
          .read(appBackdropControllerProvider.notifier)
          .removeBackdrop(asset.id);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.portalLocalBackdropDeleteFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _confirmClearAll(int uploadedCount) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.portalLocalBackdropClearAllTitle,
      message: l10n.desktopBackdropClearUploadsBody(uploadedCount),
      confirmLabel: l10n.portalLocalBackdropClearAllConfirm,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(appBackdropControllerProvider.notifier).clearBackdrops();
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.portalLocalBackdropClearAll, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final backdrops = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.asData?.value.backdrops ?? const <AppBackdropAsset>[],
      ),
    );
    final selectedBackdropId = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.asData?.value.selectedBackdropId,
      ),
    );
    final uploading = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.asData?.value.uploading ?? false,
      ),
    );
    final message = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.asData?.value.message,
      ),
    );
    final failedUploads = ref.watch(
      appBackdropControllerProvider.select(
        (value) =>
            value.asData?.value.failedUploads ??
            const <BackdropUploadFailure>[],
      ),
    );

    final uploaded = backdrops
        .where((asset) => asset.sourceType == AppBackdropSourceType.server)
        .toList(growable: false);
    final uploadedBytes = uploaded.fold<int>(
      0,
      (sum, asset) => sum + asset.fileSize,
    );
    final filtered = _applyFilter(backdrops);

    return MobileSettingsGroupCard(
      title: l10n.desktopBackdropLibrary,
      padding: const EdgeInsets.all(14),
      showDividers: false,
      children: [
        MobileAppearanceOptions<_BackdropCategoryFilter>(
          columns: 4,
          values: _BackdropCategoryFilter.values,
          selected: _filter,
          semanticLabel: l10n.desktopBackdropLibrary,
          labelBuilder:
              (filter) => switch (filter) {
                _BackdropCategoryFilter.all =>
                  l10n.portalLocalBackdropFilterAll,
                _BackdropCategoryFilter.staticImage =>
                  l10n.desktopBackdropFilterStatic,
                _BackdropCategoryFilter.motion =>
                  l10n.desktopBackdropFilterMotion,
                _BackdropCategoryFilter.mine => l10n.desktopBackdropFilterMine,
              },
          onSelected: _selectFilter,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                uploadedBytes > 0
                    ? '${l10n.portalLocalBackdropCount('${backdrops.length}')} · ${formatFileSize(uploadedBytes)}'
                    : l10n.portalLocalBackdropCount('${backdrops.length}'),
                style: TextStyle(
                  fontSize: AppTypography.labelMicro,
                  color: env.inkMuted,
                ),
              ),
            ),
            if (uploaded.isNotEmpty)
              TextButton(
                onPressed: () => unawaited(_confirmClearAll(uploaded.length)),
                style: TextButton.styleFrom(
                  foregroundColor: env.statusDanger,
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  l10n.portalLocalBackdropClearAll,
                  style: const TextStyle(
                    fontSize: AppTypography.labelMicro,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 4,
            child: LinearProgressIndicator(
              value: (uploadedBytes / (1024 * 1024 * 1024)).clamp(
                uploadedBytes > 0 ? 0.02 : 0.0,
                1.0,
              ),
              color: env.accent,
              backgroundColor: env.line09,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (message != null) ...[
          Text(
            switch (message) {
              AppBackdropMessage.emptyScan => l10n.portalLocalBackdropEmptyScan,
              AppBackdropMessage.scanFailed =>
                l10n.portalLocalBackdropScanFailed,
              AppBackdropMessage.deleteFailed =>
                l10n.portalLocalBackdropDeleteFailed,
            },
            style: TextStyle(
              fontSize: AppTypography.labelMicro,
              color: env.statusDanger,
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (failedUploads.isNotEmpty) ...[
          Text(
            l10n.portalLocalBackdropUploadFailedNames(
              failedUploads.map((item) => item.title).join(', '),
            ),
            style: TextStyle(
              fontSize: AppTypography.labelMicro,
              color: env.statusDanger,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Builder(
          builder: (context) {
            final totalItems = filtered.length + 1;
            final totalPages = ((totalItems - 1) ~/ _kBackdropPageSize) + 1;
            final currentPage = _page.clamp(0, totalPages - 1);
            if (currentPage != _page) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                setState(() => _page = currentPage);
                if (_pageController.hasClients) {
                  _pageController.jumpToPage(currentPage);
                }
              });
            }
            return LayoutBuilder(
              builder: (context, constraints) {
                // 按右侧内容栏真实可用宽度分列，避免平板双栏（右栏约 356px）被误读全屏宽强排 3 列。
                final gridColumns = constraints.maxWidth >= 520 ? 3 : 2;
                final spacing = constraints.maxWidth >= 520 ? 14.0 : 10.0;
                final maxRows =
                    totalPages > 1
                        ? (_kBackdropPageSize / gridColumns).ceil()
                        : (totalItems / gridColumns).ceil().clamp(1, 3);
                final tileW =
                    (constraints.maxWidth - spacing * (gridColumns - 1)) /
                    gridColumns;
                const footerH = 38.0;
                final tileH = tileW * 3 / 4 + footerH;
                final tileAspect = tileW / tileH;
                final pagerHeight = maxRows * tileH + (maxRows - 1) * spacing;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: pagerHeight,
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: totalPages,
                        onPageChanged: (index) {
                          if (_page != index) {
                            setState(() => _page = index);
                          }
                        },
                        itemBuilder: (context, pageIndex) {
                          final start = pageIndex * _kBackdropPageSize;
                          final end = (start + _kBackdropPageSize).clamp(
                            0,
                            totalItems,
                          );
                          final pageCount = end - start;
                          return GridView.builder(
                            padding: EdgeInsets.zero,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: pageCount,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: gridColumns,
                                  childAspectRatio: tileAspect,
                                  crossAxisSpacing: spacing,
                                  mainAxisSpacing: spacing,
                                ),
                            itemBuilder: (context, localIndex) {
                              final globalIndex = start + localIndex;
                              if (globalIndex == 0) {
                                return _PmBackdropUploadTile(
                                  uploading: uploading,
                                  label:
                                      uploading
                                          ? l10n.portalLocalBackdropUploading
                                          : l10n.portalLocalBackdropAddFiles,
                                  onTap:
                                      uploading
                                          ? null
                                          : () =>
                                              ref
                                                  .read(
                                                    appBackdropControllerProvider
                                                        .notifier,
                                                  )
                                                  .addBackdropFiles(),
                                );
                              }
                              final asset = filtered[globalIndex - 1];
                              final selected = asset.id == selectedBackdropId;
                              return _PmBackdropThumbCard(
                                asset: asset,
                                selected: selected,
                                onSelect:
                                    asset.isSelectable
                                        ? () => ref
                                            .read(
                                              appBackdropControllerProvider
                                                  .notifier,
                                            )
                                            .selectBackdrop(asset.id)
                                        : null,
                                onDelete:
                                    asset.sourceType ==
                                            AppBackdropSourceType.server
                                        ? () => unawaited(_confirmDelete(asset))
                                        : null,
                              );
                            },
                          );
                        },
                      ),
                    ),
                    if (totalPages > 1)
                      _PmBackdropPagerBar(
                        currentPage: currentPage,
                        totalPages: totalPages,
                        showCount: constraints.maxWidth > 420,
                        onGoPage: (target) => _goToPage(target, totalPages),
                      ),
                  ],
                );
              },
            );
          },
        ),
        if (backdrops.isNotEmpty && filtered.isEmpty) ...[
          const SizedBox(height: 10),
          Text(
            l10n.portalLocalBackdropFilterEmpty,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              color: env.inkMuted,
            ),
          ),
        ],
      ],
    );
  }
}

/// 分页指示条（对齐原型 `Backdrop.tsx:130-139` & `settings.css:129-139`）：
/// 最多 7 枚滑动圆点 + 左右圆形翻页钮 + 右侧页码计数。
class _PmBackdropPagerBar extends StatelessWidget {
  const _PmBackdropPagerBar({
    required this.currentPage,
    required this.totalPages,
    required this.showCount,
    required this.onGoPage,
  });

  final int currentPage;
  final int totalPages;
  final bool showCount;
  final ValueChanged<int> onGoPage;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final dots = _backdropDotWindow(totalPages, currentPage);
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _PagerCircleButton(
                icon: Icons.chevron_left_rounded,
                enabled: currentPage > 0,
                onTap: () => onGoPage(currentPage - 1),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final dot in dots)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onGoPage(dot.index),
                      child: SizedBox(
                        width: 22,
                        height: 28,
                        child: Center(
                          child: AnimatedContainer(
                            duration: MotionToken.reduced(
                              context,
                              MotionToken.fast,
                            ),
                            curve: MotionToken.easeOutMobile,
                            width:
                                dot.index == currentPage
                                    ? 18
                                    : dot.edge
                                    ? 4
                                    : 6,
                            height: dot.edge ? 4 : 6,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3),
                              color:
                                  dot.index == currentPage
                                      ? env.accent
                                      : env.inkMuted.withValues(
                                        alpha: dot.edge ? 0.22 : 0.36,
                                      ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 8),
              _PagerCircleButton(
                icon: Icons.chevron_right_rounded,
                enabled: currentPage < totalPages - 1,
                onTap: () => onGoPage(currentPage + 1),
              ),
            ],
          ),
          if (showCount)
            Positioned(
              right: 4,
              child: Text(
                '${currentPage + 1} / $totalPages',
                style: TextStyle(
                  fontSize: AppTypography.labelMicro,
                  color: env.inkMuted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PagerCircleButton extends StatelessWidget {
  const _PagerCircleButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return MobilePressable(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.3,
        alwaysIncludeSemantics: true,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: env.surfaceTint,
            shape: BoxShape.circle,
          ),
          child: Center(child: Icon(icon, size: 18, color: env.ink)),
        ),
      ),
    );
  }
}

/// 原型 `.m-bd-grid` 首位虚线上传卡（`+ Upload`）。
class _PmBackdropUploadTile extends StatelessWidget {
  const _PmBackdropUploadTile({
    required this.uploading,
    required this.label,
    required this.onTap,
  });

  final bool uploading;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: CustomPaint(
            painter: _BackdropDashedRectPainter(color: env.line25, radius: 14),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OmniIcon(
                    icon: uploading ? OmniIcons.upload : OmniIcons.plus,
                    size: 22,
                    color: env.inkMuted,
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.labelMicro,
                        fontWeight: FontWeight.w600,
                        color: env.inkMuted,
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
}

class _BackdropDashedRectPainter extends CustomPainter {
  const _BackdropDashedRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = (distance + 5).clamp(0.0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BackdropDashedRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

class _PmBackdropThumbCard extends StatelessWidget {
  const _PmBackdropThumbCard({
    required this.asset,
    required this.selected,
    required this.onSelect,
    this.onDelete,
  });

  final AppBackdropAsset asset;
  final bool selected;
  final VoidCallback? onSelect;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final scrim = Theme.of(context).colorScheme.scrim;
    final kindLabel = switch (asset.mediaType) {
      AppBackdropMediaType.video => 'VID',
      AppBackdropMediaType.gif => 'GIF',
      AppBackdropMediaType.live => 'LIVE',
      AppBackdropMediaType.image => 'IMG',
    };
    return Semantics(
      button: true,
      selected: selected,
      label: asset.title,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onSelect,
        child: Container(
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? env.accent : env.line09,
              width: selected ? 2.5 : 1,
            ),
          ),
          decoration: BoxDecoration(
            color:
                env.brightness == Brightness.light
                    ? env.surfaceGlass
                    : env.surfaceTint,
            borderRadius: BorderRadius.circular(14),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      BackdropTilePreview(backdrop: asset, maxDecodeWidth: 480),
                      // 原型仅在动图/视频/实况上盖角标，静态图不盖 "IMG"。
                      if (asset.mediaType != AppBackdropMediaType.image)
                        Positioned(
                          top: 7,
                          left: 7,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scrim.withValues(alpha: 0.56),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              kindLabel,
                              style: const TextStyle(
                                color: TabletV2Tokens.photoWindowInk,
                                fontSize: AppTypography.labelNano,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      if (selected)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: env.accent,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: OmniIcon(
                              icon: OmniIcons.check,
                              size: 13,
                              color: env.onAccent,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                // 标题与预览/删除动作独立排在图片下方，避免遮挡壁纸画面并保证双极性可读性。
                SizedBox(
                  height: 38,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 4, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            asset.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: env.ink,
                              fontSize: AppTypography.labelSmall,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap:
                              () => unawaited(
                                _showBackdropPreviewSheet(
                                  context,
                                  asset: asset,
                                  selected: selected,
                                  onApply: onSelect,
                                ),
                              ),
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 32,
                            height: 32,
                            child: Center(
                              child: OmniIcon(
                                icon: OmniIcons.eye,
                                size: 15,
                                color: env.inkMuted,
                              ),
                            ),
                          ),
                        ),
                        if (onDelete != null)
                          InkWell(
                            onTap: onDelete,
                            borderRadius: BorderRadius.circular(10),
                            child: Tooltip(
                              message: l10n.portalLocalBackdropRemove,
                              child: SizedBox(
                                width: 32,
                                height: 32,
                                child: Center(
                                  child: OmniIcon(
                                    icon: OmniIcons.trash,
                                    size: 15,
                                    color: env.inkMuted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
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

/// 移动端壁纸全屏预览抽屉（长按任意壁纸缩略图打开，支持直接应用）。
Future<void> _showBackdropPreviewSheet(
  BuildContext context, {
  required AppBackdropAsset asset,
  required bool selected,
  required VoidCallback? onApply,
}) {
  final ambience = MobileSheetAmbience.capture(context);
  final env = context.env;
  return showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    sheetSize: MobileSheetSize.wide,
    backgroundColor: Colors.transparent,
    barrierColor: env.modalScrim,
    builder:
        (sheetContext) => ambience.wrap(
          MobileSheetSemantics(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: env.sheetSolid,
                borderRadius: mobileSheetBorderRadius(sheetContext),
                border:
                    isMobileTabletModal(sheetContext)
                        ? Border.all(color: env.line13)
                        : Border(top: BorderSide(color: env.line13)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const MobileSheetDragHandle(
                        topMargin: 0,
                        bottomMargin: 6,
                      ),
                      MobileSheetTitleBar(
                        title: asset.title,
                        eyebrow:
                            asset.isVideo
                                ? AppLocalizations.of(
                                  sheetContext,
                                ).desktopBackdropFilterMotion
                                : AppLocalizations.of(
                                  sheetContext,
                                ).desktopBackdropFilterStatic,
                        padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
                        onClose: () => Navigator.of(sheetContext).pop(),
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: ColoredBox(
                          color: Colors.black,
                          child: AspectRatio(
                            aspectRatio: 16 / 10,
                            // 对齐原型 settings.css:103：预览框内使用 BoxFit.contain 完整展示原图构图，不裁切上下边缘。
                            child:
                                asset.sourceType ==
                                            AppBackdropSourceType.server &&
                                        !asset.isVideo
                                    ? AppBackdropImage(
                                      url: asset.path,
                                      cacheKey: 'preview-backdrop:${asset.id}',
                                      fit: BoxFit.contain,
                                      maxDecodeWidth: 1080,
                                      previewUrl: asset.thumbnailPath,
                                      previewCacheKey:
                                          'backdrop-preview:${asset.id}',
                                      fallbackUrl: asset.thumbnailPath,
                                    )
                                    : BackdropTilePreview(
                                      backdrop: asset,
                                      maxDecodeWidth: 1080,
                                    ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                foregroundColor: env.ink,
                                side: BorderSide(color: env.line15),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(
                                AppLocalizations.of(sheetContext).coreClose,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _PmPrimaryButton(
                              label:
                                  selected
                                      ? AppLocalizations.of(
                                        sheetContext,
                                      ).coreEnabled
                                      : AppLocalizations.of(
                                        sheetContext,
                                      ).coreConfirm,
                              onPressed:
                                  selected || onApply == null
                                      ? null
                                      : () {
                                        OmniHaptic.tap();
                                        onApply();
                                        Navigator.of(sheetContext).pop();
                                      },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
  );
}
