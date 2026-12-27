import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/video/domain/video_editorial_metadata.dart';

void main() {
  group('extractVideoEditorialMeta', () {
    test('提取制作公司、国家地区、连载状态与外部数据源', () {
      final meta = extractVideoEditorialMeta(const {
        'provider': 'TMDB',
        'externalId': '209867',
        'studios': ['Madhouse', 'Nippon TV'],
        'countries': ['JP'],
        'status': 'Returning Series',
      }, preferZh: true);

      expect(meta.studios, ['Madhouse', 'Nippon TV']);
      expect(meta.countries, ['日本']);
      expect(meta.statusLabel, '连载中');
      expect(meta.statusTone, VideoStatusTone.active);
      expect(meta.externalSourceLabel, 'TMDB #209867');
      expect(meta.archiveSegments, ['Madhouse · Nippon TV', '日本']);
    });

    test('英文语境下回退单值 studio 并本地化国家与完结状态', () {
      final meta = extractVideoEditorialMeta(const {
        'studio': 'Image Ten',
        'countries': ['US'],
        'status': 'Ended',
      }, preferZh: false);

      expect(meta.studios, ['Image Ten']);
      expect(meta.countries, ['United States']);
      expect(meta.statusLabel, 'Ended');
      expect(meta.statusTone, VideoStatusTone.completed);
    });
  });

  group('extractCoreVideoCrew', () {
    test('过滤 Associate Producer 与 3D Director 等杂项并合并同名主创', () {
      final credits = extractCoreVideoCrew(const [
        (name: '平原唯灯', job: 'Associate Producer', department: 'Production'),
        (name: '广住茂德', job: '3D Director', department: 'Visual Effects'),
        (name: '斋藤圭一郎', job: 'Director', department: 'Directing'),
        (name: '铃木智寻', job: 'Series Composition', department: 'Writing'),
        (name: '埃文·考尔', job: 'Original Music Composer', department: 'Sound'),
        (name: '山中一孝', job: 'Executive Producer', department: 'Production'),
        (name: '斋藤圭一郎', job: 'Writer', department: 'Writing'),
      ], preferZh: true);

      expect(credits.map((c) => c.name), ['斋藤圭一郎', '铃木智寻', '埃文·考尔', '山中一孝']);
      expect(credits.first.roleLabel, '导演 · 编剧');
      expect(credits[1].roleLabel, '系列构成');
      expect(credits[2].roleLabel, '音乐');
      expect(credits[3].roleLabel, '执行制片');
    });
  });

  group('sortCastWithPortraitsFirst', () {
    test('有真实头像的演员优先排列，无头像条目保序后置', () {
      final sorted =
          sortCastWithPortraitsFirst<({String name, String? photo})>(const [
            (name: '无头像甲', photo: null),
            (name: '种崎敦美', photo: 'https://img.test/frieren.jpg'),
            (name: '无头像乙', photo: '  '),
            (name: '市之濑加那', photo: 'https://img.test/fern.jpg'),
          ], (item) => item.photo);

      expect(sorted.map((item) => item.name), [
        '种崎敦美',
        '市之濑加那',
        '无头像甲',
        '无头像乙',
      ]);
    });
  });
}
