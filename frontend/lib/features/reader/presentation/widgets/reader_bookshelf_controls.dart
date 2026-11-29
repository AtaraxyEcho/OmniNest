import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/widgets/app_dropdown.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_view_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_search_field.dart';

/// 书架多维筛选只作用于已加载窗口，选项来自当前窗口，不触发服务端重查。
class ReaderBookshelfControls extends StatefulWidget {
  const ReaderBookshelfControls({
    required this.view,
    required this.items,
    required this.onSearch,
    required this.onStatus,
    required this.onType,
    required this.onGenre,
    required this.onSort,
    required this.onToggleLayout,
    super.key,
  });

  final ReaderBookshelfViewState view;
  final List<ReaderItem> items;
  final ValueChanged<String> onSearch;
  final ValueChanged<ReaderShelfStatus> onStatus;
  final ValueChanged<String?> onType;
  final ValueChanged<String?> onGenre;
  final ValueChanged<ReaderShelfSort> onSort;
  final VoidCallback onToggleLayout;

  @override
  State<ReaderBookshelfControls> createState() =>
      _ReaderBookshelfControlsState();
}

class _ReaderBookshelfControlsState extends State<ReaderBookshelfControls> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: widget.view.search);
  }

  @override
  void didUpdateWidget(covariant ReaderBookshelfControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.view.search != oldWidget.view.search &&
        !FocusScope.of(context).hasFocus &&
        _search.text != widget.view.search) {
      _search.text = widget.view.search;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final types =
        {for (final item in widget.items) item.itemType.toUpperCase()}.toList()
          ..sort();
    final genres =
        {
            for (final item in widget.items)
              for (final genre in item.genres ?? const <String>[]) genre,
          }.toList()
          ..sort();
    return Column(
      children: [
        ReaderSearchField(controller: _search, onChanged: widget.onSearch),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 560;
            final controls = <Widget>[
              _selector<String>(
                value: widget.view.type ?? '',
                label: l10n.readerLabelType,
                options: [
                  const _Option(value: '', label: ''),
                  for (final type in types) _Option(value: type, label: type),
                ],
                allLabel: l10n.readerSegmentAll,
                onChanged:
                    (value) => widget.onType(value.isEmpty ? null : value),
              ),
              _selector<String>(
                value: widget.view.genre ?? '',
                label: l10n.readerLabelGenres,
                options: [
                  const _Option(value: '', label: ''),
                  for (final genre in genres)
                    _Option(value: genre, label: genre),
                ],
                allLabel: l10n.readerSegmentAll,
                onChanged:
                    (value) => widget.onGenre(value.isEmpty ? null : value),
              ),
              _selector<ReaderShelfStatus>(
                value: widget.view.status,
                label: l10n.filesColumnStatus,
                options: [
                  _Option(
                    value: ReaderShelfStatus.all,
                    label: l10n.readerSegmentAll,
                  ),
                  _Option(
                    value: ReaderShelfStatus.inProgress,
                    label: l10n.readerStatsInProgress,
                  ),
                  _Option(
                    value: ReaderShelfStatus.completed,
                    label: l10n.readerStatsCompleted,
                  ),
                ],
                allLabel: l10n.readerSegmentAll,
                onChanged: widget.onStatus,
              ),
              _selector<ReaderShelfSort>(
                value: widget.view.sort,
                label: l10n.filesSortBy,
                options: [
                  _Option(
                    value: ReaderShelfSort.recent,
                    label: l10n.readerSortRecent,
                  ),
                  _Option(
                    value: ReaderShelfSort.title,
                    label: l10n.readerSortTitle,
                  ),
                  _Option(
                    value: ReaderShelfSort.progress,
                    label: l10n.readerDetailProgress,
                  ),
                ],
                allLabel: l10n.readerSegmentAll,
                onChanged: widget.onSort,
              ),
            ];
            return Column(
              children: [
                if (compact)
                  for (final control in controls)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: control,
                    )
                else
                  Row(
                    children: [
                      for (var index = 0; index < controls.length; index++) ...[
                        if (index > 0) const SizedBox(width: 8),
                        Expanded(child: controls[index]),
                      ],
                    ],
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip:
                        widget.view.layout == ReaderShelfLayout.grid
                            ? l10n.filesViewList
                            : l10n.filesViewGrid,
                    onPressed: widget.onToggleLayout,
                    icon: Icon(
                      widget.view.layout == ReaderShelfLayout.grid
                          ? Icons.view_list_rounded
                          : Icons.grid_view_rounded,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _selector<T>({
    required T value,
    required String label,
    required List<_Option<T>> options,
    required String allLabel,
    required ValueChanged<T> onChanged,
  }) {
    return AppDropdown<T>(
      value: value,
      label: label,
      dense: true,
      placeholder: allLabel,
      items: [
        for (final option in options)
          AppDropdownItem(
            value: option.value,
            label: option.label.isEmpty ? allLabel : option.label,
          ),
      ],
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
    );
  }
}

class _Option<T> {
  const _Option({required this.value, required this.label});

  final T value;
  final String label;
}
