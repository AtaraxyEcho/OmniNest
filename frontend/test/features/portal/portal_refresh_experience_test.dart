import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/portal/application/portal_dashboard_providers.dart';

void main() {
  group('PortalDashboardActions', () {
    test('单个分区失败不阻断其余分区刷新', () async {
      final calls = <PortalDashboardSection>[];
      final actions = PortalDashboardActions({
        for (final section in PortalDashboardSection.values)
          section: () async {
            calls.add(section);
            if (section == PortalDashboardSection.video) {
              throw StateError('video unavailable');
            }
          },
      });

      final result = await actions.refreshAll();

      expect(calls.toSet(), PortalDashboardSection.values.toSet());
      expect(result.succeeded, isFalse);
      expect(result.failedSections, {PortalDashboardSection.video});
    });

    test('局部重试只执行目标分区', () async {
      var storageCalls = 0;
      var videoCalls = 0;
      final actions = PortalDashboardActions({
        PortalDashboardSection.storage: () async => storageCalls++,
        PortalDashboardSection.video: () async => videoCalls++,
      });

      final succeeded = await actions.retry(PortalDashboardSection.storage);

      expect(succeeded, isTrue);
      expect(storageCalls, 1);
      expect(videoCalls, 0);
    });
  });
}
