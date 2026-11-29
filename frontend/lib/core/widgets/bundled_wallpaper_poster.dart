import 'package:material_ui/material_ui.dart';

/// 登录、安装引导与公开预览共用的随包默认壁纸。
class BundledWallpaperPoster extends StatelessWidget {
  const BundledWallpaperPoster({
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.cacheWidth,
    super.key,
  });

  final BoxFit fit;
  final AlignmentGeometry alignment;
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/backdrops/default_wallpaper.jpg',
      fit: fit,
      alignment: alignment,
      cacheWidth: cacheWidth,
    );
  }
}
