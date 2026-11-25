@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/platform/browser_file_drop_target_web.dart';
import 'package:web/web.dart' as web;

void main() {
  test('浏览器拖放文件按 Blob 分块读取且保留区间语义', () async {
    final bytes = Uint8List(3 * 1024 * 1024 + 17);
    for (var index = 0; index < bytes.length; index++) {
      bytes[index] = index % 251;
    }
    final blob = web.Blob([bytes.toJS].toJS);
    final file = web.File(
      [blob].toJS,
      'large-drop.bin',
      web.FilePropertyBag(type: 'application/octet-stream'),
    );
    final dropped = BrowserDroppedFile(file);

    var chunkCount = 0;
    var largestChunk = 0;
    var total = 0;
    await for (final chunk in dropped.openRead(1024, bytes.length - 1024)) {
      chunkCount++;
      largestChunk = chunk.length > largestChunk ? chunk.length : largestChunk;
      total += chunk.length;
    }

    expect(chunkCount, greaterThan(1));
    expect(largestChunk, lessThan(bytes.length));
    expect(total, bytes.length - 2048);
    expect(await dropped.length(), bytes.length);
    expect(dropped.name, 'large-drop.bin');

    final firstChunk = await dropped.openRead().first;
    expect(firstChunk, isNotEmpty);
    expect(await dropped.readAsBytes(), bytes);
  }, timeout: const Timeout(Duration(seconds: 20)));

  testWidgets('拖放事件命中目标后回调浏览器文件', (tester) async {
    List<XFile>? received;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: BrowserFileDropTarget(
            enabled: true,
            onFilesDropped: (files) async {
              received = files;
            },
            onDragChanged: (_) {},
            child: const SizedBox(
              key: ValueKey('drop-target'),
              width: 240,
              height: 160,
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(find.byKey(const ValueKey('drop-target')));
    final transfer = web.DataTransfer();
    final file = web.File(
      [
        web.Blob([Uint8List(4).toJS].toJS),
      ].toJS,
      'drop.bin',
    );
    transfer.items.add(file);
    final event = web.DragEvent(
      'drop',
      web.DragEventInit(
        bubbles: true,
        cancelable: true,
        dataTransfer: transfer,
        clientX: rect.center.dx.toInt(),
        clientY: rect.center.dy.toInt(),
      ),
    );
    web.window.dispatchEvent(event);
    await tester.pump();

    expect(event.defaultPrevented, isTrue);
    expect(received?.single.name, 'drop.bin');
    expect(await received?.single.length(), 4);
  });

  testWidgets('嵌套拖放面只让最内层目标接收文件', (tester) async {
    List<XFile>? outerReceived;
    List<XFile>? innerReceived;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: BrowserFileDropTarget(
            enabled: true,
            onFilesDropped: (files) async => outerReceived = files,
            onDragChanged: (_) {},
            child: SizedBox(
              key: const ValueKey('outer-drop-target'),
              width: 400,
              height: 300,
              child: Center(
                child: BrowserFileDropTarget(
                  enabled: true,
                  onFilesDropped: (files) async => innerReceived = files,
                  onDragChanged: (_) {},
                  child: const SizedBox(
                    key: ValueKey('inner-drop-target'),
                    width: 200,
                    height: 140,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(
      find.byKey(const ValueKey('inner-drop-target')),
    );
    final transfer = web.DataTransfer();
    transfer.items.add(
      web.File(
        [
          web.Blob([Uint8List(4).toJS].toJS),
        ].toJS,
        'inner.bin',
      ),
    );
    final event = web.DragEvent(
      'drop',
      web.DragEventInit(
        bubbles: true,
        cancelable: true,
        dataTransfer: transfer,
        clientX: rect.center.dx.toInt(),
        clientY: rect.center.dy.toInt(),
      ),
    );
    web.window.dispatchEvent(event);
    await tester.pump();

    expect(outerReceived, isNull);
    expect(innerReceived?.single.name, 'inner.bin');
  });

  testWidgets('上层大弹层优先于底层小拖放面', (tester) async {
    List<XFile>? pageReceived;
    List<XFile>? dialogReceived;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 400,
            height: 300,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  child: BrowserFileDropTarget(
                    enabled: true,
                    onFilesDropped: (files) async => pageReceived = files,
                    onDragChanged: (_) {},
                    child: const SizedBox(
                      key: ValueKey('page-drop-target'),
                      width: 200,
                      height: 140,
                    ),
                  ),
                ),
                BrowserFileDropTarget(
                  enabled: true,
                  onFilesDropped: (files) async => dialogReceived = files,
                  onDragChanged: (_) {},
                  child: const SizedBox(
                    key: ValueKey('dialog-drop-target'),
                    width: 400,
                    height: 300,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(find.byKey(const ValueKey('page-drop-target')));
    final transfer = web.DataTransfer();
    transfer.items.add(
      web.File(
        [
          web.Blob([Uint8List(4).toJS].toJS),
        ].toJS,
        'dialog.bin',
      ),
    );
    final event = web.DragEvent(
      'drop',
      web.DragEventInit(
        bubbles: true,
        cancelable: true,
        dataTransfer: transfer,
        clientX: rect.center.dx.toInt(),
        clientY: rect.center.dy.toInt(),
      ),
    );
    web.window.dispatchEvent(event);
    await tester.pump();

    expect(pageReceived, isNull);
    expect(dialogReceived?.single.name, 'dialog.bin');
  });
}
