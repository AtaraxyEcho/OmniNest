import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

/// 卡组封面的内存解码宽度必须按档位量化，而磁盘缩放宽度固定在 1024 以避免 Hero
/// 飞行缩放期间逐帧改变磁盘缓存键引发闪烁重下。
Future<({int? memWidth, int? diskWidth})> _cacheWidthsAt(
  WidgetTester tester,
  double width,
) async {
  tester.view.physicalSize = Size(width * 4, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: OmniNestTheme.from(AppThemePalette.dark),
        home: Scaffold(
          body: Center(
            child: SizedBox.square(
              dimension: width,
              child: const MusicDeckArtwork(
                title: 'Quantized',
                imageUrl: 'https://example.com/cover.jpg',
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();

  final image = tester.widget<CachedNetworkImage>(
    find.byType(CachedNetworkImage),
  );
  return (memWidth: image.memCacheWidth, diskWidth: image.maxWidthDiskCache);
}

void main() {
  testWidgets('同一档位内的宽度变化复用同一解码宽度', (tester) async {
    final first = await _cacheWidthsAt(tester, 300);
    final second = await _cacheWidthsAt(tester, 316);
    expect(first.memWidth, 320);
    expect(second.memWidth, 320);
    expect(first.diskWidth, 1024);
  });

  testWidgets('跨过档位边界才换解码宽度', (tester) async {
    final result = await _cacheWidthsAt(tester, 321);
    expect(result.memWidth, 384);
    expect(result.diskWidth, 1024);
  });

  testWidgets('小尺寸落到下限档，不随约束继续下探', (tester) async {
    final result = await _cacheWidthsAt(tester, 44);
    expect(result.memWidth, 128);
    expect(result.diskWidth, 1024);
  });
}
