/// Admin 通用列表组件集：筛选栏、数据表格、分页条、状态标签。
///
/// 四个列表页（会话/任务/日志/配置）共用同一套组件，保证交互
/// 与视觉词汇一致；行高固定以支持"横向滚动 + 右侧固定操作列"。
library;

import 'dart:math' as math;

import 'package:data_table_2/data_table_2.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/theme/feature/admin_colors.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_desktop_kit.dart';

export 'package:omninest/app/widgets/app_dropdown.dart';

/// 状态标签语义色。
enum AdminTagTone { success, warning, error, info, neutral }

/// 登录审计结果的三态呈现。
///
/// 注册命中强制两步验证时账号已创建、令牌未签发：既不是一次成功登录，
/// 也不是失败，单用成功/失败两态会把这类记录显示成红色失败。
(String, AdminTagTone) adminLoginResultPresentation(
  AppLocalizations l10n,
  String loginResult,
) {
  return switch (loginResult) {
    'SUCCESS' => (l10n.adminLoginSuccess, AdminTagTone.success),
    'CHALLENGE' => (l10n.adminLoginPendingTwoFactor, AdminTagTone.warning),
    _ => (l10n.adminLoginFailed, AdminTagTone.error),
  };
}

/// 语义色对应的标签配色：前景取 Admin 主题扩展的语义基色，背景为
/// 前景低透明底色，附同色描边，保证明暗两套主题下的可读性一致。
extension AdminTagToneColor on AdminTagTone {
  Color _base(BuildContext context) {
    final adminColors = context.adminColors;
    return switch (this) {
      AdminTagTone.success => adminColors.success,
      AdminTagTone.warning => adminColors.warning,
      AdminTagTone.error => adminColors.error,
      AdminTagTone.info => adminColors.info,
      AdminTagTone.neutral => adminColors.onSurfaceVariant,
    };
  }

  Color foreground(BuildContext context) => _base(context);

  Color background(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? _base(context).withValues(alpha: 0.16)
          : _base(context).withValues(alpha: 0.1);

  Color border(BuildContext context) => _base(context).withValues(alpha: 0.28);
}

/// 语义化状态标签：状态点 + 文本，胶囊描边样式。
class AdminStatusTag extends StatelessWidget {
  const AdminStatusTag({
    required this.label,
    this.tone = AdminTagTone.neutral,
    super.key,
  });

  final String label;
  final AdminTagTone tone;

