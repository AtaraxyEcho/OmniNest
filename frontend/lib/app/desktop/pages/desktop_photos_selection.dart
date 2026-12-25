part of 'desktop_photos_page.dart';

/// 缩略图行高滑杆（样例 `.zoom`）：150–320，默认 210。
class _DensitySlider extends StatelessWidget {
  const _DensitySlider({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(context, topZone: true);
    return Row(
      children: [
        Icon(DesktopIcons.zoomOut, size: 14, color: tone.text3),
        const SizedBox(width: 10),
        SizedBox(
          width: 120,
          child: DesktopSlider(
            value: value,
            min: 150,
            max: 320,
            thumbAlwaysVisible: true,
            trackColor: tone.hairline,
            fillColor: tone.accent,
            onChanged: (next) => onChanged(next.clamp(150, 320)),
            keyboardStep: 1,
          ),
        ),
        const SizedBox(width: 10),
        Icon(DesktopIcons.zoomIn, size: 14, color: tone.text3),
      ],
    );
  }
}

/// 相册缩略图右上角收藏切换钮（对齐原型 `.ph-heart`：未收藏悬停白描边、已收藏常驻红心）。
class _PhotoFavoriteButton extends StatelessWidget {
  const _PhotoFavoriteButton({required this.favorite, this.onTap});

  final bool favorite;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final badge = Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color:
            favorite
                ? DesktopPalette.photoHeartBg
                : Colors.black.withValues(alpha: 0.56),
        shape: BoxShape.circle,
        border:
            favorite
                ? null
                : Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: Center(
        child: Icon(
          favorite ? DesktopIcons.heartFilled : DesktopIcons.heart,
          size: 14,
          color: favorite ? DesktopPalette.photoHeart : Colors.white,
          shadows: const [Shadow(blurRadius: 4, color: Colors.black54)],
        ),
      ),
    );
    if (onTap == null) {
      return badge;
    }
    return Tooltip(
      message: favorite ? l10n.photosUnfavorite : l10n.photosFavorite,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: badge,
        ),
      ),
    );
  }
}

