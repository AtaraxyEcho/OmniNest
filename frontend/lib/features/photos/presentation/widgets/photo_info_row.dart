import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/app/theme/feature/photos_chrome_colors.dart';

/// 照片信息行：左标签右数值、底部分隔线（设计稿 Photo Info 行样式）。
///
/// 幻灯片 Info 面板与详情页信息侧栏共用；深色面板使用默认配色，
/// 亮色主题下由调用方传入主题化颜色。
class PhotoInfoRow extends StatelessWidget {
  const PhotoInfoRow({
    required this.label,
    required this.value,
    this.labelColor = PhotosChromeColors.white59,
    this.valueColor = PhotosChromeColors.whiteC0,
    this.dividerColor = PhotosChromeColors.white14,
    super.key,
  });

  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;
  final Color dividerColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: dividerColor)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            label,
            style: TextStyle(
              color: labelColor,
              fontSize: AppTypography.labelSmall,
              letterSpacing: 0.04,
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: valueColor,
                fontSize: AppTypography.bodySmall,
                fontWeight: FontWeight.w300,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 照片信息条目数据。
class PhotoInfoEntry {
  const PhotoInfoEntry(this.label, this.value);

  final String label;
  final String value;
}

/// 信息侧栏底部操作按钮：半透明白底圆角块，Like/Share 共用样式。
///
/// 幻灯片 Info 面板与详情页信息侧栏使用同一规格；[iconColor] 用于
/// 收藏态的玫红心形等强调色。
class PhotoPanelActionButton extends StatelessWidget {
  const PhotoPanelActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: iconColor ?? Colors.white.withValues(alpha: 0.80),
              ),
              const SizedBox(width: 8),
              // 长文案（如英文 Unfavorite）超宽时省略，避免信息面板按钮溢出。
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.80),
                    fontSize: AppTypography.bodySmall,
                    letterSpacing: 0.04,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 幻灯片 Info 与详情页信息侧栏（共享 PhotoInfoPanel）的统一字段集，
/// 有值才渲染、顺序一致。新增字段只改此处，两个宿主自动同步。
List<PhotoInfoEntry> buildPhotoInfoEntries(
  PhotoItem photo,
  AppLocalizations l10n, {
  required bool preferZh,
}) {
  final entries = <PhotoInfoEntry>[];
  void add(String label, String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return;
    entries.add(PhotoInfoEntry(label, trimmed));
  }

  add(
    l10n.photosFormat,
    photo.format.isNotEmpty ? photo.format.toUpperCase() : null,
  );
  add(l10n.photosFileSize, formatFileSize(photo.fileSize));
  add(l10n.photosResolution, photo.resolutionDisplay);
  if (photo.dateTaken != null) {
    final d = photo.dateTaken!;
    // 对齐原型 PhotoViewer.tsx:179：展示完整拍摄日期与时分（YYYY-MM-DD HH:mm）。
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    add(
      l10n.photosDateTaken,
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} $hh:$mm',
    );
  }
  add(l10n.photosBrand, photo.cameraMake);
  add(l10n.photosModel, photo.cameraModel);
  add(l10n.photosLens, photo.lensModel);
  if (photo.aperture != null) {
    add(l10n.photosAperture, 'f/${photo.aperture}');
  }
  add(l10n.photosShutterSpeed, photo.shutterSpeed);
  if (photo.iso != null) {
    add('ISO', '${photo.iso}');
  }
  if (photo.focalLength != null) {
    add(l10n.photosFocalLength, '${photo.focalLength}mm');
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
  add(l10n.photosPlace, photo.locationDisplay(preferZh: preferZh));
  if (photo.gpsLatitude != null && photo.gpsLongitude != null) {
    add(
      l10n.photosCoordinates,
      '${photo.gpsLatitude!.toStringAsFixed(6)}, ${photo.gpsLongitude!.toStringAsFixed(6)}',
    );
  }
  return entries;
}

/// 合并机身品牌与型号，自动去除诸如 `NIKON CORPORATION` + `NIKON D3100` 的前缀重复。
String? formatPhotoCameraName(PhotoItem photo) {
  final make = photo.cameraMake?.trim() ?? '';
  final model = photo.cameraModel?.trim() ?? '';
  if (make.isEmpty && model.isEmpty) return null;
  if (model.isEmpty) return make;
  if (make.isEmpty) return model;
  final firstMakeWord = make.split(RegExp(r'\s+')).first.toLowerCase();
  if (firstMakeWord.isNotEmpty && model.toLowerCase().contains(firstMakeWord)) {
    return model;
  }
  return '$make $model';
}

/// 计算并格式化百万像素标签（如 `7.3 MP`），分辨率缺失时返回 null。
String? formatPhotoMegapixels(PhotoItem photo) {
  final w = photo.width;
  final h = photo.height;
  if (w == null || h == null || w <= 0 || h <= 0) return null;
  final mp = (w * h) / 1000000.0;
  if (mp < 0.1) return null;
  return '${mp >= 10 ? mp.toStringAsFixed(0) : mp.toStringAsFixed(1)} MP';
}

/// 将 EXIF 标准数值型闪光灯码（如 `0`、`16`、`1`）转换为可读文案；非纯数字文本原样保留。
String? formatPhotoFlash(String? raw, {required bool preferZh}) {
  final trimmed = raw?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  final code = int.tryParse(trimmed);
  if (code == null) return trimmed;
  final fired = (code & 0x01) != 0;
  if (!fired) {
    return preferZh ? '未闪光' : 'Did not fire';
  }
  final auto = (code & 0x18) == 0x18;
  if (auto) {
    return preferZh ? '自动闪光' : 'Auto, fired';
  }
  return preferZh ? '已闪光' : 'Fired';
}

/// 将 EXIF 标准白平衡码（`0`=自动，`1`=手动）转换为可读文案。
String? formatPhotoWhiteBalance(String? raw, {required bool preferZh}) {
  final trimmed = raw?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return switch (trimmed) {
    '0' => preferZh ? '自动' : 'Auto',
    '1' => preferZh ? '手动' : 'Manual',
    _ => trimmed,
  };
}

/// 将 EXIF 标准测光模式码（`1`–`6`）转换为可读文案。
String? formatPhotoMeteringMode(String? raw, {required bool preferZh}) {
  final trimmed = raw?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return switch (trimmed) {
    '0' => preferZh ? '未知' : 'Unknown',
    '1' => preferZh ? '平均测光' : 'Average',
    '2' => preferZh ? '中央重点测光' : 'Center-weighted',
    '3' => preferZh ? '点测光' : 'Spot',
    '4' => preferZh ? '多点测光' : 'Multi-spot',
    '5' => preferZh ? '评价测光' : 'Pattern',
    '6' => preferZh ? '局部测光' : 'Partial',
    _ => trimmed,
  };
}
