import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_video_tuning.dart';

void main() {
  test('背景视频缓冲上限收敛至 8 MiB 且保留默认兼容硬解配置', () {
    expect(kBackdropVideoBufferBytes, 8 * 1024 * 1024);
    final config = backdropVideoControllerConfiguration();
    expect(config.hwdec, isNull);
  });
}
