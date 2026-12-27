import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/video/domain/video_genre_normalizer.dart';

void main() {
  test('中文语境拆分动作冒险与 Sci-Fi & Fantasy 并去重', () {
    final result = normalizeVideoGenres(const [
      '动画',
      '动作冒险',
      'Sci-Fi & Fantasy',
      'Drama',
      'Adventure',
    ], preferZh: true);
    expect(result, equals(['动画', '动作', '冒险', '科幻', '奇幻', '剧情']));
  });

  test('英文语境拆分复合类型并保留自定义标签', () {
    final result = normalizeVideoGenres(const [
      '动作冒险',
      'Sci-Fi & Fantasy',
      'War & Politics',
      'Cult Classic',
    ], preferZh: false);
    expect(
      result,
      equals([
        'Action',
        'Adventure',
        'Sci-Fi',
        'Fantasy',
        'War',
        'Politics',
        'Cult Classic',
      ]),
    );
  });
}
