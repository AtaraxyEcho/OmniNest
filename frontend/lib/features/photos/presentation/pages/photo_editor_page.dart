import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';

import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/navigation/navigation_extensions.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_editor_configs.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';

/// 照片编辑页面：基于 pro_image_editor 的整图编辑（裁剪/滤镜/调参等）。
///
/// 编辑完成后将产出的整图字节提交后端，保存为新的编辑版本（可回滚）。
class PhotoEditorPage extends ConsumerWidget {
  const PhotoEditorPage({required this.photoId, super.key});

  final String photoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photoAsync = ref.watch(photoDetailProvider(photoId));
    // 图片编辑器为暗色沉浸场景（与查看器一致）：强制暗色 MobileEnvPalette 并保留用户强调色，
    // 消除浅色模式下白字状态栏叠加 #F2F2F7 画布的极性冲突。
    final appearanceAccent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final darkEnv = MobileEnvPalette.resolveFor(
      brightness: Brightness.dark,
      accent: appearanceAccent,
      solidSurface: solidSurface,
    );
    return photoAsync.when(
      data:
          (photo) =>
              !photo.isVideo && (photo.hasCover || photo.sourceUrl != null)
                  // 编辑器内部 SafeArea 会把手势导航区让出；外层铺满纯黑，
                  // 避免路由透明背景把 Portal 背景从底栏空隙露出来。
                  ? AnnotatedRegion<SystemUiOverlayStyle>(
                    value: SystemUiOverlayStyle.light,
                    child: Theme(
                      data: OmniNestTheme.dark().withEnvPalette(darkEnv),
                      child: Scaffold(
                        backgroundColor: Colors.black,
                        body: ProImageEditor.network(
                          photo.sourceUrl ?? photo.coverUrl!,
                          configs: buildPhotoEditorConfigs(
                            AppLocalizations.of(context),
                            darkEnv,
                          ),
                          callbacks: ProImageEditorCallbacks(
                            onImageEditingComplete: (bytes) async {
                              await _saveEditedImage(context, ref, bytes);
                            },
                            onCloseEditor:
                                (_) => context.popOrGo('/photos/$photoId'),
                          ),
                        ),
                      ),
                    ),
                  )
                  : Scaffold(
                    backgroundColor: context.env.stage,
                    body: SafeArea(
                      top: false,
                      child: Column(
                        children: [
                          MobileModuleHeader(
                            title:
                                AppLocalizations.of(context).photosBackToPhotos,
                            subtitle: '',
                            onBack: () => context.popOrGo('/photos/$photoId'),
                          ),
                          Expanded(
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  OmniIcon(
                                    icon: OmniIcons.image,
                                    color: context.env.ink.withValues(
                                      alpha: 0.4,
                                    ),
                                    size: 56,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    AppLocalizations.of(
                                      context,
                                    ).photosEditSourceUnavailable,
                                    style: TextStyle(
                                      color: context.env.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
      error:
          (error, _) => Scaffold(
            backgroundColor: context.env.stage,
            body: SafeArea(
              top: false,
              child: Column(
                children: [
                  MobileModuleHeader(
                    title: AppLocalizations.of(context).photosBackToPhotos,
                    subtitle: '',
                    onBack: () => context.popOrGo('/photos/$photoId'),
                  ),
                  Expanded(
                    child: AppErrorView(
                      message:
                          describeUserFacingError(
                            error,
                            l10n: AppLocalizations.of(context),
                          ).displayMessage,
                      onRetry:
                          () => ref.invalidate(photoDetailProvider(photoId)),
                    ),
                  ),
                ],
              ),
            ),
          ),
      loading:
          () => Scaffold(
            backgroundColor: context.env.stage,
            body: SafeArea(
              top: false,
              child: Column(
                children: [
                  MobileModuleHeader(
                    title: AppLocalizations.of(context).photosBackToPhotos,
                    subtitle: '',
                    onBack: () => context.popOrGo('/photos/$photoId'),
                  ),
                  const Expanded(child: Center(child: AppLoading())),
                ],
              ),
            ),
          ),
    );
  }

  /// 提交编辑结果；成功后由 onCloseEditor 返回详情页，失败时停留编辑器并提示。
  Future<void> _saveEditedImage(
    BuildContext context,
    WidgetRef ref,
    Uint8List bytes,
  ) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    // 整图上传可能耗时数秒；保存期间用不可取消的遮罩明确告知正在提交。
    // 保留具体路由而不是 pop 栈顶：保存期间若有其它全局弹窗入栈，pop 会关错那一层。
    //
    // 遮罩必须 dismissible：`barrierDismissible: false` 时点击遮罩会走
    // `SystemSound.play(alert)`，Windows 上就是一声系统「叮」。不可取消语义
    // 交给 PopScope —— 点遮罩只会静默地尝试 pop 并被拦下。
    final savingRoute = DialogRoute<void>(
      context: context,
      barrierDismissible: true,
      builder:
          (_) =>
              const PopScope(canPop: false, child: Center(child: AppLoading())),
    );
    unawaited(navigator.push(savingRoute));
    void dismissSavingOverlay() {
      if (savingRoute.isActive) {
        navigator.removeRoute(savingRoute);
      }
    }

    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .applyEditedImage(photoId, bytes);
      dismissSavingOverlay();
      if (!context.mounted) {
        return;
      }
      ref.invalidate(photoDetailProvider(photoId));
      showOmniFeedback(
        context,
        l10n.photosEditSaved,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      dismissSavingOverlay();
      if (context.mounted) {
        final detail =
            describeUserFacingError(error, l10n: l10n).displayMessage;
        showOmniFeedback(
          context,
          '${l10n.photosSaveFailed}: $detail',
          severity: OmniFeedbackSeverity.error,
        );
      }
      rethrow;
    }
  }
}
