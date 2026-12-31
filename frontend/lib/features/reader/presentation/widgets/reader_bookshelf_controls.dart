import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/widgets/app_dropdown.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_view_controller.dart';
import 'package:omninest/features/reader/domain/reader_category_normalizer.dart';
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
    this.isSelecting = false,
    this.onToggleSelection,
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
  final bool isSelecting;
  final VoidCallback? onToggleSelection;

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
    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    final types = <_Option<String>>[
      _Option(value: 'BOOKS', label: l10n.readerSegmentBooks),
      _Option(value: 'COMICS', label: l10n.readerSegmentComics),
    ];
    final typedItems = widget.items.where((item) {
      if (widget.view.type == 'BOOKS') return !item.isDisplayedAsComic;
      if (widget.view.type == 'COMICS') return item.isDisplayedAsComic;
      return true;
    });
    final categories = collectReaderBookCategories(
      typedItems,
      excludeComicCategory: widget.view.type == 'COMICS',
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        if (compact) {
          return _buildCompactControls(
            context: context,
            l10n: l10n,
            preferZh: preferZh,
            types: types,
            categories: categories,
          );
        }
        return _buildWideControls(
          context: context,
          l10n: l10n,
          preferZh: preferZh,
          types: types,
          categories: categories,
        );
      },
    );
  }

  Widget _buildCompactControls({
    required BuildContext context,
    required AppLocalizations l10n,
    required bool preferZh,
    required List<_Option<String>> types,
    required List<ReaderBookCategory> categories,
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
            if (widget.onToggleSelection != null)
              IconButton(
                tooltip:
                    widget.isSelecting
                        ? l10n.readerDone
                        : l10n.searchFooterSelect,
                onPressed: widget.onToggleSelection,
                icon: Icon(
                  widget.isSelecting
                      ? Icons.checklist_rounded
                      : Icons.library_add_check_outlined,
                  color: muted,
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
              const SizedBox(width: 6),
              _FilterPill(
                label: l10n.notificationFilterUnreadLabel,
                selected: widget.view.status == ReaderShelfStatus.unread,
                onTap:
                    () => widget.onStatus(
                      widget.view.status == ReaderShelfStatus.unread
                          ? ReaderShelfStatus.all
                          : ReaderShelfStatus.unread,
                    ),
              ),
              for (final type in types) ...[
                const SizedBox(width: 6),
                _FilterPill(
                  label: type.label,
                  selected: widget.view.type?.toUpperCase() == type.value,
                  onTap:
                      () => widget.onType(
                        widget.view.type?.toUpperCase() == type.value
                            ? null
                            : type.value,
                      ),
                ),
              ],
              for (final category in categories) ...[
                const SizedBox(width: 6),
                _FilterPill(
                  label: category.label(preferZh: preferZh),
                  selected: widget.view.genre == category.key,
                  onTap:
                      () => widget.onGenre(
                        widget.view.genre == category.key ? null : category.key,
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
    required bool preferZh,
    required List<_Option<String>> types,
    required List<ReaderBookCategory> categories,
  }) {
    final selectedCategory =
        categories.any((c) => c.key == widget.view.genre)
            ? widget.view.genre!
            : '';
    final controls = <Widget>[
      _selector<String>(
        value: widget.view.type ?? '',
        label: l10n.readerLabelType,
        options: [
          const _Option(value: '', label: ''),
          for (final type in types) type,
        ],
        allLabel: l10n.readerSegmentAll,
        onChanged: (value) => widget.onType(value.isEmpty ? null : value),
      ),
      if (categories.isNotEmpty)
        _selector<String>(
          value: selectedCategory,
          label: l10n.desktopReaderFacetCategory,
          options: [
            const _Option(value: '', label: ''),
            for (final category in categories)
              _Option(
                value: category.key,
                label: category.label(preferZh: preferZh),
              ),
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
          _Option(
            value: ReaderShelfStatus.unread,
            label: l10n.notificationFilterUnreadLabel,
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
            if (widget.onToggleSelection != null)
              IconButton(
                tooltip:
                    widget.isSelecting
                        ? l10n.readerDone
                        : l10n.searchFooterSelect,
                onPressed: widget.onToggleSelection,
                icon: Icon(
                  widget.isSelecting
                      ? Icons.checklist_rounded
                      : Icons.library_add_check_outlined,
                ),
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
