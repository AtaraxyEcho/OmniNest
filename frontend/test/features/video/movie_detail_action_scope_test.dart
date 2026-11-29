import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/video/application/movie_detail_action_controller.dart';

void main() {
  test('收藏乐观覆盖按媒体 id 隔离，切换详情不会串用', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(movieDetailActionProvider.notifier);

    await controller.toggleFavorite(
      itemId: 'movie-1',
      current: false,
      apply: (_) async {},
    );

    expect(
      container.read(movieDetailActionProvider).favoriteOverrideFor('movie-1'),
      isTrue,
    );
    expect(
      container.read(movieDetailActionProvider).favoriteOverrideFor('movie-2'),
      isNull,
    );

    controller.clearFavoriteOverride();
    expect(
      container.read(movieDetailActionProvider).favoriteOverrideFor('movie-1'),
      isNull,
    );
  });
}