/// 缩略图（样例 `.ph`）：选中双内环，按压缩放整张 tile，悬停缩放内层图片。
class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    super.key,
    required this.photo,
    required this.height,
    this.cacheWidth,
    this.onTap,
    this.onToggleSelect,
    this.onToggleFavorite,
    this.onSecondaryTap,
    this.onInspect,
    this.selected = false,
    this.pressing = false,
    this.dragging = false,
    this.reordering = false,
    this.landed = false,
    this.selectionActive = false,
    this.showCaption = true,
    this.showFavorite = true,
    this.showSelectionControls = true,
  });

  final PhotoItem photo;
  final double height;
  final int? cacheWidth;
  final ValueChanged<PhotoItem>? onTap;
  final ValueChanged<PhotoItem>? onToggleSelect;
  final ValueChanged<PhotoItem>? onToggleFavorite;
  final void Function(PhotoItem photo, Offset globalPosition)? onSecondaryTap;
  final ValueChanged<PhotoItem>? onInspect;
  final bool selected;
  final bool pressing;
  final bool dragging;
  final bool reordering;
  final bool landed;

  /// 已有选中项或开启顶栏多选开关：所有缩略图的勾选圈一起显形。
  final bool selectionActive;
  final bool showCaption;
  final bool showFavorite;
  final bool showSelectionControls;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final radius = selected || dragging ? 12.0 : 10.0;
    return DesktopPhotoAnchor(
      photo: photo,
      borderRadius: radius,
      child: DesktopHover(
        builder: (context, hovered) {
          final content = DecoratedBox(
            decoration: BoxDecoration(
              color:
                  selected
                      ? skin.accentWash(0.18)
                      : dragging
                      ? Color.lerp(skin.raise2, skin.accent, 0.16)
                      : skin.raise2,
              borderRadius: BorderRadius.circular(radius),
              border:
                  dragging
                      ? Border.all(
                        color: skin.accent.withValues(alpha: 0.5),
                        width: 1.5,
                      )
                      : null,
              boxShadow:
                  pressing
                      ? [
                        BoxShadow(
                          color: skin.accent.withValues(alpha: 0.7),
                          blurRadius: 0,
                          spreadRadius: 3,
                        ),
                      ]
                      : !selected && hovered && !dragging
                      ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          offset: const Offset(0, 14),
                          blurRadius: 32,
                          spreadRadius: -14,
                        ),
                      ]
                      : const <BoxShadow>[],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: GestureDetector(
                onTap: onTap == null ? null : () => onTap!(photo),
                onSecondaryTapUp:
                    onSecondaryTap == null
                        ? null
                        : (details) =>
                            onSecondaryTap!(photo, details.globalPosition),
                child: SizedBox(
                  height: height,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // 仅在长按提亮时挂载 ColorFiltered（避免常驻 GPU 离屏 saveLayer），
                      // 仅在选中缩图时挂载内层 ClipRRect，静止态直出 DesktopCover 以保证滚动流畅。
                      () {
                        Widget cover = DesktopCover(
                          url: photo.coverUrl,
                          kind: DesktopCoverKind.network,
                          fallbackIcon: DesktopIcons.image,
                          cacheKey: 'desktop-photo-${photo.id}',
                          cacheWidth: cacheWidth,
                        );
                        if (pressing) {
                          cover = ColorFiltered(
                            colorFilter: ColorFilter.matrix(
                              desktopColorMatrix(brightness: 1.06),
                            ),
                            child: cover,
                          );
                        }
                        if (selected) {
                          cover = ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: cover,
                          );
                        }
                        cover = AnimatedScale(
                          scale:
                              pressing
                                  ? 1
                                  : dragging
                                  ? 1
                                  : selected
                                  ? (hovered ? 0.92 : 0.90)
                                  : reordering
                                  ? 0.97
                                  : hovered
                                  ? (selectionActive ? 1.03 : 1.05)
                                  : 1,
                          duration: DesktopMotion.of(
                            context,
                            pressing
                                ? DesktopMotion.photoReorderPressScale
                                : DesktopMotion.photoTileImageHover,
                          ),
                          curve:
                              pressing
                                  ? DesktopMotion.photoReorderPressCurve
                                  : DesktopMotion.ease,
                          child: cover,
                        );
                        if (!dragging) {
                          return cover;
                        }
                        return AnimatedOpacity(
                          opacity: 0.22,
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.photoReorderSourceFade,
                          ),
                          alwaysIncludeSemantics: true,
                          child: cover,
                        );
                      }(),
                      if (!dragging && (selected || hovered))
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient:
                                    selected
                                        ? LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color.lerp(
                                              Colors.black.withValues(
                                                alpha: 0.28,
                                              ),
                                              skin.accent,
                                              0.22,
                                            )!,
                                            Colors.transparent,
                                          ],
                                          stops: const [0, 0.38],
                                        )
                                        : const LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color(0x59000000),
                                            Colors.transparent,
                                            Colors.transparent,
                                            Color(0x80000000),
                                          ],
                                          stops: [0, 0.35, 0.65, 1],
                                        ),
                              ),
                            ),
                          ),
                        ),
                      if (showCaption && !dragging)
                        // 静止态 opacity=0 时 RenderOpacity 直接短路不分配图层，同时保留文本节点供辅助语义与检索。
                        Positioned(
                          left: 12,
                          right: 16,
                          bottom: 10,
                          child: Opacity(
                            opacity: hovered ? 1 : 0,
                            alwaysIncludeSemantics: true,
                            child: Text(
                              photo.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.caption(Colors.white),
                            ),
                          ),
                        ),
                      if (showFavorite &&
                          !dragging &&
                          (photo.favorite ||
                              (hovered && onToggleFavorite != null)))
                        // 收藏红心（对齐原型 Photos.tsx:66-71 + polish.css:842）：
                        // 已收藏常驻 #ff3b52 红心，未收藏悬停显现空心白心，均可单击切换。
                        Positioned(
                          top: 10,
                          right: onInspect != null && hovered ? 42 : 10,
                          child: _PhotoFavoriteButton(
                            favorite: photo.favorite,
                            onTap:
                                onToggleFavorite == null
                                    ? null
                                    : () => onToggleFavorite!(photo),
                          ),
                        ),
                      if (selected && !dragging)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              key: ValueKey<String>(
                                'desktop-photo-selected-ring-${photo.id}',
                              ),
                              painter: _PhotoSelectionRingPainter(
                                accent: skin.accent,
                              ),
                            ),
                          ),
                        ),
                      if (showSelectionControls &&
                          !dragging &&
                          (hovered || selected || selectionActive))
                        Positioned(
                          top: 10,
                          left: 10,
                          child: _SelectCheck(
                            selected: selected,
                            visible: true,
                            onTap:
                                onToggleSelect == null
                                    ? null
                                    : () => onToggleSelect!(photo),
                          ),
                        ),
                      if (onInspect != null && !dragging && hovered)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Tooltip(
                            message:
                                AppLocalizations.of(context).desktopOpenDetails,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => onInspect!(photo),
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.56),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.28),
                                  ),
                                ),
                                child: const Icon(
                                  DesktopIcons.info,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
          // 合并按压与落位缩放为单一节点，静止态零额外缩放动画器。
          final outerScale =
              pressing
                  ? (selected && selectionActive ? 0.955 : 0.975)
                  : landed
                  ? 0.985
                  : 1.0;
          if (outerScale == 1.0 && !pressing && !landed) {
            return content;
          }
          return AnimatedScale(
            scale: outerScale,
            duration: DesktopMotion.of(
              context,
              pressing
                  ? DesktopMotion.photoReorderPressScale
                  : DesktopMotion.soft,
            ),
            curve:
                pressing
                    ? DesktopMotion.photoReorderPressCurve
                    : DesktopMotion.riseCurve,
            child: content,
          );
        },
      ),
    );
  }
}

