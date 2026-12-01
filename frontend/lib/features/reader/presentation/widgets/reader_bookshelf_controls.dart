import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/widgets/app_dropdown.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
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

  String _sortLabel(AppLocalizations l10n, ReaderShelfSort sort) {
    return switch (sort) {
      ReaderShelfSort.recent => l10n.readerSortRecent,
      ReaderShelfSort.title => l10n.desktopSortTitle,
      ReaderShelfSort.author => l10n.desktopSortAuthor,
      ReaderShelfSort.progress => l10n.desktopSortProgress,
      ReaderShelfSort.added => l10n.desktopSortAdded,
    };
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        if (compact) {
          return _buildCompactControls(
            context: context,
            l10n: l10n,
            types: types,
            genres: genres,
          );
        }
        return _buildWideControls(
          context: context,
          l10n: l10n,
          types: types,
          genres: genres,
        );
      },
    );
  }

  Widget _buildCompactControls({
    required BuildContext context,
    required AppLocalizations l10n,
    required List<String> types,
    required List<String> genres,
  }) {
    final hosted = MobileShellScope.isHosted(context);
    final muted =
        hosted
            ? context.env.inkMuted
            : Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: ReaderSearchField(
                controller: _search,
                onChanged: widget.onSearch,
              ),
            ),
            const SizedBox(width: 4),
            PopupMenuButton<ReaderShelfSort>(
              tooltip: l10n.filesSortBy,
              initialValue: widget.view.sort,
              onSelected: widget.onSort,
              icon: Icon(Icons.sort_rounded, color: muted),
              itemBuilder:
                  (context) => [
                    for (final sort in ReaderShelfSort.values)
                      PopupMenuItem<ReaderShelfSort>(
                        value: sort,
                        child: Row(
                          children: [
                            Expanded(child: Text(_sortLabel(l10n, sort))),
                            if (widget.view.sort == sort)
                              const Icon(Icons.check_rounded, size: 16),
                          ],
                        ),
                      ),
                  ],
            ),
            IconButton(
              tooltip:
                  widget.view.layout == ReaderShelfLayout.grid
                      ? l10n.filesViewList
                      : l10n.filesViewGrid,
              onPressed: widget.onToggleLayout,
              icon: Icon(
                widget.view.layout == ReaderShelfLayout.grid
                    ? Icons.view_list_rounded
                    : Icons.grid_view_rounded,
                color: muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterPill(
                label: l10n.readerSegmentAll,
                selected:
                    widget.view.status == ReaderShelfStatus.all &&
                    widget.view.type == null &&
                    widget.view.genre == null,
                onTap: () {
                  widget.onStatus(ReaderShelfStatus.all);
                  widget.onType(null);
                  widget.onGenre(null);
                },
              ),
              const SizedBox(width: 6),
              _FilterPill(
                label: l10n.readerStatsInProgress,
                selected: widget.view.status == ReaderShelfStatus.inProgress,
                onTap:
                    () => widget.onStatus(
                      widget.view.status == ReaderShelfStatus.inProgress
                          ? ReaderShelfStatus.all
                          : ReaderShelfStatus.inProgress,
                    ),
              ),
              const SizedBox(width: 6),
              _FilterPill(
                label: l10n.readerStatsCompleted,
                selected: widget.view.status == ReaderShelfStatus.completed,
                onTap:
                    () => widget.onStatus(
                      widget.view.status == ReaderShelfStatus.completed
                          ? ReaderShelfStatus.all
                          : ReaderShelfStatus.completed,
                    ),
              ),
              if (types.length > 1)
                for (final type in types) ...[
                  const SizedBox(width: 6),
                  _FilterPill(
                    label: type,
                    selected:
                        widget.view.type?.toUpperCase() == type.toUpperCase(),
                    onTap:
                        () => widget.onType(
                          widget.view.type?.toUpperCase() == type.toUpperCase()
                              ? null
                              : type,
                        ),
                  ),
                ],
              for (final genre in genres) ...[
                const SizedBox(width: 6),
                _FilterPill(
                  label: genre,
                  selected:
                      widget.view.genre?.toLowerCase() == genre.toLowerCase(),
                  onTap:
                      () => widget.onGenre(
                        widget.view.genre?.toLowerCase() == genre.toLowerCase()
                            ? null
                            : genre,
                      ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWideControls({
    required BuildContext context,
    required AppLocalizations l10n,
    required List<String> types,
    required List<String> genres,
  }) {
    final controls = <Widget>[
      _selector<String>(
        value: widget.view.type ?? '',
        label: l10n.readerLabelType,
        options: [
          const _Option(value: '', label: ''),
          for (final type in types) _Option(value: type, label: type),
        ],
        allLabel: l10n.readerSegmentAll,
        onChanged: (value) => widget.onType(value.isEmpty ? null : value),
      ),
      _selector<String>(
        value: widget.view.genre ?? '',
        label: l10n.readerLabelGenres,
        options: [
          const _Option(value: '', label: ''),
          for (final genre in genres) _Option(value: genre, label: genre),
        ],
        allLabel: l10n.readerSegmentAll,
        onChanged: (value) => widget.onGenre(value.isEmpty ? null : value),
      ),
      _selector<ReaderShelfStatus>(
        value: widget.view.status,
        label: l10n.filesColumnStatus,
        options: [
          _Option(value: ReaderShelfStatus.all, label: l10n.readerSegmentAll),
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
          for (final sort in ReaderShelfSort.values)
            _Option(value: sort, label: _sortLabel(l10n, sort)),
        ],
        allLabel: l10n.readerSegmentAll,
        onChanged: widget.onSort,
      ),
    ];
    return Column(
      children: [
        ReaderSearchField(controller: _search, onChanged: widget.onSearch),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var index = 0; index < controls.length; index++) ...[
              if (index > 0) const SizedBox(width: 8),
              Expanded(child: controls[index]),
            ],
            const SizedBox(width: 4),
            IconButton(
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
          ],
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

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final cs = Theme.of(context).colorScheme;
    final bg =
        selected
            ? (hosted ? context.env.accent : cs.primary)
            : (hosted ? context.env.line07 : cs.surfaceContainerHighest);
    final fg =
        selected
            ? (hosted ? context.env.onAccent : cs.onPrimary)
            : (hosted ? context.env.inkMuted : cs.onSurfaceVariant);
    final border =
        selected
            ? Colors.transparent
            : (hosted ? context.env.line10 : cs.outlineVariant);
    return Material(
      color: bg,
      shape: StadiumBorder(side: BorderSide(color: border)),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: AppTypography.labelSmall,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _Option<T> {
  const _Option({required this.value, required this.label});

  final T value;
  final String label;
}
