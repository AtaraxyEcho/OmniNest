import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:omninest/core/search/scoped_search_source.dart';
import 'package:omninest/features/search/application/file_scoped_search_source.dart';
import 'package:omninest/features/search/application/search_controller.dart';
import 'package:omninest/features/search/data/search_api.dart';
import 'package:omninest/features/search/domain/search_result.dart';

final _refHolderProvider = Provider<Ref>((ref) => ref);

class _MockSearchApi extends Mock implements SearchApi {}

void main() {
  test('文件搜索结果直达预览路由并保留来源范围', () async {
    final api = _MockSearchApi();
    when(
      () => api.search(
        'report',
        limit: any(named: 'limit'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer(
      (_) async => const [
        SearchResult(
          id: 'file-1',
          title: 'report.pdf',
          subtitle: 'Documents',
          type: 'file',
        ),
      ],
    );
    final container = ProviderContainer.test(
      overrides: [searchApiProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);

    final results = await FileScopedSearchSource().search(
      container.read(_refHolderProvider),
      'report',
    );

    expect(results.single.detailRoute, '/files/preview/file-1');
    expect(results.single.scope, ScopedSearchId.file);
  });
}