class _PhotoSelectionRingPainter extends CustomPainter {
  const _PhotoSelectionRingPainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(12);
    final accentRect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(accentRect.deflate(1.5), radius),
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(accentRect.deflate(5), radius),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_PhotoSelectionRingPainter oldDelegate) =>
      accent != oldDelegate.accent;
}

/// 缩略图左上角的勾选圈（样例 `.check`）：24 圆环，悬停/选中才显形，
/// 选中态换成主色实心并放大到 1.1。
class _SelectCheck extends StatelessWidget {
  const _SelectCheck({
    required this.selected,
    required this.visible,
    required this.onTap,
  });

  final bool selected;
  final bool visible;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: DesktopMotion.of(context, DesktopMotion.soft),
      alwaysIncludeSemantics: true,
      child: AnimatedScale(
        scale: selected ? 1.1 : 1,
        duration: DesktopMotion.of(context, DesktopMotion.soft),
        curve: DesktopMotion.spring,
        child: Semantics(
          button: true,
          selected: selected,
          label: l10n.desktopPhotosSelect,
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? skin.accent : const Color(0x26000000),
                border: Border.all(
                  color:
                      selected
                          ? skin.accent
                          : Colors.white.withValues(alpha: 0.85),
                  width: 1.8,
                ),
              ),
              child: Icon(
                DesktopIcons.check,
                size: 14,
                color: selected ? skin.accentInk : Colors.transparent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 底部居中的多选操作条（样例 `.sel-bar`）。
///
/// 它是浮层而不是页面流的一段：样例用 `position:absolute; left:50%;
/// bottom:90px` 把它钉在播放条上方，选中变化时 `translate(-50%,30px) → 0`
/// 弹入。放进流里会把下面的相片墙整体推下去，选一张就跳一次版。
class _PhotoSelectionOverlay extends StatelessWidget {
  const _PhotoSelectionOverlay({
    required this.count,
    required this.busy,
    required this.onFavorite,
    required this.onAlbum,
    required this.onDownload,
    required this.onDelete,
    required this.onClear,
  });

  final int count;
  final bool busy;
  final VoidCallback onFavorite;
  final VoidCallback onAlbum;
  final VoidCallback onDownload;
  final VoidCallback onDelete;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final visible = count > 0;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        // 操作条约 52px 高，0.58 的相对位移对应样例的 30px 入场距离。
        offset: visible ? Offset.zero : const Offset(0, 0.58),
        duration: DesktopMotion.of(context, DesktopMotion.pane),
        curve: DesktopMotion.spring,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: DesktopMotion.of(context, DesktopMotion.pane),
          curve: DesktopMotion.ease,
          alwaysIncludeSemantics: true,
          child: Center(
            child: _PhotoSelectionBar(
              count: count,
              busy: busy,
              onFavorite: onFavorite,
              onAlbum: onAlbum,
              onDownload: onDownload,
              onDelete: onDelete,
              onClear: onClear,
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoSelectionBar extends ConsumerWidget {
  const _PhotoSelectionBar({
    required this.count,
    required this.busy,
    required this.onFavorite,
    required this.onAlbum,
    required this.onDownload,
    required this.onDelete,
    required this.onClear,
  });

  final int count;
  final bool busy;
  final VoidCallback onFavorite;
  final VoidCallback onAlbum;
  final VoidCallback onDownload;
  final VoidCallback onDelete;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final solidSurface =
        LowPerfScope.isSolidSurface(context) ||
        LowPerfScope.disablesBlur(context);
    final bar = DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 8, 10, 8),
        decoration: BoxDecoration(
          color: solidSurface ? skin.panelSolid : skin.pop,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: skin.line2),
          boxShadow: skin.shadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.filesSelectedCount(count),
              style: DesktopType.denseStrong(
                skin.text,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 10),
            DesktopButton(
              label: l10n.photosFavorite,
              icon: DesktopIcons.heart,
              variant: DesktopButtonVariant.ghost,
              onPressed: busy ? null : onFavorite,
            ),
            const SizedBox(width: 4),
            DesktopButton(
              label: l10n.photosAddToAlbum,
              icon: DesktopIcons.album,
              variant: DesktopButtonVariant.ghost,
              onPressed: busy ? null : onAlbum,
            ),
            const SizedBox(width: 4),
            DesktopButton(
              label: l10n.photosDownload,
              icon: DesktopIcons.download,
              variant: DesktopButtonVariant.ghost,
              onPressed: busy ? null : onDownload,
            ),
            const SizedBox(width: 4),
            DesktopButton(
              label: l10n.photosDelete,
              icon: DesktopIcons.trash,
              variant: DesktopButtonVariant.ghost,
              onPressed: busy ? null : onDelete,
            ),
            const SizedBox(width: 4),
            DesktopIconButton(
              icon: DesktopIcons.close,
              tooltip: l10n.desktopPhotosClearSelection,
              onPressed: onClear,
            ),
          ],
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child:
          solidSurface
              ? bar
              : BackdropFilter.grouped(
                filterConfig: ImageFilterConfig(
                  ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                ),
                child: bar,
              ),
    );
  }
}

/// 选中项的批量动作（加入相册、下载）。
///
/// 写成 part 里的 extension 而不是塞进 State：主页面的行数已经贴着源码
/// 棘轮（`source_size_baseline.dart`），动作逻辑又只依赖 `_selection` /
/// `ref` / `setState`，放这里语义一样、文件不再膨胀。
extension _PhotoSelectionActions on _DesktopPhotosPageState {
  /// 逐张下载选中照片（样例 `.sel-bar` 的 Download 动作）。
  ///
  /// 每张走系统保存对话框（桌面口径），用户取消即停并按已保存数量收尾。
  /// 列表数据未必带原图地址：`sourceUrl` 为空时直接提示先打开照片，
  /// 而不是拿缩略图地址糊一张降级图下来。
  Future<void> _downloadSelected(void Function(VoidCallback) setState) async {
    final l10n = AppLocalizations.of(context);
    final ids = _selection.toList(growable: false);
    final visible = <String, PhotoItem>{
      for (final photo
          in ref.read(photoFavoritesProvider).asData?.value.items ??
              const <PhotoItem>[])
        photo.id: photo,
      for (final photo
          in ref.read(photoListProvider).asData?.value.items ??
              const <PhotoItem>[])
        photo.id: photo,
    };
    final photos = ids
        .map((id) => visible[id])
        .whereType<PhotoItem>()
        .where((photo) => (photo.sourceUrl?.isNotEmpty ?? false))
        .toList(growable: false);
    if (photos.isEmpty) {
      showDesktopToast(
        context,
        l10n.photosDownloadNeedsOriginal,
        kind: DesktopToastKind.warn,
        icon: DesktopIcons.download,
      );
      return;
    }
    setState(() => _selectionBusy = true);
    var saved = 0;
    try {
      for (final photo in photos) {
        final ext = photo.format.isEmpty ? 'jpg' : photo.format.toLowerCase();
        final name = '${photo.title}.$ext';
        final path = await resolvePhotoExportPath(suggestedName: name);
        if (path == null) {
          break;
        }
        await ref
            .read(photoRepositoryProvider)
            .downloadPhotoFile(
              url: photo.sourceUrl!,
              sizeBytes: photo.fileSize,
              destinationPath: path,
            );
        await deliverPhotoExport(path: path, fileName: name);
        saved++;
      }
      if (!mounted) {
        return;
      }
      if (saved > 0) {
        showDesktopToast(
          context,
          l10n.photosSavedCount(saved),
          icon: DesktopIcons.check,
        );
        setState(() {
          _selection.clear();
          _selectionMode = false;
        });
      }
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      showDesktopToast(
        context,
        userFacingErrorText(error),
        kind: DesktopToastKind.error,
      );
    } finally {
      if (mounted) {
        setState(() => _selectionBusy = false);
      }
    }
  }
}
