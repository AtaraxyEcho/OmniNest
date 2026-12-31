part of 'desktop_settings_page.dart';

/// 设置页的「Backdrop library」分区（样例 `BackdropView.tsx` 的
/// `BackdropSettings`）。
///
/// 三张卡与样例一一对应：启用与预览 / 背景库 / 显示方式。数据全部走
/// 现有的 `appBackdropControllerProvider`，桌面与移动共用同一份服务端
/// 素材库，不另建一套。
class _BackdropSection extends ConsumerWidget {
  const _BackdropSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // 只订阅「首次加载中 / 加载失败」两位。拖动暗化与模糊滑杆时 state 每帧
    // 都变，整段 watch 会把取景框、素材库网格与展示方式卡一起拖进每帧重建。
    final status = ref.watch(
      appBackdropControllerProvider.select(
        (async) => (
          loading: async.isLoading && !async.hasValue,
          failed: async.hasError && !async.hasValue,
        ),
      ),
    );
    if (status.loading) {
      return const _BackdropLoadingSkeleton();
    }
    if (status.failed) {
      return DesktopCard(
        child: DesktopEmpty(
          icon: DesktopIcons.image,
          message: l10n.portalLocalBackdropLoadFailed,
          actionLabel: l10n.commonRetry,
          onAction: () => ref.invalidate(appBackdropControllerProvider),
        ),
      );
    }
    // 三张卡各自订阅自己需要的切片：滑杆只在展示方式卡里，取景框只跟选中
    // 素材与暗化/模糊有关，素材库只在素材集合变化时才重建。
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BackdropMasterCard(),
        _BackdropLibraryCard(),
        _BackdropPresentationCard(),
      ],
    );
  }
}

