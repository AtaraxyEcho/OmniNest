import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

class BrowserFileDropTarget extends StatefulWidget {
  const BrowserFileDropTarget({
    required this.enabled,
    required this.onFilesDropped,
    required this.onDragChanged,
    required this.child,
    this.onDragUpdated,
    super.key,
  });

  final bool enabled;
  final Future<void> Function(List<XFile> files) onFilesDropped;
  final ValueChanged<bool> onDragChanged;
  final ValueChanged<Offset>? onDragUpdated;
  final Widget child;

  @override
  State<BrowserFileDropTarget> createState() => _BrowserFileDropTargetState();
}

class _BrowserFileDropTargetState extends State<BrowserFileDropTarget> {
  static final _targets = <_BrowserFileDropTargetState>[];

  bool _dragging = false;
  late final _dragEnterListener = _onDragEnter.toJS;
  late final _dragOverListener = _onDragOver.toJS;
  late final _dragLeaveListener = _onDragLeave.toJS;
  late final _dropListener = _onDrop.toJS;

  @override
  void initState() {
    super.initState();
    _targets.add(this);
    _syncListeners();
  }

  @override
  void didUpdateWidget(covariant BrowserFileDropTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncListeners();
    if (!widget.enabled && _dragging) {
      _setDragging(false);
    }
  }

  void _syncListeners() {
    if (widget.enabled) {
      web.window.addEventListener('dragenter', _dragEnterListener);
      web.window.addEventListener('dragover', _dragOverListener);
      web.window.addEventListener('dragleave', _dragLeaveListener);
      web.window.addEventListener('drop', _dropListener);
    } else {
      _removeListeners();
    }
  }

  void _removeListeners() {
    web.window.removeEventListener('dragenter', _dragEnterListener);
    web.window.removeEventListener('dragover', _dragOverListener);
    web.window.removeEventListener('dragleave', _dragLeaveListener);
    web.window.removeEventListener('drop', _dropListener);
  }

  @override
  void dispose() {
    _removeListeners();
    _targets.remove(this);
    super.dispose();
  }

  bool _contains(web.DragEvent event) {
    if (!mounted) {
      return false;
    }
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      return false;
    }
    final origin = box.localToGlobal(Offset.zero);
    return Rect.fromLTWH(
      origin.dx,
      origin.dy,
      box.size.width,
      box.size.height,
    ).contains(Offset(event.clientX.toDouble(), event.clientY.toDouble()));
  }

  bool _shouldHandle(web.DragEvent event) {
    if (!mounted || !widget.enabled) {
      return false;
    }
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      return false;
    }
    final view = View.maybeOf(context);
    if (view == null) {
      return false;
    }
    final global = Offset(event.clientX.toDouble(), event.clientY.toDouble());
    final result = HitTestResult();
    // 必须从根视图 hitTest，才能屏蔽同级 Stack / Overlay / Dialog 对底层拖放面的遮挡。
    RendererBinding.instance.hitTestInView(result, global, view.viewId);
    for (final entry in result.path) {
      if (identical(entry.target, box)) {
        return true;
      }
      for (final target in _targets) {
        if (target != this &&
            target.mounted &&
            target.widget.enabled &&
            identical(entry.target, target.context.findRenderObject())) {
          return false;
        }
      }
    }
    return false;
  }

  bool _hasFiles(web.DragEvent event) {
    final types = event.dataTransfer?.types;
    if (types == null) {
      return false;
    }
    for (var index = 0; index < types.length; index++) {
      if (types[index].toDart == 'Files') {
        return true;
      }
    }
    return false;
  }

  void _onDragEnter(web.DragEvent event) {
    if (!_hasFiles(event) || !_shouldHandle(event)) {
      _setDragging(false);
      return;
    }
    event.preventDefault();
    _setDragging(true);
  }

  void _onDragOver(web.DragEvent event) {
    if (!_hasFiles(event) || !_shouldHandle(event)) {
      _setDragging(false);
      return;
    }
    event.preventDefault();
    if (event.dataTransfer != null) {
      event.dataTransfer!.dropEffect = 'copy';
    }
    _setDragging(true);
    widget.onDragUpdated?.call(
      Offset(event.clientX.toDouble(), event.clientY.toDouble()),
    );
  }

  void _onDragLeave(web.DragEvent event) {
    if (!_contains(event) || !_shouldHandle(event)) {
      _setDragging(false);
    }
  }

  void _onDrop(web.DragEvent event) {
    if (!_shouldHandle(event)) {
      _setDragging(false);
      return;
    }
    event.preventDefault();
    _setDragging(false);
    final dropped = event.dataTransfer?.files;
    if (dropped == null || dropped.length == 0) {
      return;
    }
    final files = <XFile>[
      for (var index = 0; index < dropped.length; index++)
        BrowserDroppedFile(dropped.item(index)!),
    ];
    unawaited(widget.onFilesDropped(files));
  }

  void _setDragging(bool value) {
    if (_dragging == value) {
      return;
    }
    _dragging = value;
    widget.onDragChanged(value);
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior:
        widget.enabled ? HitTestBehavior.opaque : HitTestBehavior.deferToChild,
    child: widget.child,
  );
}

@visibleForTesting
class BrowserDroppedFile implements XFile {
  BrowserDroppedFile(this._file);

  final web.File _file;

  @override
  String get name => _file.name;

  @override
  String get path => name;

  @override
  String? get mimeType => _file.type.isEmpty ? null : _file.type;

  @override
  Future<int> length() async => _file.size;

  @override
  Future<DateTime> lastModified() async =>
      DateTime.fromMillisecondsSinceEpoch(_file.lastModified);

  @override
  Future<Uint8List> readAsBytes() async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in openRead()) {
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    final blob = _file.slice(start ?? 0, end ?? _file.size);
    final reader = web.ReadableStreamDefaultReader(blob.stream());
    var completed = false;
    try {
      while (true) {
        final result = await reader.read().toDart;
        if (result.done) {
          completed = true;
          return;
        }
        final value = result.value;
        if (value != null) {
          yield (value as JSUint8Array).toDart;
        }
      }
    } finally {
      if (!completed) {
        try {
          await reader.cancel().toDart;
        } on Object {
          // 底层流可能已报错或提前关闭，确保继续释放读取器锁。
        }
      }
      reader.releaseLock();
    }
  }

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async =>
      encoding.decode(await readAsBytes());

  @override
  Future<void> saveTo(String path) =>
      throw UnsupportedError(
        'Browser drop files cannot be saved back to a local path.',
      );
}
