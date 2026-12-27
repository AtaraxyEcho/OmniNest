import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/photos_chrome_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_info_row.dart';

/// 托管平板 / 移动端照片信息抽屉的语义化元数据区：
/// 取代旧版 13 格平铺小方框与原始 EXIF 数值，将信息收敛为：
/// 1. 相机与曝光参数一体卡片（自动合并机身去重，4 栏曝光数值条带）；
/// 2. 文件与拍摄参数分组列表（圆角玻璃卡 + 内缩发丝线，分辨率附带百万像素，补齐添加时间与可复制坐标）。
class PhotoInspectorMetadataSections extends StatelessWidget {
  const PhotoInspectorMetadataSections({required this.photo, super.key});

  final PhotoItem photo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    final cameraName = formatPhotoCameraName(photo);
    final exposureItems = _buildExposureItems(photo, l10n);
    final hasCameraHero = cameraName != null || exposureItems.isNotEmpty;
    final detailRows = _buildDetailRows(context, photo, l10n, preferZh);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasCameraHero) ...[
          _CameraExposureCard(
            photo: photo,
            cameraName: cameraName,
            exposureItems: exposureItems,
          ),
          const SizedBox(height: 14),
        ],
        if (detailRows.isNotEmpty)
          _GroupedSpecCard(
            title: preferZh ? '文件与拍摄详情' : 'DETAILS',
            rows: detailRows,
          ),
      ],
    );
  }

  List<_ExposureMetric> _buildExposureItems(
    PhotoItem photo,
    AppLocalizations l10n,
  ) {
    final items = <_ExposureMetric>[];
    if (photo.focalLength != null && photo.focalLength!.trim().isNotEmpty) {
      final raw = photo.focalLength!.trim();
      items.add(
        _ExposureMetric(
          label: l10n.photosFocalLength,
          value: raw.toLowerCase().endsWith('mm') ? raw : '${raw}mm',
        ),
      );
    }
    if (photo.aperture != null && photo.aperture!.trim().isNotEmpty) {
      final raw = photo.aperture!.trim();
      items.add(
        _ExposureMetric(
          label: l10n.photosAperture,
          value: raw.toLowerCase().startsWith('f/') ? raw : 'f/$raw',
        ),
      );
    }
    if (photo.shutterSpeed != null && photo.shutterSpeed!.trim().isNotEmpty) {
      final raw = photo.shutterSpeed!.trim();
      items.add(
        _ExposureMetric(
          label: l10n.photosShutterSpeed,
          value: raw.endsWith('s') ? raw : '${raw}s',
        ),
      );
    }
    if (photo.iso != null) {
      items.add(_ExposureMetric(label: 'ISO', value: '${photo.iso}'));
    }
    return items;
  }

  List<_SpecRowData> _buildDetailRows(
    BuildContext context,
    PhotoItem photo,
    AppLocalizations l10n,
    bool preferZh,
  ) {
    final rows = <_SpecRowData>[];
    void add(String label, String? value, {VoidCallback? onCopy}) {
      final trimmed = value?.trim();
      if (trimmed == null || trimmed.isEmpty) return;
      rows.add(_SpecRowData(label: label, value: trimmed, onCopy: onCopy));
    }

    final dateTaken = photo.dateTaken;
    if (dateTaken != null) {
      add(l10n.photosDateTaken, formatPhotoInspectorDateTime(dateTaken));
    } else if (photo.createdAt != null) {
      add(
        preferZh ? '添加时间' : 'Added',
        formatPhotoInspectorDateTime(photo.createdAt!),
      );
    }

    final resolution = photo.resolutionDisplay;
    if (resolution != null && resolution.isNotEmpty) {
      final mp = formatPhotoMegapixels(photo);
      add(l10n.photosResolution, mp != null ? '$resolution · $mp' : resolution);
    }

    final formatUpper = photo.format.trim().toUpperCase();
    final sizeText = formatFileSize(photo.fileSize);
    if (formatUpper.isNotEmpty && sizeText.isNotEmpty) {
      add(
        preferZh ? '格式与大小' : '${l10n.photosFormat} · ${l10n.photosFileSize}',
        '$formatUpper · $sizeText',
      );
    } else {
      add(l10n.photosFormat, formatUpper);
      add(l10n.photosFileSize, sizeText);
    }

    final place = photo.locationDisplay(preferZh: preferZh);
    add(l10n.photosPlace, place);

    if (photo.gpsLatitude != null && photo.gpsLongitude != null) {
      final coords =
          '${photo.gpsLatitude!.toStringAsFixed(5)}, '
          '${photo.gpsLongitude!.toStringAsFixed(5)}';
      add(
        l10n.photosCoordinates,
        coords,
        onCopy: () {
          unawaited(Clipboard.setData(ClipboardData(text: coords)));
          showOmniFeedback(
            context,
            preferZh ? '已复制坐标' : 'Coordinates copied',
            severity: OmniFeedbackSeverity.success,
          );
        },
      );
    }

    add(l10n.photosFlash, formatPhotoFlash(photo.flash, preferZh: preferZh));
    add(
      l10n.photosWhiteBalance,
      formatPhotoWhiteBalance(photo.whiteBalance, preferZh: preferZh),
    );
    add(
      l10n.photosMeteringMode,
      formatPhotoMeteringMode(photo.meteringMode, preferZh: preferZh),
    );
    return rows;
  }
}

