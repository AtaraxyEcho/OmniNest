import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';

/// 标记当前子树渲染于移动端工位底部面板内。
///
/// [WorkstationDialogFrame] 读取该标记后切换为无边框的 sheet 分区形态
/// （把手、顶部圆角与面板底色由本面板承担，框架只保留内容结构）。
class WorkstationSheetAmbient extends InheritedWidget {
  const WorkstationSheetAmbient({required super.child, super.key});

  static bool isActive(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WorkstationSheetAmbient>() !=
      null;

  @override
  bool updateShouldNotify(WorkstationSheetAmbient oldWidget) => false;
}

/// 工位弹窗的移动端形态：底部玻璃面板（把手 + 顶部圆角 + 发丝顶线）。
///
/// 由 `showWorkstationDialog` 在 MobileShellScope 托管态自动分流调用，
/// 调用方与桌面路径共用同一 builder 与返回值语义。面板手机全幅、
/// ≥600 限宽 520 居中，高度封顶 85% 视口，键盘弹起随 viewInsets 抬升；
/// 在面板内再次打开工位弹窗时由路由栈自然叠加，上层面板覆盖下层。
Future<T?> showWorkstationMobileSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool dismissible = true,
  bool useRootNavigator = true,
}) {
  // 根导航路由会逃逸移动壳层的暗色 Theme：在调用点捕获宿主主题并在
  // 面板内重建，保证浅色根主题下 sheet 内容不会翻白。
  final ambientTheme = Theme.of(context);
  return showMobileModalSheet<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    isScrollControlled: true,
    // 遮罩恒为 dismissible：ModalBarrier 在不可关闭时被点击会发系统 alert
    // （Windows 上就是 MessageBeep）。不可关闭语义交给 PopScope，
    // 点遮罩只会静默地尝试 pop 并被拦下；拖拽仍按 dismissible 关闭。
    isDismissible: true,
    enableDrag: dismissible,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final tabletModal = isMobileTabletModal(sheetContext);
      return MobileSheetSemantics(
        child: PopScope(
          canPop: dismissible,
          child: Theme(
            data: ambientTheme,
            // 平板居中弹窗已由 showMobileModalSheet 统一施加键盘底距与 560dp 居中约束，
            // 此处仅在手机底部抽屉分支补充 viewInsets，避免平板出现双倍键盘底距与 520 缩窄。
            child: Padding(
              padding: EdgeInsets.only(
                bottom:
                    tabletModal
                        ? 0
                        : MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: Align(
                alignment:
                    tabletModal ? Alignment.center : Alignment.bottomCenter,
                heightFactor: 1.0,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: tabletModal ? 560 : 520,
                    maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
                  ),
                  child: ClipRRect(
                    borderRadius: mobileSheetBorderRadius(sheetContext),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.env.sheetSolid,
                        borderRadius: mobileSheetBorderRadius(sheetContext),
                        border:
                            isMobileTabletModal(sheetContext)
                                ? Border.all(color: context.env.line13)
                                : Border(
                                  top: BorderSide(color: context.env.line13),
                                ),
                        boxShadow: [
                          BoxShadow(
                            color: context.env.sheetGlow,
                            blurRadius: 50,
                            offset: const Offset(0, -20),
                          ),
                        ],
                      ),
                      child: SafeArea(
                        top: false,
                        bottom: !tabletModal,
                        child: WorkstationSheetAmbient(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const WorkstationSheetHandle(),
                              Flexible(
                                child: Builder(
                                  builder:
                                      (contentContext) =>
                                          builder(contentContext),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// 面板顶部自绘把手（36×4 白 22%），与账户面板同规格。
class WorkstationSheetHandle extends StatelessWidget {
  const WorkstationSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    if (isMobileTabletModal(context)) {
      return const SizedBox(height: 12);
    }
    return Center(
      child: Container(
        key: const ValueKey<String>('workstation-sheet-handle'),
        width: 40,
        height: 5,
        margin: const EdgeInsets.only(top: 10, bottom: 14),
        decoration: BoxDecoration(
          color: context.env.line25,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}
