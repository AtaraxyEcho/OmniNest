import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_info_panel.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_info_row.dart';

PhotoItem _richPhoto() => PhotoItem(
  id: 'photo-cat',
  fileNodeId: 'file-cat',
  title: 'StockSnap_XHBLQZQP6J',
  format: 'jpeg',
  fileSize: 5662310,
  metadataStatus: 'READY',
  favorite: true,
  createdAt: DateTime(2026, 11, 26, 10, 0),
  dateTaken: DateTime(2011, 6, 6, 18, 23),
  width: 3300,
  height: 2224,
  cameraMake: 'NIKON CORPORATION',
  cameraModel: 'NIKON D3100',
  aperture: '5.6',
  shutterSpeed: '1/125',
  iso: 800,
  focalLength: '55',
  flash: '0',
  whiteBalance: '0',
  meteringMode: '2',
);

PhotoItem _sparsePhoto() => PhotoItem(
  id: 'photo-sunset',
  fileNodeId: 'file-sunset',
  title: 'StockSnap_YI2DB9LUZE',
  format: 'jpeg',
  fileSize: 12792627,
  metadataStatus: 'READY',
  favorite: false,
  createdAt: DateTime(2026, 11, 26, 18, 30),
);

Widget _wrapTabletInspector(PhotoItem photo, {VoidCallback? onShare}) {
  return ProviderScope(
    overrides: [photoDetailProvider(photo.id).overrideWith((_) async => photo)],
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: kOmniNestLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: OmniNestTheme.from(
        AppThemePalette.dark,
      ).withEnvPalette(MobileEnvPalette.dark),
      home: MobileShellScope(
        hosted: true,
        child: Scaffold(
          body: SizedBox(
            width: 384,
            height: 760,
            child: PhotoInfoPanel(photo: photo, onShare: onShare ?? () {}),
          ),
        ),
      ),
    ),
  );
}

void main() {
  test('EXIF 编码格式化与机身去重、百万像素换算输出可读文本', () {
    final photo = _richPhoto();
    expect(formatPhotoCameraName(photo), 'NIKON D3100');
    expect(formatPhotoMegapixels(photo), '7.3 MP');
    expect(formatPhotoFlash('0', preferZh: true), '未闪光');
    expect(formatPhotoWhiteBalance('0', preferZh: true), '自动');
    expect(formatPhotoMeteringMode('2', preferZh: true), '中央重点测光');
    expect(formatPhotoMeteringMode('2', preferZh: false), 'Center-weighted');
  });

  testWidgets('平板横屏信息抽屉呈现相机曝光一体卡、可读 EXIF 与底部快捷操作', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var shared = false;
    await tester.pumpWidget(
      _wrapTabletInspector(_richPhoto(), onShare: () => shared = true),
    );
    await tester.pumpAndSettle();

    expect(find.text('NIKON D3100'), findsOneWidget);
    expect(find.text('55mm'), findsOneWidget);
    expect(find.text('f/5.6'), findsOneWidget);
    expect(find.text('1/125s'), findsOneWidget);
    expect(find.text('800'), findsOneWidget);
    expect(find.text('3300 × 2224 · 7.3 MP'), findsOneWidget);
    expect(find.text('未闪光'), findsOneWidget);
    expect(find.text('自动'), findsOneWidget);
    expect(find.text('中央重点测光'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('分享照片'));
    expect(shared, isTrue);
  });

  testWidgets('稀疏元数据照片在平板抽屉回退显示添加时间与标签空态引导', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrapTabletInspector(_sparsePhoto()));
    await tester.pumpAndSettle();

    expect(find.text('添加时间'), findsOneWidget);
    expect(find.text('2026-11-26 18:30'), findsOneWidget);
    expect(find.textContaining('暂无标签'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
