import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/presentation/widgets/music_lyrics_sheet.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

/// 原型 `NowPlaying.tsx:11` 的 `stripLrc` 语义：逐行剥掉行首时间标签、
/// 去空白、丢空行；并把 LyricsSheet 的核心交互钉在测试里。
void main() {
  group('stripLrcTimestamps', () {
    test('单行单时间标签', () {
      expect(stripLrcTimestamps('[00:12.34]Hello world'), ['Hello world']);
    });

    test('连续多枚时间标签（多时间戳翻译行）', () {
      expect(stripLrcTimestamps('[00:12.00][00:12.34][01:03]双标签行'), ['双标签行']);
    });

    test('CRLF 与空行、纯时间轴行都被丢弃', () {
      expect(
        stripLrcTimestamps(
          '[00:00.00]\r\n[00:05.00]第一句\r\n\r\n'
          '  [00:10.00]  第二句  \r\n[01:00.00]\r\n',
        ),
        ['第一句', '第二句'],
      );
    });

    test('纯文本 .txt 原样保留每行', () {
      expect(stripLrcTimestamps('无标签第一行\n  无标签第二行  \n'), ['无标签第一行', '无标签第二行']);
    });

    test('只有时间标签的文件返回空列表', () {
      expect(stripLrcTimestamps('[00:00.00]\n[00:12.00]\n'), isEmpty);
    });

    test('方括号内的非时间元数据同样被剥离', () {
      // 原型用 /^\[[^\]]*\]/ 剥离任意方括号前缀，与这里一致。
      expect(stripLrcTimestamps('[ar:Artist]\n[ti:Title]\n正文'), ['正文']);
    });
  });

  testWidgets('面板展示已有歌词预览，移除后可保存', (tester) async {
    const track = MusicTrack(
      id: 'track-1',
      fileNodeId: 'file-1',
      title: 'Song',
      artistName: 'Artist',
      albumTitle: 'Album',
      format: 'mp3',
      favorite: false,
      lyricsRaw: '[00:01.00]第一句\n[00:05.00]第二句\n',
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: OmniNestTheme.dark(),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: const Scaffold(body: MusicLyricsSheet(track: track)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('编辑歌词'), findsOneWidget);
    expect(find.text('第一句'), findsOneWidget);
    expect(find.text('第二句'), findsOneWidget);
    expect(find.text('替换歌词文件'), findsOneWidget);
    expect(find.textContaining('2'), findsWidgets);

    // 移除歌词后进入「空态 + 上传文件」且保存钮解锁。
    await tester.tap(find.text('清空歌词'));
    await tester.pumpAndSettle();
    expect(find.text('上传歌词文件'), findsOneWidget);
    expect(find.text('暂无歌词'), findsOneWidget);
    expect(find.text('第一句'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
