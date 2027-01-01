import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_pager.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/admin/application/admin_log_csv.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';
import 'package:omninest/features/admin/domain/admin_paging.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_list_components.dart';

/// 原型 Operations/System logs（`Admin.tsx:157-175` + `more.css:39-44`）：
/// 单行工具栏（搜索 + 级别筛选胶囊 + 来源下拉 + 右侧导出 CSV）+
/// 自适应高度圆角边框日志表（时间 / 级别 / 来源等宽码 / 日志摘要 / 点击展开详情）+ 翻页条。
class AdminSystemLogsPage extends ConsumerStatefulWidget {
  const AdminSystemLogsPage({super.key});

  @override
  ConsumerState<AdminSystemLogsPage> createState() =>
      _AdminSystemLogsPageState();
}

class _AdminSystemLogsPageState extends ConsumerState<AdminSystemLogsPage> {
  static const _pageSizes = <int>[20, 50, 100];
  static const _levels = <String>['ALL', 'ERROR', 'WARN', 'INFO', 'DEBUG'];

  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  CancelToken? _exportCancelToken;
  bool _exporting = false;
  int _page = 0;
  int _size = 20;
  String _level = 'ALL';
  String _source = 'ALL';
  String _query = '';
  String? _expandedId;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _exportCancelToken?.cancel('disposed');
    _searchController.dispose();
    super.dispose();
  }

  AdminSystemLogPageQuery get _pageQuery => (
    page: _page,
    size: _size,
    level: _level,
    source: _source,
    query: _query,
  );

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      Duration(milliseconds: MotionToken.fast.inMilliseconds + 100),
      () {
        if (!mounted) return;
        setState(() {
          _query = value.trim();
          _page = 0;
          _expandedId = null;
        });
      },
    );
  }

  Future<void> _export() async {
    if (_exporting) return;
    final l10n = AppLocalizations.of(context);
    final level = _level == 'ALL' ? '' : _level;
    final source = _source == 'ALL' ? '' : _source;
    final query = _query;
    final cancelToken = CancelToken();
    _exportCancelToken = cancelToken;
    setState(() => _exporting = true);
    try {
      final entries = await ref
          .read(adminOperationsActionsProvider)
          .exportSystemLogs(
            level: level,
            source: source,
            query: query,
            cancelToken: cancelToken,
          );
      if (!mounted || cancelToken.isCancelled) return;
      final csvInput = (
        header: <String>[
          l10n.adminLogTime,
          l10n.adminFilterStatus,
          l10n.adminSystemLogSource,
          l10n.adminSystemLogMessage,
        ],
        rows: <List<String>>[
          for (final entry in entries)
            <String>[entry.timestamp, entry.level, entry.source, entry.message],
        ],
      );
      // 大日志 CSV 拼接在原生平台转入后台 Isolate，避免导出数万行时主线程掉帧。
      final csv =
          kIsWeb
              ? _encodeSystemLogsCsv(csvInput)
              : await compute(_encodeSystemLogsCsv, csvInput);
      if (!mounted || cancelToken.isCancelled) return;
      final path = await saveAdminCsvToDisk(
        suggestedName: 'system-logs.csv',
        csv: csv,
      );
      if (!mounted || path == null) return;
      showOmniFeedback(
        context,
        l10n.adminCsvExported,
        severity: OmniFeedbackSeverity.success,
      );
    } on DioException catch (error) {
      if (CancelToken.isCancel(error) || !mounted) return;
      showOmniFeedback(
        context,
        l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
        severity: OmniFeedbackSeverity.error,
      );
    } on Object catch (error) {
      if (!mounted || cancelToken.isCancelled) return;
      showOmniFeedback(
        context,
        l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (identical(_exportCancelToken, cancelToken)) {
        _exportCancelToken = null;
      }
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final pageAsync = ref.watch(adminSystemLogPageProvider(_pageQuery));
    final page = pageAsync.asData?.value;
    final sources = <String>{
      'ALL',
      ...?page?.sources,
      if (_source != 'ALL') _source,
    }.toList(growable: false);
    final totalAll = page?.totalElements ?? 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 样例 Toolbar：搜索 + 级别胶囊 + 来源下拉，右侧对齐 Export CSV。
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 260,
                    child: DesktopTextField(
                      controller: _searchController,
                      hint: l10n.adminSearchHint,
                      prefixIcon: DesktopIcons.search,
                      height: DesktopMetrics.searchBoxHeight,
                      clearable: true,
                      onChanged: _onSearchChanged,
                    ),
                  ),
                  for (final level in _levels)
                    DesktopChipButton(
                      label:
                          level == 'ALL'
                              ? '${l10n.adminAll} · $totalAll'
                              : '$level · ${page?.levelCounts[level] ?? 0}',
                      selected: _level == level,
                      onTap: () {
                        setState(() {
                          _level = level;
                          _page = 0;
                          _expandedId = null;
                        });
                      },
                    ),
                  if (page != null)
                    SizedBox(
                      width: 170,
                      child: DesktopSelect<String>(
                        value: sources.contains(_source) ? _source : 'ALL',
                        variant: DesktopSelectVariant.small,
                        height: DesktopMetrics.searchBoxHeight,
                        options: [
                          for (final source in sources)
                            DesktopSelectOption<String>(
                              value: source,
                              label: source == 'ALL' ? l10n.adminAll : source,
                            ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _source = value;
                            _page = 0;
                            _expandedId = null;
                          });
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            DesktopButton(
              label: l10n.adminListExportCsv,
              icon: DesktopIcons.download,
              variant: DesktopButtonVariant.ghost,
              onPressed: page == null || _exporting ? null : _export,
            ),
          ],
        ),
        const SizedBox(height: 14),
        pageAsync.when(
          loading: () => const AdminListSkeleton(rows: 8),
          error:
              (error, _) => Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.adminLoadFailed(
                        userFacingErrorText(error, l10n: l10n),
                      ),
                      style: DesktopType.caption(skin.bad),
                    ),
                  ),
                  DesktopButton(
                    label: l10n.coreRetry,
                    variant: DesktopButtonVariant.soft,
                    onPressed:
                        () => ref.invalidate(
                          adminSystemLogPageProvider(_pageQuery),
                        ),
                  ),
                ],
              ),
          data: (result) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (result.items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 36),
                    child: Column(
                      children: [
                        Icon(DesktopIcons.search, size: 20, color: skin.text3),
                        const SizedBox(height: 8),
                        Text(
                          l10n.adminNoMatch,
                          style: DesktopType.caption(skin.text3),
                        ),
                      ],
                    ),
                  )
                else
                  // 对齐 more.css:39 `.logs`：圆角细线边框包裹所有日志行，自适应高度。
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        DesktopMetrics.radiusMd,
                      ),
                      border: Border.all(color: skin.line),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < result.items.length; i++)
                          _SystemLogRow(
                            entry: result.items[i],
                            first: i == 0,
                            expanded: _expandedId == result.items[i].id,
                            onTap:
                                () => setState(
                                  () =>
                                      _expandedId =
                                          _expandedId == result.items[i].id
                                              ? null
                                              : result.items[i].id,
                                ),
                          ),
                      ],
                    ),
                  ),
                DesktopPager(
                  page: result.page,
                  pageSize: _size,
                  totalItems: result.totalElements,
                  pageSizeOptions: _pageSizes,
                  onPageChanged:
                      (value) => setState(() {
                        _page = value;
                        _expandedId = null;
                      }),
                  onPageSizeChanged:
                      (value) => setState(() {
                        _size = value;
                        _page = 0;
                        _expandedId = null;
                      }),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SystemLogRow extends StatelessWidget {
  const _SystemLogRow({
    required this.entry,
    required this.first,
    required this.expanded,
    required this.onTap,
  });

  final AdminSystemLogItem entry;
  final bool first;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final upper = entry.level.toUpperCase();
    final levelTone = switch (upper) {
      'ERROR' => skin.bad,
      'WARN' => skin.warn,
      'INFO' => skin.accent,
      _ => skin.text3,
    };
    final msgColor = switch (upper) {
      'ERROR' => skin.bad,
      'WARN' => skin.warn,
      _ => skin.text,
    };
    return DesktopHover(
      builder:
          (context, hovered) => Container(
            decoration: BoxDecoration(
              color:
                  expanded
                      ? skin.raise
                      : hovered
                      ? skin.raise2
                      : Colors.transparent,
              border: first ? null : Border(top: BorderSide(color: skin.line)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: onTap,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 14,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 142,
                            child: Text(
                              _systemLogTimestamp(entry.timestamp),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.numeric(skin.text3),
                            ),
                          ),
                          SizedBox(
                            width: 68,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: DesktopChip(upper, tone: levelTone),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 120,
                            child: Text(
                              entry.source,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.mono(skin.text3),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              entry.message,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.dense(msgColor),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AnimatedRotation(
                            turns: expanded ? 0.5 : 0.0,
                            duration: DesktopMotion.of(
                              context,
                              DesktopMotion.fast,
                            ),
                            child: Icon(
                              DesktopIcons.chevDown,
                              size: 14,
                              color: skin.text3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  curve: DesktopMotion.ease,
                  alignment: Alignment.topCenter,
                  child:
                      expanded
                          ? Container(
                            width: double.infinity,
                            margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: skin.bg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: skin.line),
                            ),
                            child: SelectableText(
                              '#${entry.id}  ${entry.timestamp}\n'
                              '[$upper] ${entry.source}: ${entry.message}',
                              style: DesktopType.mono(skin.text2),
                            ),
                          )
                          : const SizedBox(width: double.infinity, height: 0),
                ),
              ],
            ),
          ),
    );
  }
}

String _encodeSystemLogsCsv(
  ({List<String> header, List<List<String>> rows}) input,
) {
  return adminCsvDocument(header: input.header, rows: input.rows);
}

String _systemLogTimestamp(String value) {
  final parsed = DateTime.tryParse(value)?.toLocal();
  if (parsed == null) return value;
  String pad(int part) => part.toString().padLeft(2, '0');
  return '${parsed.year}-${pad(parsed.month)}-${pad(parsed.day)} '
      '${pad(parsed.hour)}:${pad(parsed.minute)}:${pad(parsed.second)}';
}
