// 视觉基线共用的字体装载：不装字体时 flutter test 用占位字体，
// 每个字形都是一块实心矩形，看不出真实的字重与可读性。
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadGoldenFonts() async {
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-VF.ttf'));
  final dmSans =
      FontLoader('DMSans')
        ..addFont(rootBundle.load('assets/fonts/DMSans-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/DMSans-Medium.ttf'))
        ..addFont(rootBundle.load('assets/fonts/DMSans-SemiBold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/DMSans-Bold.ttf'));
  final notoSans = FontLoader('NotoSansSC')
    ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
  final icons = FontLoader('MaterialIcons')..addFont(_loadMaterialIcons());
  // 衬线与可变字族随 pubspec.yaml 同步加载；已移除的静态 Inter-* 与 JetBrainsMono 不再引用。
  final serif = FontLoader('InstrumentSerif')
    ..addFont(rootBundle.load('assets/fonts/InstrumentSerif-Regular.ttf'));
  final newsreader = FontLoader('Newsreader')
    ..addFont(rootBundle.load('assets/fonts/Newsreader-VF.ttf'));
  await Future.wait(<Future<void>>[
    inter.load(),
    dmSans.load(),
    notoSans.load(),
    icons.load(),
    serif.load(),
    newsreader.load(),
  ]);
}

Future<ByteData> _loadMaterialIcons() async {
  var directory = File(Platform.resolvedExecutable).parent;
  final separator = Platform.pathSeparator;
  for (var level = 0; level < 8; level++) {
    final fontFile = File(
      <String>[
        directory.path,
        'bin',
        'cache',
        'artifacts',
        'material_fonts',
        'MaterialIcons-Regular.otf',
      ].join(separator),
    );
    if (await fontFile.exists()) {
      final bytes = await fontFile.readAsBytes();
      return ByteData.sublistView(Uint8List.fromList(bytes));
    }
    directory = directory.parent;
  }
  throw StateError('无法定位 Flutter Material Icons 字体。');
}
