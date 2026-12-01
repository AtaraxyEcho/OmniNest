import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/severity_colors.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_palette.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_common_widgets.dart';

/// Frame 风格对话框：Photos 模块统一的最小化弹窗（searchFill 底、
/// 12px 圆角、衬线标题、TextButton 动作，主操作 btnBg 底、危险操作红色）。
///
/// 移动端托管态（[MobileShellScope.isHosted]）自动迁至 `showModalBottomSheet`
/// 并包裹 [MobileSheetSemantics] 与 [MobileSheetAmbience.capture]，
/// 保持与移动环境色和无障碍语义一致。

Future<T?> _showHostedFrameSheet<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext sheetContext) bodyBuilder,
  required List<Widget> Function(BuildContext sheetContext) actionsBuilder,
}) {
  final ambience = MobileSheetAmbience.capture(context);
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: context.env.sheetSolid,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder:
        (sheetContext) => MobileSheetSemantics(
          child: ambience.wrap(
            Builder(
              builder: (ctx) {
                final env = ctx.env;
                final viewInsets = MediaQuery.viewInsetsOf(ctx).bottom;
                final safeBottom = MediaQuery.paddingOf(ctx).bottom;
                return ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
                  ),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      12,
                      20,
                      20 + safeBottom + viewInsets,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(
                              color: env.line12,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        Text(
                          title,
                          style: TextStyle(
                            fontFamily: FramePalette.serifFamily,
                            fontFamilyFallback: FramePalette.serifFallback,
                            color: env.ink,
                            fontSize: AppTypography.titleLarge,
                          ),
                        ),
                        const SizedBox(height: 14),
                        bodyBuilder(ctx),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: actionsBuilder(ctx),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
  );
}

/// Frame 确认弹窗；确认返回 true，取消/关闭返回 false。
Future<bool> showFrameConfirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  bool destructive = false,
}) async {
  if (MobileShellScope.isHosted(context)) {
    final result = await _showHostedFrameSheet<bool>(
      context,
      title: title,
      bodyBuilder:
          (ctx) => Text(
            body,
            style: TextStyle(
              color: ctx.env.inkMuted,
              fontSize: AppTypography.bodyLarge,
            ),
          ),
      actionsBuilder:
          (ctx) => [
            _hostedCancelAction(ctx),
            const SizedBox(width: 8),
            FrameDialogActionButton(
              label: confirmLabel,
              destructive: destructive,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
    );
    return result ?? false;
  }
  final colors = context.frameColors;
  final result = await showWorkstationDialog<bool>(
    context: context,
    builder:
        (ctx) => AlertDialog(
          backgroundColor: colors.searchFill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: _frameDialogTitle(context, title),
          content: Text(
            body,
            style: TextStyle(
              color: colors.sub,
              fontSize: AppTypography.bodyLarge,
            ),
          ),
          actions: [
            _frameCancelAction(ctx, context),
            FrameDialogActionButton(
              label: confirmLabel,
              destructive: destructive,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
  );
  return result ?? false;
}

/// Frame 单行输入弹窗；返回输入文本（已 trim），取消返回 null。
Future<String?> showFramePromptDialog(
  BuildContext context, {
  required String title,
  String? hint,
  bool obscureText = false,
  required String confirmLabel,
}) {
  if (MobileShellScope.isHosted(context)) {
    final ambience = MobileSheetAmbience.capture(context);
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.env.sheetSolid,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: ambience.wrap(
              PhotoDialogTextField(
                builder: (ctx, controller) {
                  final env = ctx.env;
                  final viewInsets = MediaQuery.viewInsetsOf(ctx).bottom;
                  final safeBottom = MediaQuery.paddingOf(ctx).bottom;
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      12,
                      20,
                      20 + safeBottom + viewInsets,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(
                              color: env.line12,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        Text(
                          title,
                          style: TextStyle(
                            fontFamily: FramePalette.serifFamily,
                            fontFamilyFallback: FramePalette.serifFallback,
                            color: env.ink,
                            fontSize: AppTypography.titleLarge,
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: controller,
                          autofocus: true,
                          obscureText: obscureText,
                          style: TextStyle(
                            color: env.ink,
                            fontSize: AppTypography.bodyLarge,
                          ),
                          decoration: _hostedFieldDecoration(ctx, hint: hint),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            _hostedCancelAction(ctx),
                            const SizedBox(width: 8),
                            FrameDialogActionButton(
                              label: confirmLabel,
                              onPressed:
                                  () => Navigator.pop(
                                    ctx,
                                    controller.text.trim(),
                                  ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
    );
  }
  return showWorkstationDialog<String>(
    context: context,
    builder:
        (ctx) => PhotoDialogTextField(
          builder:
              (ctx, controller) => AlertDialog(
                backgroundColor: context.frameColors.searchFill,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                title: _frameDialogTitle(ctx, title),
                content: TextField(
                  controller: controller,
                  autofocus: true,
                  obscureText: obscureText,
                  style: TextStyle(
                    color: ctx.frameColors.ink,
                    fontSize: AppTypography.bodyLarge,
                  ),
                  decoration: _frameFieldDecoration(ctx, hint: hint),
                ),
                actions: [
                  _frameCancelAction(ctx, context),
                  FrameDialogActionButton(
                    label: confirmLabel,
                    onPressed: () => Navigator.pop(ctx, controller.text.trim()),
                  ),
                ],
              ),
        ),
  );
}

/// Frame 选择弹窗的单个选项。
class FrameChoice<T> {
  const FrameChoice({required this.value, required this.title, this.subtitle});

  final T value;
  final String title;

  /// 次要说明（如相册照片数）；为空时不渲染。
  final String? subtitle;
}

/// Frame 选择弹窗；返回选中项的值，取消返回 null，无选项时展示 [emptyMessage]。
Future<T?> showFrameChoiceDialog<T>(
  BuildContext context, {
  required String title,
  required List<FrameChoice<T>> choices,
  String? emptyMessage,
}) {
  final l10n = AppLocalizations.of(context);
  if (MobileShellScope.isHosted(context)) {
    return _showHostedFrameSheet<T>(
      context,
      title: title,
      bodyBuilder: (ctx) {
        final env = ctx.env;
        if (choices.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              emptyMessage ?? l10n.photosNoAlbums,
              style: TextStyle(
                color: env.inkMuted,
                fontSize: AppTypography.bodyMedium,
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final choice in choices)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => Navigator.pop(ctx, choice.value),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            choice.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: env.ink,
                              fontSize: AppTypography.bodyLarge,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (choice.subtitle != null)
                            Text(
                              choice.subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: env.inkMuted,
                                fontSize: AppTypography.bodySmall,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
      actionsBuilder: (ctx) => [_hostedCancelAction(ctx)],
    );
  }
  final colors = context.frameColors;
  return showWorkstationDialog<T>(
    context: context,
    builder:
        (ctx) => AlertDialog(
          backgroundColor: colors.searchFill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: _frameDialogTitle(ctx, title),
          content:
              choices.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      emptyMessage ?? l10n.photosNoAlbums,
                      style: TextStyle(
                        color: colors.sub,
                        fontSize: AppTypography.bodyMedium,
                      ),
                    ),
                  )
                  : ConstrainedBox(
                    // AlertDialog 会测量内容的固有宽度，shrink-wrap 视口无法回答该
                    // 查询，因此这里只能保持 SingleChildScrollView + Column。
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final choice in choices)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  hoverColor: colors.hover,
                                  onTap: () => Navigator.pop(ctx, choice.value),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          choice.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: colors.ink,
                                            fontSize: AppTypography.bodyLarge,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        if (choice.subtitle != null)
                                          Text(
                                            choice.subtitle!,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: colors.muted,
                                              fontSize: AppTypography.bodySmall,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
          actions: [_frameCancelAction(ctx, context)],
        ),
  );
}

/// Frame 新建影集弹窗；返回 (名称, 描述)，取消返回 null，名称为空不提交。
Future<(String, String)?> showFrameNewAlbumDialog(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  if (MobileShellScope.isHosted(context)) {
    final ambience = MobileSheetAmbience.capture(context);
    return showModalBottomSheet<(String, String)>(
      context: context,
      backgroundColor: context.env.sheetSolid,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: ambience.wrap(
              PhotoDialogTextField(
                builder:
                    (ctx, nameController) => PhotoDialogTextField(
                      builder: (ctx, descController) {
                        final env = ctx.env;
                        final viewInsets = MediaQuery.viewInsetsOf(ctx).bottom;
                        final safeBottom = MediaQuery.paddingOf(ctx).bottom;
                        return SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            12,
                            20,
                            20 + safeBottom + viewInsets,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: Container(
                                  width: 36,
                                  height: 4,
                                  margin: const EdgeInsets.only(bottom: 14),
                                  decoration: BoxDecoration(
                                    color: env.line12,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                              Text(
                                l10n.photosNewAlbum,
                                style: TextStyle(
                                  fontFamily: FramePalette.serifFamily,
                                  fontFamilyFallback:
                                      FramePalette.serifFallback,
                                  color: env.ink,
                                  fontSize: AppTypography.titleLarge,
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextField(
                                controller: nameController,
                                autofocus: true,
                                style: TextStyle(
                                  color: env.ink,
                                  fontSize: AppTypography.bodyLarge,
                                ),
                                decoration: _hostedFieldDecoration(
                                  ctx,
                                  hint: l10n.photosAlbumNameHint,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: descController,
                                style: TextStyle(
                                  color: env.ink,
                                  fontSize: AppTypography.bodyLarge,
                                ),
                                decoration: _hostedFieldDecoration(
                                  ctx,
                                  hint: l10n.photosAlbumDescriptionHint,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  _hostedCancelAction(ctx),
                                  const SizedBox(width: 8),
                                  FrameDialogActionButton(
                                    label: l10n.photosCreate,
                                    onPressed: () {
                                      final name = nameController.text.trim();
                                      if (name.isEmpty) return;
                                      Navigator.pop(ctx, (
                                        name,
                                        descController.text.trim(),
                                      ));
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
              ),
            ),
          ),
    );
  }
  return showWorkstationDialog<(String, String)>(
    context: context,
    builder:
        (ctx) => PhotoDialogTextField(
          builder:
              (ctx, nameController) => PhotoDialogTextField(
                builder:
                    (ctx, descController) => AlertDialog(
                      backgroundColor: ctx.frameColors.searchFill,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      title: _frameDialogTitle(ctx, l10n.photosNewAlbum),
                      // 双输入框在键盘弹出时可能超出可用高，滚动兜底。
                      content: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(
                              controller: nameController,
                              autofocus: true,
                              style: TextStyle(
                                color: ctx.frameColors.ink,
                                fontSize: AppTypography.bodyLarge,
                              ),
                              decoration: _frameFieldDecoration(
                                ctx,
                                hint: l10n.photosAlbumNameHint,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: descController,
                              style: TextStyle(
                                color: ctx.frameColors.ink,
                                fontSize: AppTypography.bodyLarge,
                              ),
                              decoration: _frameFieldDecoration(
                                ctx,
                                hint: l10n.photosAlbumDescriptionHint,
                              ),
                            ),
                          ],
                        ),
                      ),
                      actions: [
                        _frameCancelAction(ctx, context),
                        FrameDialogActionButton(
                          label: l10n.photosCreate,
                          onPressed: () {
                            final name = nameController.text.trim();
                            if (name.isEmpty) return;
                            Navigator.pop(ctx, (
                              name,
                              descController.text.trim(),
                            ));
                          },
                        ),
                      ],
                    ),
              ),
        ),
  );
}

/// Frame 弹窗主操作按钮：btnBg 底圆角 8；[destructive] 时红色底。
class FrameDialogActionButton extends StatelessWidget {
  const FrameDialogActionButton({
    required this.label,
    required this.onPressed,
    this.destructive = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.frameColors;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: destructive ? SeverityColors.danger : colors.btnBg,
        foregroundColor: destructive ? Colors.white : colors.onBtn,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(label),
    );
  }
}

Text _frameDialogTitle(BuildContext context, String title) {
  final colors = context.frameColors;
  return Text(
    title,
    style: TextStyle(
      fontFamily: FramePalette.serifFamily,
      fontFamilyFallback: FramePalette.serifFallback,
      color: colors.ink,
      fontSize: AppTypography.titleLarge,
    ),
  );
}

Widget _frameCancelAction(BuildContext ctx, BuildContext context) {
  final colors = context.frameColors;
  return TextButton(
    onPressed: () => Navigator.pop(ctx),
    child: Text(
      AppLocalizations.of(context).photosCancel,
      style: TextStyle(color: colors.sub),
    ),
  );
}

Widget _hostedCancelAction(BuildContext ctx) {
  return TextButton(
    onPressed: () => Navigator.pop(ctx),
    child: Text(
      AppLocalizations.of(ctx).photosCancel,
      style: TextStyle(color: ctx.env.inkMuted),
    ),
  );
}

InputDecoration _hostedFieldDecoration(BuildContext context, {String? hint}) {
  final env = context.env;
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: env.inkMuted),
    filled: true,
    fillColor: env.surfaceTint,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: env.line09),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: env.line09),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: env.accentInk),
    ),
  );
}

InputDecoration _frameFieldDecoration(BuildContext context, {String? hint}) {
  final colors = context.frameColors;
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: colors.muted),
    filled: true,
    fillColor: colors.hover,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: colors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: colors.accent),
    ),
  );
}
