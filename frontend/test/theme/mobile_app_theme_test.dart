import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/files_colors.dart';
import 'package:omninest/app/theme/feature/music_colors.dart';
import 'package:omninest/app/theme/feature/photos_colors.dart';
import 'package:omninest/app/theme/feature/reader_colors.dart';
import 'package:omninest/app/theme/feature/video_colors.dart';
import 'package:omninest/app/theme/mobile_app_theme.dart';

void main() {
  test('移动端深色主题保持暗色色板并切换 DM Sans 字体', () {
    final source = OmniNestTheme.dark();
    final resolved = MobileAppTheme.resolve(source);

    expect(resolved.brightness, Brightness.dark);
    expect(resolved.colorScheme.surface, source.colorScheme.surface);
    expect(
      resolved.textTheme.bodyMedium?.fontFamily,
      AppTypography.mobileFontFamily,
    );
  });

  test('移动端浅色主题统一模块表面和正文颜色（与桌面同色板）', () {
    final source = OmniNestTheme.light();
    final resolved = MobileAppTheme.resolve(source);
    final scheme = resolved.colorScheme;

    expect(scheme.surface, const Color(0xFFF7F8F6));
    expect(scheme.onSurface, const Color(0xFF1A1D1B));
    // 中性族仍与桌面同值；强调族跟随 MobileEnvPalette.light（深森绿 #4b633c 配纯白字）。
    expect(scheme.surfaceContainerHigh, const Color(0xFFDDE1DC));
    expect(scheme.primary, const Color(0xFF4B633C));
    expect(scheme.onPrimary, const Color(0xFFFFFFFF));
    expect(scheme.primaryContainer, const Color(0x0D121814));
    expect(scheme.onPrimaryContainer, const Color(0xFF121814));
    expect(resolved.textTheme.bodyMedium!.color, scheme.onSurface);
    expect(resolved.cardTheme.color, scheme.surfaceContainerLow);
    expect(resolved.extension<FilesColors>()!.surface, scheme.surface);
    expect(resolved.extension<PhotosColors>()!.onSurface, scheme.onSurface);
    expect(
      resolved.extension<ReaderColors>()!.onSurfaceVariant,
      scheme.onSurfaceVariant,
    );
    expect(
      resolved.extension<VideoColors>()!.surfaceContainerHigh,
      scheme.surfaceContainerHigh,
    );
    expect(
      resolved.extension<MusicColors>(),
      same(source.extension<MusicColors>()),
    );
  });
}
