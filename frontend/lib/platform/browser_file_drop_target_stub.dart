import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';

class BrowserFileDropTarget extends StatelessWidget {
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
  Widget build(BuildContext context) => child;
}