  @override
  Widget build(BuildContext context) {
    final color = tone.foreground(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: tone.background(context),
        borderRadius: BorderRadius.circular(AppControlTokens.pillRadius),
        border: Border.all(color: tone.border(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
                height: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 列表列定义。
class AdminListColumn {
  const AdminListColumn({
    required this.key,
    required this.label,
    this.flex = 1,
    this.minWidth,
    this.sortable = false,
    this.numeric = false,
  });

  /// 列标识（排序回调与取值键共用）。
  final String key;
  final String label;

  /// 弹性宽度权重；设置 [minWidth] 时按最小宽度参与横向滚动分配。
  final int flex;
  final double? minWidth;
  final bool sortable;
  final bool numeric;
}

/// 单行省略文本单元格：内容被列宽截断时，悬停以 Tooltip 展示完整内容；
/// 未截断时不挂 Tooltip，避免完整可见的行也弹重复提示。
class AdminCellText extends StatefulWidget {
  const AdminCellText(this.text, {this.style, this.tooltipMessage, super.key});

  final String text;
  final TextStyle? style;

  /// 悬停展示的完整文案；缺省为 [text] 本身。需要附带额外信息
  /// （如堆栈摘要）时传入，此时不要再在外层包 Tooltip，避免嵌套双气泡。
  final String? tooltipMessage;

  @override
  State<AdminCellText> createState() => _AdminCellTextState();
}

class _AdminCellTextState extends State<AdminCellText> {
  @override
  Widget build(BuildContext context) {
    final text = Text(
      widget.text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: widget.style,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final defaultStyle = DefaultTextStyle.of(context).style;
        final painter = TextPainter(
          text: TextSpan(
            text: widget.text,
            style:
                widget.style == null
                    ? defaultStyle
                    : defaultStyle.merge(widget.style),
          ),
          textScaler:
              MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
          textDirection: Directionality.of(context),
          maxLines: 1,
        )..layout(maxWidth: constraints.maxWidth);
        final overflowed = painter.didExceedMaxLines;
        painter.dispose();
        // 富文案（如附带堆栈）包含单元格之外的信息，无论是否截断都保持可悬停；
        // 普通单元格仅在截断时挂 Tooltip。
        final richMessage =
            widget.tooltipMessage != null &&
            widget.tooltipMessage != widget.text;
        if (!overflowed && !richMessage) {
          return text;
        }
        return Tooltip(
          message: widget.tooltipMessage ?? widget.text,
          waitDuration: const Duration(milliseconds: 300),
          child: text,
        );
      },
    );
  }
}

/// 服务端排序状态。
class AdminListSort {
  const AdminListSort({required this.columnKey, required this.ascending});

  final String columnKey;
  final bool ascending;
}

/// 筛选栏：关键词 + 组合筛选控件 + 可选的展开/收起。
class AdminFilterBar extends StatefulWidget {
  const AdminFilterBar({
    required this.keyword,
    required this.onKeywordChanged,
    this.filterChildren = const <Widget>[],
    this.trailing,
    this.collapsible = false,
    this.expanded = true,
    this.onToggleExpanded,
    super.key,
  });

  final String keyword;
  final ValueChanged<String> onKeywordChanged;
  final List<Widget> filterChildren;
  final List<Widget>? trailing;

  /// 是否提供展开/收起能力；收起时仅显示关键词与前两个筛选项。
  final bool collapsible;
  final bool expanded;
  final VoidCallback? onToggleExpanded;

  @override
  State<AdminFilterBar> createState() => _AdminFilterBarState();
}

class _AdminFilterBarState extends State<AdminFilterBar> {
  /// 关键词控制器由本状态持有：每次 build 都新建 TextEditingController 会在
  /// 输入触发的重建中重置选区，中文输入法下光标跳回开头。
  late final TextEditingController _keywordController = TextEditingController(
    text: widget.keyword,
  );

  @override
  void didUpdateWidget(covariant AdminFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.keyword != widget.keyword &&
        _keywordController.text != widget.keyword) {
      _keywordController.value = TextEditingValue(
        text: widget.keyword,
        selection: TextSelection.collapsed(offset: widget.keyword.length),
      );
    }
  }

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  // 转发宿主字段，避免改写既有 build 主体。
  String get keyword => widget.keyword;
  ValueChanged<String> get onKeywordChanged => widget.onKeywordChanged;
  List<Widget> get filterChildren => widget.filterChildren;
  List<Widget>? get trailing => widget.trailing;
  bool get collapsible => widget.collapsible;
  bool get expanded => widget.expanded;
  VoidCallback? get onToggleExpanded => widget.onToggleExpanded;

  @override
  Widget build(BuildContext context) {
    final visibleFilters =
        collapsible && !expanded
            ? filterChildren.take(2).toList()
            : filterChildren;
    return Wrap(
      spacing: AppControlTokens.gapMd,
      runSpacing: AppControlTokens.gapSm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: AppControlTokens.searchFieldWidth,
          child: TextField(
            controller: _keywordController,
            keyboardType: TextInputType.webSearch,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              hintText: AppLocalizations.of(context).adminSearchHint,
            ),
            onSubmitted: onKeywordChanged,
            onChanged: onKeywordChanged,
          ),
        ),
        ...visibleFilters,
        if (collapsible)
          TextButton.icon(
            onPressed: onToggleExpanded,
            icon: Icon(
              expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
              size: 18,
            ),
            label: Text(
              expanded
                  ? AppLocalizations.of(context).adminListCollapseFilters
                  : AppLocalizations.of(context).adminListExpandFilters,
            ),
          ),
        if (trailing != null) ...trailing!,
      ],
    );
  }
}

/// 高密度数据表格：固定行高、横向滚动、右侧固定操作列、可选多选列、
/// 可排序表头。内部基于 data_table_2 的 [DataTable2]：列宽分配、横向
/// 滚动与行 hover/选中态由其维护，本类只保留页面侧的稳定 API。

/// 高密度数据表（AdminDataTable）：列定义、固定操作列与多选/排序。

/// 操作列行内图标动作：对齐 Files 工位行内操作的形态 —— 28×28 纯平
/// 悬停块（无涟漪）、14px 图标、默认灰阶、悬停提亮为前景色；语义色
/// 动作（如销毁类绯红）固定着色。[onTap] 为空呈禁用态，[busy] 以
/// 14px 进度圈占位且不响应点击。
class AdminRowIconAction extends StatefulWidget {
  const AdminRowIconAction({
    required this.tooltip,
    required this.icon,
    this.onTap,
    this.color,
    this.busy = false,
    super.key,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;

  /// 固定语义色；为空时走默认灰阶悬停逻辑。
  final Color? color;

  final bool busy;

  @override
  State<AdminRowIconAction> createState() => _AdminRowIconActionState();
}

class _AdminRowIconActionState extends State<AdminRowIconAction> {
  bool _hovering = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final adminColors = context.adminColors;
    final enabled = widget.onTap != null && !widget.busy;
    final highlighted = (_hovering || _focused) && enabled;
    final minHitSize =
        ResponsiveBreakpoints.isCompact(MediaQuery.sizeOf(context).width)
            ? 44.0
            : 36.0;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
          child: InkWell(
            onTap: enabled ? widget.onTap : null,
            onHover:
                enabled ? (value) => setState(() => _hovering = value) : null,
            onFocusChange:
                enabled ? (value) => setState(() => _focused = value) : null,
            borderRadius: BorderRadius.circular(4),
            splashFactory: NoSplash.splashFactory,
            hoverColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: minHitSize,
                minHeight: minHitSize,
              ),
              child: Center(
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color:
                        highlighted
                            ? adminColors.surfaceContainerHighest
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child:
                      widget.busy
                          ? const SizedBox.square(
                            dimension: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : Icon(
                            widget.icon,
                            size: 14,
                            color:
                                widget.color ??
                                (enabled
                                    ? (highlighted
                                        ? adminColors.onSurface
                                        : adminColors.onSurfaceVariant)
                                    : adminColors.onSurfaceVariant.withValues(
                                      alpha: 0.45,
                                    )),
                          ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdminDataTable extends StatelessWidget {
  const AdminDataTable({
    required this.columns,
    required this.rowCount,
    required this.rowCellsBuilder,
    this.actionsBuilder,
    this.showCheckboxes = false,
    this.isChecked,
    this.onRowCheck,
    this.isCheckDisabled,
    this.checkDisabledTooltip,
    this.allChecked = false,
    this.someChecked = false,
    this.onCheckAll,
    this.sort,
    this.onSort,
    this.showIndex = false,
    this.indexBase = 0,
    this.minTableWidth = 860,
    this.actionColumnWidth = 168,
    this.rowHeight = 48,
    this.emptyState,
    this.onRowTap,
    super.key,
  }) : assert(
         !showCheckboxes || (isChecked != null && onRowCheck != null),
         'showCheckboxes 需要同时提供 isChecked 与 onRowCheck',
       );

  final List<AdminListColumn> columns;
  final int rowCount;
  final List<Widget> Function(BuildContext context, int index) rowCellsBuilder;

  /// 操作列内容（每行一组操作控件）；为空时不渲染操作列。
  final List<Widget> Function(BuildContext context, int index)? actionsBuilder;

  final bool showCheckboxes;
  final bool Function(int index)? isChecked;
  final void Function(int index, bool value)? onRowCheck;

  /// 行复选框禁用判定（如不可执行批量操作的行）；为空时全部可勾选。
  final bool Function(int index)? isCheckDisabled;

  /// 禁用行复选框的悬停说明；返回非空文案时在禁用复选框上挂 Tooltip，
  /// 解释该行为何不可勾选。
  final String? Function(int index)? checkDisabledTooltip;

  final bool allChecked;
  final bool someChecked;
  final void Function(bool value)? onCheckAll;

  final AdminListSort? sort;
  final void Function(String columnKey, bool ascending)? onSort;

  /// 是否在首列渲染序号列。
  final bool showIndex;

  /// 序号基数：服务端分页下传入（页码 × 每页条数），行号 = 基数 + 行序 + 1。
  final int indexBase;

  /// 主表最小宽度（低于该宽度表格内部出现横向滚动条）。
  final double minTableWidth;

  final double actionColumnWidth;
  final double rowHeight;
  final Widget? emptyState;

  /// 行点击回调（如主从布局的选中）；为空时行不可点。
  final void Function(int index)? onRowTap;

  bool get _hasActionColumn => actionsBuilder != null;

  /// 复选框列固定宽度。
  static const _checkColumnWidth = 48.0;

  /// 序号列固定宽度。
  static const _indexColumnWidth = 64.0;

  @override
  Widget build(BuildContext context) {
    if (rowCount == 0 && emptyState != null) {
      return emptyState!;
    }
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    final leadingCount = (showCheckboxes ? 1 : 0) + (showIndex ? 1 : 0);
    int? sortIndex;
    if (sort != null) {
      final position = columns.indexWhere(
        (column) => column.key == sort!.columnKey,
      );
      if (position >= 0 && columns[position].sortable) {
        sortIndex = position + leadingCount;
      }
    }

    var fixedWidthTotal = 0.0;
    for (final column in columns) {
      if (column.minWidth != null) {
        fixedWidthTotal += column.minWidth!;
      }
    }

    final dataTable = DataTable2(
      columns: [
        if (showCheckboxes)
          DataColumn2(
            fixedWidth: _checkColumnWidth,
            label: Center(
              child: Checkbox(
                tristate: true,
                value: allChecked ? true : (someChecked ? null : false),
                onChanged:
                    onCheckAll == null
                        ? null
                        : (value) => onCheckAll!(value == true),
              ),
            ),
          ),
        if (showIndex)
          DataColumn2(
            fixedWidth: _indexColumnWidth,
            // 不覆写样式：表头文字由皮肤 dataTableTheme 统一为 mono 小标。
            label: Text(l10n.adminListIndex),
          ),
        for (final column in columns)
          DataColumn2(
            fixedWidth: column.minWidth,
            size: _columnSizeFor(column.flex),
            numeric: column.numeric,
            label: Text(column.label),
            onSort:
                column.sortable && onSort != null
                    ? (index, ascending) => onSort!(column.key, ascending)
                    : null,
          ),
      ],
      rows: [
        for (var i = 0; i < rowCount; i++)
          DataRow2(
            onTap: onRowTap == null ? null : () => onRowTap!(i),
            selected: showCheckboxes && (isChecked?.call(i) ?? false),
            cells: [
              if (showCheckboxes) _buildCheckCell(i),
              if (showIndex)
                DataCell(
                  Text(
                    '${indexBase + i + 1}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              for (final cell in rowCellsBuilder(context, i)) DataCell(cell),
            ],
          ),
      ],
      minWidth: math.max(minTableWidth, fixedWidthTotal),
      headingRowHeight: 44,
      dataRowHeight: rowHeight,
      columnSpacing: 24,
      horizontalMargin: 12,
      dividerThickness: 1,
      smRatio: 0.5,
      lmRatio: 1.5,
      sortColumnIndex: sortIndex,
      sortAscending: sort?.ascending ?? false,
      sortArrowIconColor: colors.primary,
      showCheckboxColumn: false,
      showHeadingCheckBox: false,
    );

    // DataTable2 内部使用 Flexible(tight) 布局，必须给定有界高度；
    // 其分隔线绘制在行边界上不占用高度，总高 = 表头 44 + 行数 × 行高。
    final tableHeight = 44.0 + rowCount * rowHeight;
    final boundedTable = SizedBox(height: tableHeight, child: dataTable);
    Widget tableArea = boundedTable;
    if (_hasActionColumn) {
      tableArea = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: boundedTable),
          Container(
            width: actionColumnWidth,
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: colors.outlineVariant)),
            ),
            child: _buildActionColumn(context, colors),
          ),
        ],
      );
    }
    // 边框放在 foregroundDecoration：行背景为不透明色，若用 decoration
    // 绘制边框会被行背景盖住，导致边线显示不全。直角形态无需裁切。
    return Container(
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
      ),
      child: tableArea,
    );
  }

  /// 行首复选框单元格：禁用行可附带悬停说明，解释为何不可勾选。
  DataCell _buildCheckCell(int index) {
    final disabled = isCheckDisabled?.call(index) ?? false;
    Widget checkbox = Checkbox(
      value: isChecked!(index),
      onChanged:
          disabled ? null : (value) => onRowCheck!(index, value ?? false),
    );
    final reason = disabled ? checkDisabledTooltip?.call(index) : null;
    if (reason != null && reason.isNotEmpty) {
      checkbox = Tooltip(message: reason, child: checkbox);
    }
    return DataCell(
      SizedBox(width: _checkColumnWidth, child: Center(child: checkbox)),
    );
  }

  /// flex 数值映射到 DataTable2 的 S/M/L 档位；配合 smRatio 0.5、
  /// lmRatio 1.5 保持 1:2:3 的既有列宽比例。
  ColumnSize _columnSizeFor(int flex) {
    if (flex <= 1) {
      return ColumnSize.S;
    }
    if (flex == 2) {
      return ColumnSize.M;
    }
    return ColumnSize.L;
  }

  /// 操作列表头为 DataTable2 之外的定制列，主题 headingTextStyle 不会
  /// 自动生效：按 Files 工位表头规格复刻 —— mono 小标、1.2 字距、w500、
  /// 左对齐并共享 10px 水平起点。
  TextStyle _headerStyle(BuildContext context) {
    final theme = Theme.of(context);
    return TextStyle(
      fontFamily: AppTypography.monoFamily,
      fontFamilyFallback: AppTypography.monoFamilyFallback,
      fontSize: theme.textTheme.labelSmall?.fontSize,
      letterSpacing: 1.2,
      fontWeight: FontWeight.w500,
      color: theme.colorScheme.onSurfaceVariant,
    );
  }

  /// 右侧固定操作列：表头标签与每行操作内容。分隔线绘制在行顶边（除
  /// 首行外，不占高度），与主表 DataTable2 绘制在行边界上的分隔线处于
  /// 同一 Y 坐标，保证横贯整表宽度的连续基线。
  Widget _buildActionColumn(BuildContext context, ColorScheme colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                AppLocalizations.of(context).adminListActions,
                style: _headerStyle(context),
              ),
            ),
          ),
        ),
        for (var i = 0; i < rowCount; i++)
          SizedBox(
            height: rowHeight,
            child: Container(
              decoration:
                  i == 0
                      ? null
                      : BoxDecoration(
                        border: Border(
                          top: BorderSide(color: colors.outlineVariant),
                        ),
                      ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: actionsBuilder!(context, i),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 列表分页控件：总条数与当前范围、每页条数选择、首页/末页与上/下页、
/// 数字页码（总页数 > 7 时折叠省略号）、页码跳转（总页数 > 5 时出现）
/// 与翻页加载状态。布局用 [Wrap] 承载，窄屏自动折行不溢出。

/// 分页条、列表分区骨架、空态与骨架屏。

/// 列表分区骨架：无卡片容器的标准列表分区。
///
/// 结构为标题行（标题 + 副标题 + 操作区）、可选筛选行与内容区（表格 +
/// 分页由调用方传入）。列表页统一使用本骨架，禁止卡片套列表。
class AdminTableSection extends StatelessWidget {
  const AdminTableSection({
    required this.title,
    required this.children,
    this.subtitle,
    this.trailing = const <Widget>[],
    this.filters = const <Widget>[],
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<Widget> trailing;
  final List<Widget> filters;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // 桌面统一壳：同一份列表分区在桌面收进样例卡片，标题、说明、
    // 右侧动作与筛选 chips 保持同一套排布，只是换掉外层容器。
    if (DesktopShellScope.isHosted(context)) {
      return AdminCard(
        title: title,
        subtitle: subtitle,
        action:
            trailing.isEmpty
                ? null
                : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final action in trailing) ...[
                      action,
                      if (action != trailing.last) const SizedBox(width: 8),
                    ],
                  ],
                ),
        childGap: 12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (filters.isNotEmpty) ...[
              Wrap(spacing: 6, runSpacing: 6, children: filters),
              const SizedBox(height: 12),
            ],
            ...children,
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing.isNotEmpty)
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: trailing,
              ),
          ],
        ),
        if (filters.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: filters),
        ],
        const SizedBox(height: 12),
        ...children,
      ],
    );
  }
}

/// 列表空态：左对齐行式提示（符合 admin 页面布局惯例）。
class AdminListEmptyState extends StatelessWidget {
  const AdminListEmptyState({
    required this.message,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Row(
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 18,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 12),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// 桌面列表加载时保留表格节奏；移动端继续使用轻量加载指示。
class AdminListSkeleton extends StatelessWidget {
  const AdminListSkeleton({this.rows = 8, super.key});

  final int rows;

  @override
  Widget build(BuildContext context) {
    if (DesktopShellScope.isHosted(context)) {
      return DesktopSkeletonRows(count: rows);
    }
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: SizedBox.square(
          dimension: 28,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      ),
    );
  }
}