class _BackdropLoadingSkeleton extends StatelessWidget {
  const _BackdropLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesktopCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DesktopSkeletonBox(width: 164, height: 14),
                        SizedBox(height: 7),
                        DesktopSkeletonBox(width: 280, height: 10),
                      ],
                    ),
                  ),
                  DesktopSkeletonBox(width: 40, height: 22, radius: 12),
                ],
              ),
              const SizedBox(height: 16),
              const AspectRatio(
                aspectRatio: 16 / 6.2,
                child: DesktopSkeletonBox(radius: 12),
              ),
              const SizedBox(height: 10),
              const Row(
                children: [
                  Expanded(child: DesktopSkeletonBox(width: 160, height: 12)),
                  SizedBox(width: 16),
                  DesktopSkeletonBox(width: 110, height: 10),
                ],
              ),
            ],
          ),
        ),
        DesktopCard(
          title: l10n.desktopBackdropLibrary,
          action: const DesktopSkeletonBox(width: 82, height: 32, radius: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const DesktopSkeletonBox(width: 390, height: 11),
              const SizedBox(height: 14),
              const Row(
                children: [
                  DesktopSkeletonBox(width: 260, height: 30, radius: 12),
                  Spacer(),
                  DesktopSkeletonBox(width: 190, height: 10),
                ],
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 12.0;
                  final columns = ((constraints.maxWidth + gap) / (150 + gap))
                      .floor()
                      .clamp(1, 6);
                  final width =
                      (constraints.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (var index = 0; index < columns * 2; index++)
                        SizedBox(
                          width: width,
                          child: AspectRatio(
                            aspectRatio: 16 / 10,
                            child: DesktopSkeletonBox(radius: 10, index: index),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        DesktopCard(
          title: l10n.desktopBackdropPresentation,
          child: Column(
            children: [
              for (final width in [190.0, 170.0, 150.0, 210.0, 160.0, 190.0])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            DesktopSkeletonBox(width: 98, height: 12),
                            SizedBox(height: 6),
                            DesktopSkeletonBox(width: 180, height: 9),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      DesktopSkeletonBox(width: width, height: 30, radius: 12),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 卡片里的一行：左侧标题 + 说明，右侧控件（样例 `.set-row`）。
class _BackdropRow extends ConsumerWidget {
  const _BackdropRow({
    required this.title,
    this.description,
    required this.trailing,
    this.first = false,
  });

  final String title;
  final String? description;
  final Widget trailing;
  final bool first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final compact = ref.watch(
      desktopAppearanceProvider.select((appearance) => appearance.compact),
    );
    return Container(
      padding: EdgeInsets.symmetric(vertical: compact ? 8 : 12),
      decoration:
          first
              ? null
              : BoxDecoration(
                border: Border(top: BorderSide(color: skin.line)),
              ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: DesktopType.rowTitle(skin.text)),
                if (description != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      description!,
                      style: DesktopType.caption(skin.text3),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          trailing,
        ],
      ),
    );
  }
}

class _BackdropMasterCard extends ConsumerWidget {
  const _BackdropMasterCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appBackdropControllerProvider).value;
    if (state == null) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final notifier = ref.read(appBackdropControllerProvider.notifier);
    final inkPref = ref.watch(desktopBackdropInkProvider);
    final settings = state.settings;
    final selected = state.selectedBackdrop;
    final dimColor =
        inkPref == DesktopBackdropInk.dark
            ? DesktopPalette.veilLight
            : DesktopPalette.veilDark;
    return DesktopCard(
      title: l10n.desktopBackdropUse,
      action: DesktopToggle(
        value: settings.enabled,
        label: l10n.portalLocalBackdropEnable,
        onChanged: (value) => unawaited(notifier.setEnabled(value)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              settings.enabled
                  ? l10n.desktopBackdropUseOn
                  : l10n.desktopBackdropUseOff,
              style: DesktopType.caption(skin.text3),
            ),
          ),
          // 样例 `.bd-screen`：16/6.2 的取景框 + 三块 mock 结构，让用户
          // 在真正切换前就看清壁纸压在界面后面的观感。
          ClipRRect(
            borderRadius: BorderRadius.circular(DesktopMetrics.radiusPop),
            child: AspectRatio(
              aspectRatio: 16 / 6.2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: skin.bg,
                  border: Border.all(color: skin.line2),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (selected != null)
                      Stack(
                        fit: StackFit.expand,
                        children: [
                          BackdropTilePreview(
                            backdrop: selected,
                            maxDecodeWidth: 1440,
                            fit: switch (settings.fit) {
                              AppBackdropFit.contain => BoxFit.contain,
                              AppBackdropFit.fill => BoxFit.fill,
                              AppBackdropFit.cover => BoxFit.cover,
                            },
                            alignment: switch (settings.alignment) {
                              AppBackdropAlignment.top => Alignment.topCenter,
                              AppBackdropAlignment.bottom =>
                                Alignment.bottomCenter,
                              AppBackdropAlignment.center => Alignment.center,
                            },
                            // 取景框是默认作用域下唯一能看到模糊效果的地方；
                            // 视频壁纸在壁纸层不做全屏模糊，这里同样不糊。
                            blurSigma:
                                selected.isVideo ? 0 : settings.blurAmount,
                          ),
                          if (settings.dimAmount > 0.01)
                            ColoredBox(
                              color: dimColor.withValues(
                                alpha: settings.dimAmount,
                              ),
                            ),
                        ],
                      ),
                    // mock 侧栏与两张卡：比例照样例 17% / 44×30% / 28×28%。
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: 0.17,
                        child: ColoredBox(
                          color: skin.veil.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                    Align(
                      alignment: const Alignment(-0.42, -0.5),
                      child: FractionallySizedBox(
                        widthFactor: 0.44,
                        heightFactor: 0.3,
                        child: _mockPanel(skin: skin),
                      ),
                    ),
                    Align(
                      alignment: const Alignment(-0.42, 0.34),
                      child: FractionallySizedBox(
                        widthFactor: 0.28,
                        heightFactor: 0.28,
                        child: _mockPanel(skin: skin),
                      ),
                    ),
                    if (!settings.enabled)
                      ColoredBox(
                        color: skin.veil,
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                DesktopIcons.sparkle,
                                size: 16,
                                color: skin.text,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                l10n.desktopBackdropDefaultScene,
                                style: DesktopType.caption(skin.text),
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
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  selected?.title ?? '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.denseStrong(skin.text),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                selected == null
                    ? ''
                    : [
                      _kindLabel(l10n, selected),
                      if (selected.sourceType == AppBackdropSourceType.bundled)
                        l10n.desktopBackdropBuiltin
                      else if (selected.fileSize > 0)
                        formatFileSize(selected.fileSize),
                    ].join(' · '),
                style: DesktopType.caption(skin.text3),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mockPanel({required DesktopSkin skin}) => DecoratedBox(
    decoration: BoxDecoration(
      color: skin.text.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: skin.text.withValues(alpha: 0.20)),
    ),
  );
}

class _BackdropPresentationCard extends ConsumerWidget {
  const _BackdropPresentationCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appBackdropControllerProvider).value;
    if (state == null) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final notifier = ref.read(appBackdropControllerProvider.notifier);
    final settings = state.settings;
    final scope = ref.watch(desktopBackdropScopeProvider);
    final scopeController = ref.read(desktopBackdropScopeProvider.notifier);
    final inkPref = ref.watch(desktopBackdropInkProvider);
    final inkController = ref.read(desktopBackdropInkProvider.notifier);
    return DesktopCard(
      title: l10n.desktopBackdropPresentation,
      action: DesktopButton(
        label: l10n.desktopBackdropReset,
        icon: DesktopIcons.undo,
        onPressed: () {
          unawaited(notifier.setFit(AppBackdropFit.cover));
          unawaited(notifier.setAlignment(AppBackdropAlignment.center));
          unawaited(
            notifier.setDimAmount(AppBackdropSettings.desktopDefaultDimAmount),
          );
          unawaited(notifier.setBlurAmount(0));
          unawaited(notifier.setVideoMuted(true));
          unawaited(scopeController.select(DesktopBackdropScope.homeMusic));
          unawaited(inkController.select(DesktopBackdropInk.auto));
          showDesktopToast(
            context,
            l10n.desktopBackdropResetDone,
            icon: DesktopIcons.undo,
          );
        },
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BackdropRow(
            first: true,
            title: l10n.desktopBackdropApplyTo,
            description: l10n.desktopBackdropApplyDesc,
            trailing: DesktopSeg<DesktopBackdropScope>(
              options: DesktopBackdropScope.values,
              value: scope,
              small: true,
              labelOf:
                  (value) => switch (value) {
                    DesktopBackdropScope.everywhere =>
                      l10n.desktopBackdropEverywhere,
                    DesktopBackdropScope.homeMusic =>
                      l10n.desktopBackdropHomeMusic,
                    DesktopBackdropScope.homeOnly =>
                      l10n.desktopBackdropHomeOnly,
                  },
              onChanged: (value) => unawaited(scopeController.select(value)),
            ),
          ),
          _BackdropRow(
            title: l10n.portalLocalBackdropFit,
            description: l10n.desktopBackdropFitDesc,
            trailing: DesktopSeg<AppBackdropFit>(
              options: const [AppBackdropFit.cover, AppBackdropFit.contain],
              value:
                  settings.fit == AppBackdropFit.contain
                      ? AppBackdropFit.contain
                      : AppBackdropFit.cover,
              small: true,
              labelOf:
                  (value) =>
                      value == AppBackdropFit.cover
                          ? l10n.portalLocalBackdropFitCover
                          : l10n.portalLocalBackdropFitContain,
              onChanged: (value) => unawaited(notifier.setFit(value)),
            ),
          ),
          _BackdropRow(
            title: l10n.portalLocalBackdropAlignment,
            description: l10n.desktopBackdropAlignDesc,
            trailing: DesktopSeg<AppBackdropAlignment>(
              options: AppBackdropAlignment.values,
              value: settings.alignment,
              small: true,
              labelOf:
                  (value) => switch (value) {
                    AppBackdropAlignment.top =>
                      l10n.portalLocalBackdropAlignTop,
                    AppBackdropAlignment.center =>
                      l10n.portalLocalBackdropAlignCenter,
                    AppBackdropAlignment.bottom =>
                      l10n.portalLocalBackdropAlignBottom,
                  },
              onChanged: (value) => unawaited(notifier.setAlignment(value)),
            ),
          ),
          _BackdropRow(
            title: l10n.desktopBackdropTextOnWallpaper,
            description: l10n.desktopBackdropTextOnWallpaperDesc,
            trailing: DesktopSeg<DesktopBackdropInk>(
              options: DesktopBackdropInk.values,
              value: inkPref,
              small: true,
              labelOf:
                  (value) => switch (value) {
                    DesktopBackdropInk.auto => l10n.desktopBackdropInkAuto,
                    DesktopBackdropInk.light => l10n.desktopBackdropInkLight,
                    DesktopBackdropInk.dark => l10n.desktopBackdropInkDark,
                  },
              onChanged: (value) => unawaited(inkController.select(value)),
            ),
          ),
          _BackdropRow(
            title: l10n.portalLocalBackdropDim,
            description: l10n.desktopBackdropDimDesc,
            trailing: Row(
              children: [
                SizedBox(
                  width: 180,
                  child: DesktopSlider(
                    value: (settings.dimAmount * 100).clamp(0, 90),
                    max: 90,
                    onChanged:
                        (value) =>
                            unawaited(notifier.setDimAmount(value / 100)),
                  ),
                ),
                SizedBox(
                  width: 44,
                  child: Text(
                    '${(settings.dimAmount * 100).round()}%',
                    textAlign: TextAlign.right,
                    style: DesktopType.numeric(skin.text3),
                  ),
                ),
              ],
            ),
          ),
          _BackdropRow(
            title: l10n.portalLocalBackdropBlur,
            description: l10n.desktopBackdropBlurDesc,
            trailing: Row(
              children: [
                SizedBox(
                  width: 180,
                  child: DesktopSlider(
                    value: settings.blurAmount.clamp(0, 24),
                    max: 24,
                    onChanged:
                        (value) => unawaited(notifier.setBlurAmount(value)),
                  ),
                ),
                SizedBox(
                  width: 44,
                  child: Text(
                    '${settings.blurAmount.round()}px',
                    textAlign: TextAlign.right,
                    style: DesktopType.numeric(skin.text3),
                  ),
                ),
              ],
            ),
          ),
          _BackdropRow(
            title: l10n.desktopBackdropPlayVideoSound,
            description: l10n.desktopBackdropPlayVideoSoundDesc,
            trailing: DesktopToggle(
              value: !settings.videoMuted,
              label: l10n.desktopBackdropPlayVideoSound,
              onChanged: (value) => unawaited(notifier.setVideoMuted(!value)),
            ),
          ),
          _BackdropRow(
            title: l10n.portalLocalBackdropSeparateDevices,
            description: l10n.portalLocalBackdropSeparateDevicesHint,
            trailing: DesktopToggle(
              value: settings.separateDeviceBackdrops,
              label: l10n.portalLocalBackdropSeparateDevices,
              onChanged:
                  (value) => unawaited(notifier.setDeviceSeparation(value)),
            ),
          ),
        ],
      ),
    );
  }
}

String _kindLabel(AppLocalizations l10n, AppBackdropAsset asset) {
  return switch (asset.mediaType) {
    AppBackdropMediaType.video => l10n.desktopBackdropKindVideo,
    AppBackdropMediaType.gif => l10n.desktopBackdropKindGif,
    AppBackdropMediaType.image => l10n.desktopBackdropKindImage,
    AppBackdropMediaType.live => l10n.musicBackdropAmbientGlow,
  };
}

/// 设置页「Backdrop library」卡与素材瓦片。
///
/// 与取景框、展示方式卡分文件，是为了把「素材集合 → 网格」的重建粒度
/// 单独拎出来：拖动暗化/模糊滑杆只改 settings，这里的快照值相等比对通过，
/// 整片网格（含每张瓦片里的预览图）因此不会被拖进每帧重建。
enum _BackdropFilterKind { all, still, motion, mine }

class _BackdropLibrarySnapshot {
  const _BackdropLibrarySnapshot({
    required this.backdrops,
    required this.selectedId,
    required this.uploading,
    required this.failedUploads,
    required this.clearResult,
    required this.message,
  });

  final List<AppBackdropAsset>? backdrops;
  final String? selectedId;
  final bool uploading;
  final List<BackdropUploadFailure> failedUploads;
  final BackdropClearResult? clearResult;
  final AppBackdropMessage? message;

  static bool _listEquals<T>(List<T>? a, List<T>? b) {
    if (identical(a, b)) {
      return true;
    }
    if (a == null || b == null || a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is _BackdropLibrarySnapshot &&
            _listEquals(other.backdrops, backdrops) &&
            other.selectedId == selectedId &&
            other.uploading == uploading &&
            _listEquals(other.failedUploads, failedUploads) &&
            other.clearResult == clearResult &&
            other.message == message;
  }

  @override
  int get hashCode => Object.hash(
    backdrops == null ? null : Object.hashAll(backdrops!),
    selectedId,
    uploading,
    Object.hashAll(failedUploads),
    clearResult,
    message,
  );
}

class _BackdropLibraryCard extends ConsumerStatefulWidget {
  const _BackdropLibraryCard();

  @override
  ConsumerState<_BackdropLibraryCard> createState() =>
      _BackdropLibraryCardState();
}

class _BackdropLibraryCardState extends ConsumerState<_BackdropLibraryCard> {
  _BackdropFilterKind _filter = _BackdropFilterKind.all;

  static const double _quotaBytes = 1024 * 1024 * 1024;

  @override
  void initState() {
    super.initState();
    // 打开桌面背景设置时主动向服务端同步一次，及时收敛跨端增删与扫描终态。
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
    final skin = DesktopSkin.of(context);
    final notifier = ref.read(appBackdropControllerProvider.notifier);
    // 仅订阅影响素材库网格与反馈条的字段，并按列表元素值相等比对，
    // 避免拖动暗化/模糊滑杆产生新 state 时将整片缩略图网格拖入每帧重建。
    final library = ref.watch(
      appBackdropControllerProvider.select((async) {
        final value = async.value;
        return _BackdropLibrarySnapshot(
          backdrops: value?.backdrops,
          selectedId: value?.selectedBackdropId,
          uploading: value?.uploading ?? false,
          failedUploads:
              value?.failedUploads ?? const <BackdropUploadFailure>[],
          clearResult: value?.clearResult,
          message: value?.message,
        );
      }),
    );
    final assets = library.backdrops;
    if (assets == null) {
      return const SizedBox.shrink();
    }

    bool isMine(AppBackdropAsset asset) =>
        asset.sourceType != AppBackdropSourceType.bundled;
    bool isStill(AppBackdropAsset asset) =>
        asset.mediaType == AppBackdropMediaType.image;

    final items = assets
        .where((asset) {
          return switch (_filter) {
            _BackdropFilterKind.all => true,
            _BackdropFilterKind.still => isStill(asset),
            _BackdropFilterKind.motion => !isStill(asset),
            _BackdropFilterKind.mine => isMine(asset),
          };
        })
        .toList(growable: false);
    final mine = assets.where(isMine).toList(growable: false);
    final used = assets.fold<int>(0, (sum, asset) => sum + asset.fileSize);
    final pct = used <= 0 ? 0.0 : (used / _quotaBytes).clamp(0.0, 1.0);
    final feedbackText = _buildFeedbackMessage(l10n, library);

    return DesktopCard(
      title: l10n.desktopBackdropLibrary,
      action: DesktopButton(
        label: l10n.portalLocalBackdropAddFiles,
        icon: DesktopIcons.upload,
        variant: DesktopButtonVariant.primary,
        busy: library.uploading,
        onPressed: () => unawaited(notifier.addBackdropFiles()),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              l10n.desktopBackdropLibraryDesc,
              style: DesktopType.caption(skin.text3),
            ),
          ),
          if (feedbackText != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: skin.warm.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(DesktopMetrics.radius),
                  border: Border.all(color: skin.warm.withValues(alpha: 0.32)),
                ),
                child: Row(
                  children: [
                    Icon(DesktopIcons.warning, size: 15, color: skin.warm),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        feedbackText,
                        style: DesktopType.caption(skin.text),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DesktopIconButton(
                      icon: DesktopIcons.close,
                      size: 22,
                      iconSize: 13,
                      color: skin.text3,
                      tooltip: l10n.coreClose,
                      onPressed: notifier.clearFeedback,
                    ),
                  ],
                ),
              ),
            ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              DesktopSeg<_BackdropFilterKind>(
                options: _BackdropFilterKind.values,
                value: _filter,
                small: true,
                labelOf:
                    (value) => switch (value) {
                      _BackdropFilterKind.all =>
                        l10n.portalLocalBackdropFilterAll,
                      _BackdropFilterKind.still =>
                        l10n.desktopBackdropFilterStatic,
                      _BackdropFilterKind.motion =>
                        l10n.desktopBackdropFilterMotion,
                      _BackdropFilterKind.mine =>
                        l10n.desktopBackdropFilterMine,
                    },
                onChanged: (value) => setState(() => _filter = value),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: 120, child: DesktopProgress(fraction: pct)),
                  const SizedBox(width: 10),
                  Text(
                    l10n.desktopBackdropQuotaUsed(formatFileSize(used), '1 GB'),
                    style: DesktopType.caption(skin.text3),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          _BackdropGridDropZone(
            busy: library.uploading,
            onFilesDropped: notifier.addDroppedBackdropFiles,
            child: LayoutBuilder(
              builder: (context, constraints) {
                const gap = 12.0;
                final columns = ((constraints.maxWidth + gap) / (150 + gap))
                    .floor()
                    .clamp(1, 6);
                final tileWidth =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    SizedBox(
                      width: tileWidth,
                      child: _BackdropAddTile(
                        label: l10n.portalLocalBackdropDropHint,
                        busy: library.uploading,
                        onTap: () => unawaited(notifier.addBackdropFiles()),
                      ),
                    ),
                    for (final asset in items)
                      SizedBox(
                        width: tileWidth,
                        child: _BackdropTile(
                          asset: asset,
                          selected: library.selectedId == asset.id,
                          removable: isMine(asset),
                          onSelect:
                              asset.isSelectable
                                  ? () => unawaited(
                                    notifier.selectBackdrop(asset.id),
                                  )
                                  : null,
                          onPreview:
                              () => _openPreview(
                                context,
                                asset,
                                selected: library.selectedId == asset.id,
                                onUse:
                                    () => unawaited(
                                      notifier.selectBackdrop(asset.id),
                                    ),
                              ),
                          onRemove: () => _confirmRemove(context, asset.id),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Text(
                _filter == _BackdropFilterKind.mine
                    ? l10n.desktopBackdropNoUploads
                    : l10n.portalLocalBackdropFilterEmpty,
                style: DesktopType.caption(skin.text3),
              ),
            ),
          if (mine.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                children: [
                  Text(
                    l10n.portalLocalBackdropCount(mine.length),
                    style: DesktopType.caption(skin.text3),
                  ),
                  const Spacer(),
                  DesktopButton(
                    label: l10n.desktopBackdropClearUploads,
                    onPressed: () => _confirmClear(context, ref, mine.length),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String? _buildFeedbackMessage(
    AppLocalizations l10n,
    _BackdropLibrarySnapshot library,
  ) {
    if (library.failedUploads.isNotEmpty) {
      final first = library.failedUploads.first;
      final reason = switch (first.code) {
        '8002' => l10n.portalLocalBackdropUnsupportedFormat,
        '8003' || '4003' => l10n.portalLocalBackdropQuotaExceeded,
        '8004' || '4002' => l10n.portalLocalBackdropFileTooLarge,
        '8005' => l10n.portalLocalBackdropScanUnavailable,
        '8006' => l10n.portalLocalBackdropMalwareDetected,
        '8007' => l10n.errorBackdropScanFailed,
        '429' => l10n.portalLocalBackdropRateLimited,
        _ => null,
      };
      final titles = library.failedUploads
          .map((item) => item.title)
          .take(3)
          .join('、');
      final base = l10n.portalLocalBackdropUploadFailedNames(titles);
      if (reason != null && reason.isNotEmpty) {
        return '$base（$reason）';
      }
      return base;
    }
    final clearResult = library.clearResult;
    if (clearResult != null && clearResult.failed > 0) {
      return l10n.portalLocalBackdropClearPartial(
        clearResult.removed,
        clearResult.failed,
      );
    }
    if (library.message == AppBackdropMessage.deleteFailed) {
      return l10n.portalLocalBackdropDeleteFailed;
    }
    return null;
  }

  Future<void> _openPreview(
    BuildContext context,
    AppBackdropAsset asset, {
    required bool selected,
    required VoidCallback onUse,
  }) async {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final meta = [
      _kindLabel(l10n, asset),
      if (asset.sourceType == AppBackdropSourceType.bundled)
        l10n.desktopBackdropBuiltin
      else if (asset.fileSize > 0)
        formatFileSize(asset.fileSize),
    ].join(' · ');
    await showDesktopDialog<void>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            width: 740,
            eyebrow: meta,
            title: asset.title,
            content: ClipRRect(
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusPop),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: skin.bg,
                    border: Border.all(color: skin.line2),
                  ),
                  child: BackdropTilePreview(
                    backdrop: asset,
                    maxDecodeWidth: 1920,
                  ),
                ),
              ),
            ),
            actions: [
              DesktopButton(
                label: l10n.coreClose,
                variant: DesktopButtonVariant.ghost,
                onPressed: () => closeDesktopModal(dialogContext),
              ),
              if (!selected && asset.isSelectable)
                DesktopButton(
                  label: l10n.desktopBackdropUseAsBackdrop,
                  icon: DesktopIcons.check,
                  variant: DesktopButtonVariant.primary,
                  onPressed: () {
                    onUse();
                    closeDesktopModal(dialogContext);
                  },
                ),
            ],
          ),
    );
  }

  Future<void> _confirmRemove(BuildContext context, String assetId) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopConfirm(
      context,
      title: l10n.portalLocalBackdropRemoveConfirmTitle,
      message: l10n.portalLocalBackdropRemoveConfirmMessage,
      confirmLabel: l10n.portalLocalBackdropRemove,
      cancelLabel: l10n.desktopCancel,
      destructive: true,
    );
    if (!mounted || confirmed != true) {
      return;
    }
    await ref
        .read(appBackdropControllerProvider.notifier)
        .removeBackdrop(assetId);
  }

  Future<void> _confirmClear(
    BuildContext context,
    WidgetRef ref,
    int count,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopDialog<bool>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            title: l10n.desktopBackdropClearUploads,
            content: Text(
              l10n.desktopBackdropClearUploadsBody(count),
              style: DesktopType.body(DesktopSkin.of(dialogContext).text2),
            ),
            actions: [
              DesktopButton(
                label: l10n.desktopCancel,
                onPressed: () => closeDesktopModal(dialogContext, false),
              ),
              DesktopButton(
                label: l10n.desktopBackdropClearUploads,
                variant: DesktopButtonVariant.danger,
                onPressed: () => closeDesktopModal(dialogContext, true),
              ),
            ],
          ),
    );
    if (!context.mounted || confirmed != true) {
      return;
    }
    await ref.read(appBackdropControllerProvider.notifier).clearBackdrops();
  }
}

/// 拖放事件统一由外层 `_BackdropGridDropZone` 接管，避免嵌套 DropTarget 导致单次拖放触发两次上传。
class _BackdropAddTile extends StatelessWidget {
  const _BackdropAddTile({
    required this.label,
    required this.busy,
    required this.onTap,
  });

  final String label;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return AspectRatio(
      aspectRatio: 16 / 10,
      child: DesktopHover(
        builder: (context, hovered) {
          return GestureDetector(
            onTap: busy ? null : onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(DesktopMetrics.radius),
                border: Border.all(
                  color: hovered ? skin.accent : skin.line2,
                  width: 1.5,
                ),
                color: hovered ? skin.raise : Colors.transparent,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    DesktopIcons.plus,
                    size: 22,
                    color: hovered ? skin.accent : skin.text3,
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.micro(
                        hovered ? skin.accent : skin.text3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BackdropGridDropZone extends StatefulWidget {
  const _BackdropGridDropZone({
    required this.busy,
    required this.onFilesDropped,
    required this.child,
  });

  final bool busy;
  final Future<void> Function(List<XFile> files) onFilesDropped;
  final Widget child;

  @override
  State<_BackdropGridDropZone> createState() => _BackdropGridDropZoneState();
}

class _BackdropGridDropZoneState extends State<_BackdropGridDropZone> {
  bool _dragging = false;

  void _setDragging(bool value) {
    if (!mounted || _dragging == value) return;
    setState(() => _dragging = value);
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final framed = AnimatedContainer(
      duration: DesktopMotion.of(context, DesktopMotion.fast),
      padding: _dragging ? const EdgeInsets.all(6) : EdgeInsets.zero,
      decoration:
          _dragging
              ? BoxDecoration(
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusCard),
                border: Border.all(color: skin.accent, width: 1.5),
                color: skin.accentWash(0.08),
              )
              : null,
      child: widget.child,
    );
    if (isWebPlatform) {
      return BrowserFileDropTarget(
        enabled: !widget.busy,
        onFilesDropped: widget.onFilesDropped,
        onDragChanged: _setDragging,
        child: framed,
      );
    }
    return DropTarget(
      enable: !widget.busy,
      onDragEntered: (_) => _setDragging(true),
      onDragExited: (_) => _setDragging(false),
      onDragDone: (details) {
        _setDragging(false);
        final files = details.files
            .whereType<DropItemFile>()
            .cast<XFile>()
            .toList(growable: false);
        if (files.isNotEmpty) {
          unawaited(widget.onFilesDropped(files));
        }
      },
      child: framed,
    );
  }
}

class _BackdropTile extends StatelessWidget {
  const _BackdropTile({
    required this.asset,
    required this.selected,
    required this.removable,
    required this.onSelect,
    required this.onPreview,
    required this.onRemove,
  });

  final AppBackdropAsset asset;
  final bool selected;
  final bool removable;
  final VoidCallback? onSelect;
  final VoidCallback onPreview;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isMotion = asset.mediaType != AppBackdropMediaType.image;
    final isProcessing = asset.status == AppBackdropAssetStatus.processing;
    final isFailed = asset.status == AppBackdropAssetStatus.failed;
    final statusBadgeLabel =
        isProcessing
            ? (asset.isVideo
                ? l10n.portalLocalBackdropProcessingVideo
                : l10n.portalLocalBackdropProcessing)
            : isFailed
            ? l10n.portalLocalBackdropFailed
            : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 16 / 10,
          child: DesktopHover(
            builder:
                (context, hovered) => GestureDetector(
                  onTap: onSelect,
                  onDoubleTap: onPreview,
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        DesktopMetrics.radius,
                      ),
                      border: Border.all(
                        color: selected ? skin.accent : Colors.transparent,
                        width: 2,
                      ),
                      boxShadow:
                          selected
                              ? [
                                BoxShadow(
                                  color: skin.accent.withValues(alpha: 0.22),
                                  blurRadius: 0,
                                  spreadRadius: 3,
                                ),
                              ]
                              : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        DesktopMetrics.radius - 2,
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          BackdropTilePreview(backdrop: asset),
                          if (statusBadgeLabel != null)
                            ColoredBox(
                              color: Colors.black.withValues(alpha: 0.48),
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(
                                      DesktopMetrics.radiusPill,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isFailed
                                            ? DesktopIcons.error
                                            : DesktopIcons.clock,
                                        size: 12,
                                        color:
                                            isFailed ? skin.warm : Colors.white,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          statusBadgeLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: DesktopType.micro(
                                            Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          // 类型角标（样例 `.bd-kind`）：动态壁纸带播放图标。
                          Positioned(
                            left: 6,
                            top: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(
                                  DesktopMetrics.radiusPill,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isMotion) ...[
                                    const Icon(
                                      DesktopIcons.play,
                                      size: 11,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 2),
                                  ],
                                  Text(
                                    _kindLabel(l10n, asset),
                                    style: DesktopType.micro(Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (selected)
                            Positioned(
                              right: 6,
                              bottom: 6,
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: skin.accent,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  DesktopIcons.check,
                                  size: 13,
                                  color: skin.accentInk,
                                ),
                              ),
                            ),
                          Positioned(
                            right: 6,
                            top: 6,
                            child: IgnorePointer(
                              ignoring: !hovered && !removable,
                              child: AnimatedOpacity(
                                duration: DesktopMotion.of(
                                  context,
                                  DesktopMotion.fast,
                                ),
                                alwaysIncludeSemantics: true,
                                opacity:
                                    hovered
                                        ? 1.0
                                        : removable
                                        ? 0.72
                                        : 0.0,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _BackdropOverlayIcon(
                                      icon: DesktopIcons.eye,
                                      tooltip: l10n.desktopBackdropPreview,
                                      onPressed: onPreview,
                                    ),
                                    if (removable) ...[
                                      const SizedBox(width: 4),
                                      _BackdropOverlayIcon(
                                        icon: DesktopIcons.trash,
                                        tooltip: l10n.portalLocalBackdropRemove,
                                        onPressed: onRemove,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          asset.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DesktopType.caption(skin.text2),
        ),
      ],
    );
  }
}

class _BackdropOverlayIcon extends StatelessWidget {
  const _BackdropOverlayIcon({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.62),
        shape: BoxShape.circle,
      ),
      child: DesktopIconButton(
        icon: icon,
        size: 24,
        iconSize: 13,
        color: Colors.white,
        tooltip: tooltip,
        onPressed: onPressed,
      ),
    );
  }
}