/// 格式化日期时间为 `YYYY-MM-DD HH:mm`（供抽屉头部副题与详情行共用）。
String formatPhotoInspectorDateTime(DateTime dt) {
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '${dt.year}-$m-$d $hh:$mm';
}

/// 构造抽屉标题下方的紧凑摘要副题（拍摄/添加时间 · 分辨率或体积）。
String buildPhotoInspectorSubtitle(PhotoItem photo, {required bool preferZh}) {
  final parts = <String>[];
  final dt = photo.dateTaken ?? photo.createdAt;
  if (dt != null) {
    parts.add(formatPhotoInspectorDateTime(dt));
  }
  final mp = formatPhotoMegapixels(photo);
  if (mp != null) {
    parts.add(mp);
  } else if (photo.format.trim().isNotEmpty) {
    parts.add(photo.format.trim().toUpperCase());
  }
  if (photo.fileSize > 0 && parts.length < 3) {
    parts.add(formatFileSize(photo.fileSize));
  }
  return parts.join(' · ');
}

class _ExposureMetric {
  const _ExposureMetric({required this.label, required this.value});

  final String label;
  final String value;
}

class _CameraExposureCard extends StatelessWidget {
  const _CameraExposureCard({
    required this.photo,
    required this.cameraName,
    required this.exposureItems,
  });

  final PhotoItem photo;
  final String? cameraName;
  final List<_ExposureMetric> exposureItems;

  @override
  Widget build(BuildContext context) {
    final lens = photo.lensModel?.trim();
    final formatBadge = photo.format.trim().toUpperCase();
    return Container(
      decoration: BoxDecoration(
        color: PhotosChromeColors.tabletDrawerCardFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PhotosChromeColors.tabletDrawerCardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: context.env.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.photo_camera_outlined,
                    size: 16,
                    color: context.env.accent,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        cameraName ??
                            AppLocalizations.of(context).photosPhotoInfo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: PhotosChromeColors.whiteEB,
                          fontSize: AppTypography.bodySmall,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                      if (lens != null && lens.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          lens,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: PhotosChromeColors.white59,
                            fontSize: AppTypography.labelMicro,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (formatBadge.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: PhotosChromeColors.white12,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      formatBadge,
                      style: const TextStyle(
                        color: PhotosChromeColors.whiteC0,
                        fontSize: AppTypography.labelNano,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (exposureItems.isNotEmpty) ...[
            const Divider(
              height: 1,
              color: PhotosChromeColors.tabletDrawerDivider,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    for (var i = 0; i < exposureItems.length; i++) ...[
                      if (i > 0)
                        const VerticalDivider(
                          width: 1,
                          indent: 3,
                          endIndent: 3,
                          color: PhotosChromeColors.tabletDrawerDivider,
                        ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                exposureItems[i].value,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: PhotosChromeColors.whiteEB,
                                  fontSize: AppTypography.bodySmall,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                exposureItems[i].label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: PhotosChromeColors.white59,
                                  fontSize: AppTypography.labelNano,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SpecRowData {
  const _SpecRowData({required this.label, required this.value, this.onCopy});

  final String label;
  final String value;
  final VoidCallback? onCopy;
}

class _GroupedSpecCard extends StatelessWidget {
  const _GroupedSpecCard({required this.title, required this.rows});

  final String title;
  final List<_SpecRowData> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            title,
            style: const TextStyle(
              color: PhotosChromeColors.white59,
              fontSize: AppTypography.labelMicro,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: PhotosChromeColors.tabletDrawerCardFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: PhotosChromeColors.tabletDrawerCardBorder,
            ),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    indent: 14,
                    endIndent: 14,
                    color: PhotosChromeColors.tabletDrawerDivider,
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        rows[i].label,
                        style: const TextStyle(
                          color: PhotosChromeColors.white59,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          rows[i].value,
                          textAlign: TextAlign.right,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: PhotosChromeColors.whiteE6,
                            fontSize: AppTypography.bodySmall,
                            fontWeight: FontWeight.w500,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      if (rows[i].onCopy != null) ...[
                        const SizedBox(width: 6),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: rows[i].onCopy,
                          child: const Padding(
                            padding: EdgeInsets.all(2),
                            child: Icon(
                              Icons.copy_rounded,
                              size: 13,
                              color: PhotosChromeColors.white59,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
