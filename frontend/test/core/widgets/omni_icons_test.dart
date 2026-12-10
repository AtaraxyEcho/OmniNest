import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

void main() {
  testWidgets('全套描边图标按请求尺寸渲染且不抛异常', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    const icons = <OmniIconsData>[
      OmniIcons.home,
      OmniIcons.library,
      OmniIcons.book,
      OmniIcons.folder,
      OmniIcons.search,
      OmniIcons.bell,
      OmniIcons.clock,
      OmniIcons.sun,
      OmniIcons.moon,
      OmniIcons.cloud,
      OmniIcons.rain,
      OmniIcons.snow,
      OmniIcons.storm,
      OmniIcons.haze,
      OmniIcons.play,
      OmniIcons.pause,
      OmniIcons.next,
      OmniIcons.previous,
      OmniIcons.chevron,
      OmniIcons.more,
      OmniIcons.heart,
      OmniIcons.grid,
      OmniIcons.list,
      OmniIcons.plus,
      OmniIcons.device,
      OmniIcons.settings,
      OmniIcons.image,
      OmniIcons.film,
      OmniIcons.music,
      OmniIcons.arrow,
      OmniIcons.share,
      OmniIcons.download,
      OmniIcons.close,
      OmniIcons.queue,
      OmniIcons.shuffle,
      OmniIcons.repeat,
      OmniIcons.sparkle,
      OmniIcons.check,
      OmniIcons.pin,
      OmniIcons.eye,
      OmniIcons.type,
      OmniIcons.highlight,
      OmniIcons.rotate,
      OmniIcons.info,
      OmniIcons.undo,
      OmniIcons.select,
      OmniIcons.link,
      OmniIcons.front,
      OmniIcons.user,
      OmniIcons.users,
      OmniIcons.shield,
      OmniIcons.key,
      OmniIcons.refresh,
      OmniIcons.logout,
      OmniIcons.edit,
      OmniIcons.move,
      OmniIcons.upload,
      OmniIcons.rewind,
      OmniIcons.forward,
      OmniIcons.captions,
      OmniIcons.audio,
      OmniIcons.expand,
      OmniIcons.star,
      OmniIcons.globe,
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Wrap(
          children: [
            for (var index = 0; index < icons.length; index++)
              OmniIcon(key: ValueKey<int>(index), icon: icons[index], size: 22),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    for (var index = 0; index < icons.length; index++) {
      final size = tester.getSize(find.byKey(ValueKey<int>(index)));
      expect(size, const Size(22, 22));
    }
  });

  testWidgets('非默认尺寸同步缩放描边', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: OmniIcon(icon: OmniIcons.search, size: 44)),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(OmniIcon)), const Size(44, 44));
  });

  test('天气编码映射到描边天气图标族', () {
    expect(OmniIcons.weatherFor(100), OmniIcons.sun);
    expect(OmniIcons.weatherFor(150), OmniIcons.moon);
    expect(OmniIcons.weatherFor(305), OmniIcons.rain);
    expect(OmniIcons.weatherFor(405), OmniIcons.snow);
    expect(OmniIcons.weatherFor(999), OmniIcons.cloud);
  });
}
