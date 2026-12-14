import 'package:media_kit/media_kit.dart';

/// Web 平台不含 libmpv `NativePlayer.setProperty`，此处保持空实现以免阻断 dart2js/wasm 编译。
void configureOmniNestNativePlayer(Player player, {required bool isMobile}) {}
