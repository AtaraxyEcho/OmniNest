import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/desktop_np_style.dart';
import 'package:omninest/app/desktop/pages/desktop_now_playing_lyrics.dart';
import 'package:omninest/features/music/domain/music_models.dart';

import 'desktop_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<MusicLyricLine> buildLongLyrics({int count = 120}) {
    return List<MusicLyricLine>.generate(
      count,
      (i) => MusicLyricLine(
        position: Duration(seconds: i * 3),
        text: 'Desktop Lyric Line $i',
        translation: '桌面译文行 $i',
      ),
    );
  }

  Widget wrapLyrics({
    required List<MusicLyricLine> lines,
    required Stream<Duration> positionStream,
    required ValueChanged<Duration> onSeek,
    Duration initialPosition = const Duration(seconds: 30),
    bool playing = true,
    DesktopNpStyle style = const DesktopNpStyle(),
  }) {
    return wrapDesktop(
      SizedBox(
        width: 520,
        height: 480,
        child: DesktopNowPlayingLyrics(
          lines: lines,
          plainLines: const <String>[],
          position: initialPosition,
          positionStream: positionStream,
          duration: Duration(seconds: lines.length * 3),
          playing: playing,
          style: style,
          hueColor: const Color(0xFF6F9A93),
          showTranslation: true,
          onSeek: onSeek,
        ),
      ),
    );
  }

  testWidgets('桌面端百行歌词采用虚拟化挂载，仅构建视口附近可见行', (tester) async {
    final controller = StreamController<Duration>.broadcast();
    addTearDown(controller.close);
    final lines = buildLongLyrics(count: 120);

    await tester.pumpWidget(
      wrapLyrics(
        lines: lines,
        positionStream: controller.stream,
        onSeek: (_) {},
        playing: false,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(ListView), findsOneWidget);
    // 120 行歌曲只应挂载视口及缓存区内的少量行，绝非 120 行全量挂载。
    final mountedRows =
        tester
            .widgetList<RepaintBoundary>(find.byType(RepaintBoundary))
            .where(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith(
                    'desktop-lyric-row-',
                  ),
            )
            .length;
    expect(mountedRows, greaterThan(0));
    expect(mountedRows, lessThan(30));
    expect(find.text('桌面译文行 10'), findsOneWidget);
    expect(find.text('Desktop Lyric Line 115'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面端离散鼠标滚轮平滑滚动暂停跟随，点击「回到当前」弹簧回正', (tester) async {
    final controller = StreamController<Duration>.broadcast();
    addTearDown(controller.close);
    final lines = buildLongLyrics(count: 80);

    await tester.pumpWidget(
      wrapLyrics(
        lines: lines,
        positionStream: controller.stream,
        onSeek: (_) {},
        playing: false,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final listFinder = find.byType(ListView);
    final initialOffset =
        tester.widget<ListView>(listFinder).controller!.offset;

    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      pointer.hover(tester.getCenter(listFinder)),
    );
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 240)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    final scrolledOffset =
        tester.widget<ListView>(listFinder).controller!.offset;
    expect(scrolledOffset, greaterThan(initialOffset + 100));
    expect(find.text('Current'), findsOneWidget);

    await tester.tap(find.text('Current'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 450));

    final restoredOffset =
        tester.widget<ListView>(listFinder).controller!.offset;
    expect(find.text('Current'), findsNothing);
    expect((restoredOffset - initialOffset).abs(), lessThan(8.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面端点击非当前歌词行触发精准 seek 并更新激活行', (tester) async {
    final controller = StreamController<Duration>.broadcast();
    addTearDown(controller.close);
    final lines = buildLongLyrics(count: 40);
    Duration? sought;

    await tester.pumpWidget(
      wrapLyrics(
        lines: lines,
        positionStream: controller.stream,
        onSeek: (pos) => sought = pos,
        playing: false,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Desktop Lyric Line 11'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(sought, const Duration(seconds: 33));
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面端默认纯色逐字填充零 ShaderMask 嵌套', (tester) async {
    final controller = StreamController<Duration>.broadcast();
    addTearDown(controller.close);
    final lines = buildLongLyrics(count: 20);

    await tester.pumpWidget(
      wrapLyrics(
        lines: lines,
        positionStream: controller.stream,
        onSeek: (_) {},
        initialPosition: const Duration(milliseconds: 31500),
        playing: false,
        style: const DesktopNpStyle(lyricFade: 0, wordFill: true),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // lyricFade=0 且默认纯色逐字填充：整棵树不应出现任何 ShaderMask 离屏层。
    expect(find.byType(ShaderMask), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面端外部进度跳转自动解除浏览态并跟随新行', (tester) async {
    final controller = StreamController<Duration>.broadcast();
    addTearDown(controller.close);
    final lines = buildLongLyrics(count: 60);

    await tester.pumpWidget(
      wrapLyrics(
        lines: lines,
        positionStream: controller.stream,
        onSeek: (_) {},
        initialPosition: const Duration(seconds: 30),
        playing: false,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // 先滚轮进入手动浏览态。
    final listFinder = find.byType(ListView);
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      pointer.hover(tester.getCenter(listFinder)),
    );
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 240)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    expect(find.text('Current'), findsOneWidget);

    // 外部拖动进度条跳到 90s：自动退出手动浏览态并滚向第 30 行。
    await tester.pumpWidget(
      wrapLyrics(
        lines: lines,
        positionStream: controller.stream,
        onSeek: (_) {},
        initialPosition: const Duration(seconds: 90),
        playing: false,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Current'), findsNothing);
    expect(find.text('桌面译文行 30'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
