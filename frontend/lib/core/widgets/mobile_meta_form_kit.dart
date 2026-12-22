import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

/// 移动端设置分组圆角卡片容器（对齐原型 `controls.tsx` `Group` / `.m-card`）。
///
/// 20dp 圆角、低透明填充与 1px 发丝描边；浅色模式落纸面白底与柔和阴影，
/// 供设置页、视觉环境、后台管理与安全分区统一消费。
class MobileSettingsGroupCard extends StatelessWidget {
  const MobileSettingsGroupCard({
    required this.children,
    this.title,
    this.note,
    this.padding = EdgeInsets.zero,
    this.showDividers = true,
    super.key,
  });

  final String? title;
  final String? note;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final bool showDividers;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final card = Container(
      decoration: BoxDecoration(
        color:
            solidSurface
                ? env.surfaceGlass
                : (isLight ? env.surfaceGlass : env.surfaceTint),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: env.line09),
        boxShadow:
            isLight && !solidSurface
                ? [
                  BoxShadow(
                    color: env.elevShadow,
                    offset: const Offset(0, 6),
                    blurRadius: 18,
                    spreadRadius: -10,
                  ),
                ]
                : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (note != null && note!.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Text(
                    note!,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      height: 1.45,
                      color: env.inkMuted,
                    ),
                  ),
                ),
                if (children.isNotEmpty) Divider(height: 1, color: env.line07),
              ],
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0 && showDividers)
                  Divider(height: 1, color: env.line07),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
    if (title == null || title!.isEmpty) {
      return card;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            title!.toUpperCase(),
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
              color: env.groupLabelInk,
            ),
          ),
        ),
        card,
      ],
    );
  }
}

/// 移动端元数据编辑表单响应式容器（对齐原型 `MetaFields.tsx` `MForm` + `metaform.css`）。
///
/// - 手机（`< 700dp`）：封面置顶单列垂直排布；
/// - 平板（`>= 700dp`）：最大宽度 720dp，左侧 210dp 封面列与右侧表单列双栏排布（间距 28dp）。
class MobileMetaForm extends StatelessWidget {
  const MobileMetaForm({
    required this.coverAside,
    required this.fields,
    super.key,
  });

  final Widget coverAside;
  final List<Widget> fields;

  static double maxWidthForSize(Size viewport) {
    return ResponsiveBreakpoints.isTabletViewport(viewport) ? 720.0 : 520.0;
  }

  static double maxWidthFor(double viewportWidth) {
    return viewportWidth >= ResponsiveBreakpoints.tabletRailStart
        ? 720.0
        : 520.0;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth >= 560 &&
            ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context));
        if (!wide) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [coverAside, const SizedBox(height: 18), ...fields],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 210, child: coverAside),
            const SizedBox(width: 28),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: fields,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 元数据表单字段容器（大写眉标 + 内容控件，对齐原型 `MField`）。
class MobileMetaField extends StatelessWidget {
  const MobileMetaField({
    required this.label,
    required this.child,
    this.bottomSpacing = 14,
    super.key,
  });

  final String label;
  final Widget child;
  final double bottomSpacing;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomSpacing),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: AppTypography.labelSmall,
                letterSpacing: 1.3,
                fontWeight: FontWeight.w700,
                color: env.groupLabelInk,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// 元数据多列等宽行（对齐原型 `MRow`：2 列或 3 列等分，间距 10dp）。
class MobileMetaRow extends StatelessWidget {
  const MobileMetaRow({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(child: children[i]),
        ],
      ],
    );
  }
}

/// 元数据封面选择器（对齐原型 `MCover`：海报 2:3 / 专辑 1:1，底部渐变 Replace 提示，
/// `Upload image` / `Use a link` 折叠切换 / `Original cover` 重置）。
class MobileMetaCoverPicker extends StatefulWidget {
  const MobileMetaCoverPicker({
    required this.preview,
    required this.replaceLabel,
    required this.uploadLabel,
    required this.useLinkLabel,
    required this.onUpload,
    this.urlController,
    this.urlHint,
    this.originalLabel,
    this.showOriginal = false,
    this.onResetOriginal,
    this.helperText,
    this.aspectRatio = 2 / 3,
    this.uploading = false,
    super.key,
  });

  final Widget preview;
  final String replaceLabel;
  final String uploadLabel;
  final String useLinkLabel;
  final VoidCallback onUpload;
  final TextEditingController? urlController;
  final String? urlHint;
  final String? originalLabel;
  final bool showOriginal;
  final VoidCallback? onResetOriginal;
  final String? helperText;
  final double aspectRatio;
  final bool uploading;

  @override
  State<MobileMetaCoverPicker> createState() => _MobileMetaCoverPickerState();
}

class _MobileMetaCoverPickerState extends State<MobileMetaCoverPicker> {
  bool _showUrl = false;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth <= 240;
        final coverWidth = stacked ? constraints.maxWidth : 104.0;
        final frame = MobilePressable(
          semanticLabel: widget.replaceLabel,
          onTap: widget.uploading ? null : widget.onUpload,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: coverWidth,
              child: AspectRatio(
                aspectRatio: widget.aspectRatio,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.preview,
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(8, 16, 8, 6),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.72),
                            ],
                          ),
                        ),
                        child: Text(
                          widget.replaceLabel,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        final controls = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _MetaActionPill(
              icon: OmniIcons.upload,
              label: widget.uploadLabel,
              busy: widget.uploading,
              onTap: widget.onUpload,
            ),
            if (widget.urlController != null) ...[
              const SizedBox(height: 8),
              _MetaActionPill(
                icon: OmniIcons.link,
                label: widget.useLinkLabel,
                active: _showUrl,
                onTap: () => setState(() => _showUrl = !_showUrl),
              ),
            ],
            if (widget.showOriginal &&
                widget.originalLabel != null &&
                widget.onResetOriginal != null) ...[
              const SizedBox(height: 8),
              _MetaActionPill(
                icon: OmniIcons.refresh,
                label: widget.originalLabel!,
                onTap: widget.onResetOriginal!,
              ),
            ],
            if (widget.helperText != null && widget.helperText!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                widget.helperText!,
                style: TextStyle(
                  fontSize: AppTypography.labelSmall,
                  height: 1.4,
                  color: env.inkMuted,
                ),
              ),
            ],
          ],
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (stacked) ...[
              frame,
              const SizedBox(height: 12),
              controls,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  frame,
                  const SizedBox(width: 14),
                  Expanded(child: controls),
                ],
              ),
            if (_showUrl && widget.urlController != null) ...[
              const SizedBox(height: 10),
              TextField(
                controller: widget.urlController,
                style: TextStyle(
                  fontSize: AppTypography.bodyMedium,
                  color: env.ink,
                ),
                decoration: InputDecoration(
                  hintText: widget.urlHint,
                  hintStyle: TextStyle(color: env.inkFaint),
                  isDense: true,
                  filled: true,
                  fillColor: env.line07,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: env.line09),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: env.line09),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: env.accentInk, width: 1.4),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _MetaActionPill extends StatelessWidget {
  const _MetaActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.busy = false,
  });

  final OmniIconsData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return MobilePressable(
      semanticLabel: label,
      onTap: busy ? null : onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? env.accent.withValues(alpha: 0.16) : env.surfaceTint,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: active ? env.accentInk : env.line10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (busy)
              SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: env.accentInk,
                ),
              )
            else
              OmniIcon(
                icon: icon,
                size: 16,
                color: active ? env.accentInk : env.ink,
              ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppTypography.bodySmall,
                  fontWeight: FontWeight.w600,
                  color: active ? env.accentInk : env.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
