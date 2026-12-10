import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/music/domain/music_visualizer_preset.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_layout_spec.dart';

/// 歌词景深：原型 `nowplaying.css:228` 的
/// `filter: blur(calc(var(--d) * .6px))`，距离取 0–3 档。
///
/// 这条阶梯是"前后景分层"的核心观感；注入了 spec 却忘了把模糊接进渲染层，
/// 界面不会报错，只会退化成一片同样的清晰字 —— 所以在这里钉住数值。
void main() {
  late MusicLyricSpec spec;

  setUp(() {
    spec = resolveMusicLyricSpec(
      PortalMusicLayout.left,
      0.86,
      activeFontSizePx: 32,
      inactiveFontSizePx: 15,
      deckEnabled: false,
    );
  });

  test('在读行不模糊', () {
    expect(musicLyricDepthBlur(spec, 0), 0);
  });

  test('每远一行增加 0.6px，且上下对称', () {
    expect(musicLyricDepthBlur(spec, 1), closeTo(0.6, 1e-9));
    expect(musicLyricDepthBlur(spec, -1), closeTo(0.6, 1e-9));
    expect(musicLyricDepthBlur(spec, 2), closeTo(1.2, 1e-9));
    expect(musicLyricDepthBlur(spec, -2), closeTo(1.2, 1e-9));
  });

  test('距离在第 3 档封顶，不再继续变糊', () {
    expect(musicLyricDepthBlur(spec, 3), closeTo(1.8, 1e-9));
    expect(
      musicLyricDepthBlur(spec, 8),
      closeTo(1.8, 1e-9),
      reason: '原型用 Math.min(3, |index - cur|) 收口',
    );
  });

  test('移动端调用的 spec 仍保持 27px 级字号，不退回桌面 44px 基准', () {
    // 27.5px 是原型移动端 `32px × scale(.855)` 的等效值；照搬两侧布局的
    // 44px 基准会把窄屏整句折行。
    expect(spec.activeFontSize, lessThan(32));
    expect(spec.activeFontSize, greaterThan(24));
  });
}
