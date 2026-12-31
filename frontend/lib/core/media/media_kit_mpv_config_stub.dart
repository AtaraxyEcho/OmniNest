import 'package:media_kit/media_kit.dart';

/// Web 平台不含 libmpv `NativePlayer.setProperty`，此处保持空实现以免阻断 dart2js/wasm 编译。
void configureOmniNestNativePlayer(Player player, {required bool isMobile}) {}

/// Web 平台不含 libmpv 属性通道；字幕偏移由自定义覆盖层在 Dart 侧直接计算。
Future<void> setOmniNestNativePlayerProperty(
  Player player,
  String name,
  String value,
) async {}
