import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyRepeatEvent, LogicalKeyboardKey, TextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/error_codes.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/window/window_chrome_controller.dart';

/// 以三端原生形态弹出统一的在线元数据匹配工作台：
/// - 桌面托管态：走全窗口虚化玻璃弹窗 [showDesktopDialog]；
/// - 平板视口（短边 >= 700dp）：走居中玻璃大窗 [MobileSheetPresentation.dialog]（限宽 920dp）；
/// - 手机视口：走贴底大玻璃抽屉 [MobileSheetPresentation.bottomSheet]（支持下拉与键盘避让）。
Future<T?> showMetadataMatchModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  if (DesktopShellScope.isHosted(context)) {
    // showDesktopDialog 把弹层插入 rootOverlay（位于 DesktopShellScope / DesktopRouterScope 上方），
    // 必须显式透传作用域，否则弹层内部既无法判定桌面托管态，也无法直达配置中心路由。
    final shellScope =
        context.dependOnInheritedWidgetOfExactType<DesktopShellScope>();
    final routerScope =
        context.dependOnInheritedWidgetOfExactType<DesktopRouterScope>();
    return showDesktopDialog<T>(
      context,
      builder: (dialogContext) {
        Widget child = DesktopShellScope(
          hosted: true,
          backdropActive: shellScope?.backdropActive ?? false,
          backdropTone:
              shellScope?.backdropTone ??
              DesktopShellScope.backdropToneOf(context),
          forceLightBackdropInk: shellScope?.forceLightBackdropInk,
          sidebarSlim: shellScope?.sidebarSlim ?? false,
          child: Builder(builder: builder),
        );
        if (routerScope != null) {
          child = DesktopRouterScope(router: routerScope.router, child: child);
        }
        return child;
      },
    );
  }
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    presentation: MobileSheetPresentation.dialog,
    sheetSize: MobileSheetSize.wide,
    constraints: const BoxConstraints(maxWidth: 920),
    backgroundColor: Colors.transparent,
    barrierColor: context.env.modalScrim,
    builder: (sheetContext) {
      return ambience.wrap(
        MobileSheetSemantics(child: Builder(builder: builder)),
      );
    },
  );
}

/// 关闭由 [showMetadataMatchModal] 打开的弹层并返回结果。
void closeMetadataMatchModal<T>(BuildContext context, [T? result]) {
  if (DesktopShellScope.isHosted(context)) {
    closeDesktopModal(context, result);
    return;
  }
  Navigator.of(context).pop<T>(result);
}

/// 判定异常是否属于“元数据刮削源未开启或缺少必要凭据”。
bool isMediaProviderNotConfiguredError(Object error) {
  if (error is AppException) {
    final code = error.code.trim();
    if (code == AppErrorCodes.mediaProviderConfigInvalid || code == '5010') {
      return true;
    }
    final errName = error.details['errorName']?.toString();
    final numCode = error.details['code']?.toString();
    return errName == AppErrorCodes.mediaProviderConfigInvalid ||
        numCode == '5010';
  }
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map) {
      final errName = data['errorName']?.toString();
      final numCode = data['code']?.toString();
      return errName == AppErrorCodes.mediaProviderConfigInvalid ||
          numCode == '5010';
    }
  }
  return false;
}

/// 提取刮削检索失败时的展示文案：中文环境下保留服务端针对具体源/凭据缺失的精确说明，
/// 其他语种回落统一本地化错误文案。
String describeMetadataMatchError(Object error, AppLocalizations l10n) {
  if (isMediaProviderNotConfiguredError(error) &&
      l10n.localeName.toLowerCase().startsWith('zh')) {
    String? rawMessage;
    if (error is AppException) {
      rawMessage = error.message.trim();
    } else if (error is DioException) {
      final data = error.response?.data;
      if (data is Map) {
        rawMessage = data['message']?.toString().trim();
      }
    }
    if (rawMessage != null &&
        rawMessage.isNotEmpty &&
        rawMessage != AppErrorCodes.mediaProviderConfigInvalid) {
      return rawMessage;
    }
  }
  return describeUserFacingError(error, l10n: l10n).displayMessage;
}

/// 当前登录用户是否具备访问管理台配置中心的权限。
bool canOpenMetadataConfigCenter(WidgetRef ref) {
  final user = ref.watch(authSessionProvider).value?.user;
  if (user == null) {
    return false;
  }
  const adminRoles = <String>{'ADMIN', 'SUPER_ADMIN'};
  if (adminRoles.contains(user.role) || user.roles.any(adminRoles.contains)) {
    return true;
  }
  return user.permissions.contains('system:config:read') ||
      user.permissions.contains('system:config:manage');
}

/// 关闭当前匹配工作台并跳转至配置中心（三端兼容）。
void openMetadataConfigCenter(BuildContext context) {
  final desktopRouter =
      context.dependOnInheritedWidgetOfExactType<DesktopRouterScope>()?.router;
  final goRouter = desktopRouter ?? GoRouter.maybeOf(context);
  closeMetadataMatchModal<bool>(context, false);
  goRouter?.go('/admin/config');
}

/// 三端统一在线匹配工作台语义调色与排版令牌。
///
/// 桌面态跟随 `DesktopSkin`（Sage / Mist / Copper / Iris + 暖炭/亚麻纸面）；
/// 移动/平板态跟随 `MobileEnvPalette` 与 `TabletV2Tokens`（活体玻璃 + 酸绿/用户强调色 + 衬线标题）。
@immutable
class MetadataMatchPalette {
  const MetadataMatchPalette({
    required this.isDesktop,
    required this.isDark,
    required this.useGlass,
    required this.accent,
    required this.accentInk,
    required this.accentSoft,
    required this.accentBorder,
    required this.warm,
    required this.warmSoft,
    required this.danger,
    required this.dangerSoft,
    required this.railBg,
    required this.surface,
    required this.surfaceHover,
    required this.inputFill,
    required this.line,
    required this.line2,
    required this.text,
    required this.text2,
    required this.text3,
    required this.panelSolid,
    required this.shadows,
    required this.titleStyle,
    required this.heroTitleStyle,
    required this.rowTitleStyle,
    required this.bodyStyle,
    required this.captionStyle,
    required this.nanoStyle,
    required this.monoStyle,
  });

  final bool isDesktop;
  final bool isDark;
  final bool useGlass;
  final Color accent;
  final Color accentInk;
  final Color accentSoft;
  final Color accentBorder;
  final Color warm;
  final Color warmSoft;
  final Color danger;
  final Color dangerSoft;
  final Color railBg;
  final Color surface;
  final Color surfaceHover;
  final Color inputFill;
  final Color line;
  final Color line2;
  final Color text;
  final Color text2;
  final Color text3;
  final Color panelSolid;
  final List<BoxShadow> shadows;
  final TextStyle titleStyle;
  final TextStyle heroTitleStyle;
  final TextStyle rowTitleStyle;
  final TextStyle bodyStyle;
  final TextStyle captionStyle;
  final TextStyle nanoStyle;
  final TextStyle monoStyle;

  static MetadataMatchPalette resolve(BuildContext context) {
    final isDesktop = DesktopShellScope.isHosted(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);

    if (isDesktop) {
      final skin =
          Theme.of(context).extension<DesktopSkin>() ??
          DesktopSkin.resolve(
            isDark: Theme.of(context).brightness == Brightness.dark,
            accent: DesktopAccent.sage,
          );
      final useGlass =
          DesktopShellScope.isBackdropActive(context) && !solidSurface;
      return MetadataMatchPalette(
        isDesktop: true,
        isDark: skin.isDark,
        useGlass: useGlass,
        accent: skin.accent,
        accentInk: skin.accentInk,
        accentSoft: skin.accentWash(skin.isDark ? 0.16 : 0.12),
        accentBorder: skin.accent.withValues(alpha: skin.isDark ? 0.38 : 0.34),
        warm: skin.warm,
        warmSoft: skin.warm.withValues(alpha: 0.14),
        danger: skin.bad,
        dangerSoft: skin.bad.withValues(alpha: 0.12),
        railBg:
            useGlass
                ? (skin.isDark
                    ? Colors.black.withValues(alpha: 0.20)
                    : Colors.black.withValues(alpha: 0.032))
                : (skin.isDark
                    ? Colors.black.withValues(alpha: 0.15)
                    : skin.raise),
        surface: skin.raise,
        surfaceHover:
            skin.isDark
                ? Colors.white.withValues(alpha: 0.085)
                : Colors.white.withValues(alpha: 0.72),
        inputFill:
            skin.isDark
                ? Colors.white.withValues(alpha: 0.065)
                : Colors.white.withValues(alpha: 0.84),
        line: skin.line,
        line2: skin.line2,
        text: skin.text,
        text2: skin.text2,
        text3: skin.text3,
        panelSolid: skin.panelSolid,
        shadows: skin.shadow,
        titleStyle: DesktopType.sectionTitle(skin.text),
        heroTitleStyle: DesktopType.sectionTitle(skin.text).copyWith(
          fontFamily: AppTypography.serifFamily,
          fontFamilyFallback: AppTypography.serifFamilyFallback,
          fontSize: AppTypography.headlineSection,
          fontWeight: FontWeight.w500,
          height: 1.18,
        ),
        rowTitleStyle: DesktopType.denseStrong(skin.text),
        bodyStyle: DesktopType.dense(skin.text2).copyWith(height: 1.48),
        captionStyle: DesktopType.caption(skin.text2).copyWith(height: 1.45),
        nanoStyle: DesktopType.nano(skin.text3),
        monoStyle: DesktopType.mono(
          skin.text2,
        ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      );
    }

    final env = context.env;
    final tokens = TabletV2Tokens.of(context);
    final isDark = env.brightness == Brightness.dark;
    final accent = isDark ? env.accent : tokens.btnAccent;
    // env.accentInk 是“强调色作文字前景色”（与 env.accent 同色），实心强调底上的反色字必须取 env.onAccent。
    final accentInk = isDark ? env.onAccent : tokens.btnAccentInk;
    return MetadataMatchPalette(
      isDesktop: false,
      isDark: isDark,
      useGlass: !solidSurface,
      accent: accent,
      accentInk: accentInk,
      accentSoft: accent.withValues(alpha: isDark ? 0.16 : 0.13),
      accentBorder: accent.withValues(alpha: isDark ? 0.42 : 0.36),
      warm: env.statusWarning,
      warmSoft: env.statusWarning.withValues(alpha: 0.14),
      danger: env.statusDanger,
      dangerSoft: env.statusDanger.withValues(alpha: 0.12),
      railBg:
          isDark
              ? Colors.black.withValues(alpha: 0.22)
              : Colors.black.withValues(alpha: 0.03),
      surface: env.surfaceGlass,
      surfaceHover:
          isDark
              ? Colors.white.withValues(alpha: 0.09)
              : Colors.white.withValues(alpha: 0.78),
      inputFill:
          isDark
              ? Colors.white.withValues(alpha: 0.075)
              : Colors.white.withValues(alpha: 0.86),
      line: env.line09,
      line2: env.line15,
      text: env.ink,
      text2: tokens.panelInk2,
      text3: env.inkMuted,
      panelSolid: env.sheetSolid,
      shadows: tokens.panelShadows,
      titleStyle: TextStyle(
        fontFamily: AppTypography.serifFamily,
        fontFamilyFallback: AppTypography.serifFamilyFallback,
        fontSize: AppTypography.headlineSection,
        fontWeight: FontWeight.w400,
        color: env.ink,
        height: 1.15,
      ),
      heroTitleStyle: TextStyle(
        fontFamily: AppTypography.serifFamily,
        fontFamilyFallback: AppTypography.serifFamilyFallback,
        fontSize: AppTypography.headlineSection,
        fontWeight: FontWeight.w400,
        color: env.ink,
        height: 1.18,
      ),
      rowTitleStyle: TextStyle(
        fontSize: AppTypography.bodyMedium,
        fontWeight: FontWeight.w600,
        color: env.ink,
        height: 1.28,
      ),
      bodyStyle: TextStyle(
        fontSize: AppTypography.bodyMedium,
        color: tokens.panelInk2,
        height: 1.5,
      ),
      captionStyle: TextStyle(
        fontSize: AppTypography.bodySmall,
        color: tokens.panelInk2,
        height: 1.45,
      ),
      nanoStyle: TextStyle(
        fontSize: AppTypography.labelSmall,
        color: env.inkMuted,
        height: 1.3,
      ),
      monoStyle: TextStyle(
        fontFamily: AppTypography.monoFamily,
        fontFamilyFallback: AppTypography.monoFamilyFallback,
        fontSize: AppTypography.labelSmall,
        color: tokens.panelInk2,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// 辅助精修输入配置（如图书 `ISBN`、影视 `年份`）。
///
/// 宽屏下作为独立次级输入槽与主搜索框平齐排布（不再塞进主搜索框内部）；
/// 手机端通过来源栏右侧的精修胶囊按需展开独立输入行，保证主搜索框纯粹无杂乱。
class MetadataMatchAuxFieldConfig {
  const MetadataMatchAuxFieldConfig({
    required this.controller,
    required this.chipLabel,
    required this.hintText,
    this.inlineWidth = 200,
    this.keyboardType,
    this.inputFormatters,
    this.maxLength,
  });

  final TextEditingController controller;
  final String chipLabel;
  final String hintText;
  final double inlineWidth;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
}

/// 来源过滤项模型。
class MetadataMatchProviderOption {
  const MetadataMatchProviderOption({required this.id, required this.label});

  final String id;
  final String label;
}

/// 三端自适应「沉浸画册主从」在线元数据匹配工作台骨架。
///
/// - 桌面宽窗（>= 780dp）与平板横屏（>= 840dp）：左侧固定黄金宽度（316–360dp）专属检索轨
///   + 右侧从顶贯通的沉浸画册检视器；
/// - 手机、平板竖屏与窄桌面窗：两步推入流（候选检索 → 全屏聚焦核对），进入详情自动收起搜索栏，
///   支持系统返回键回退候选列表与软键盘安全避让；
/// - 桌面端内置键盘快捷操作：`Esc` 关闭/退回候选，`↑/↓` 切换候选。
class MetadataMatchModalShell extends StatefulWidget {
  const MetadataMatchModalShell({
    required this.title,
    required this.targetSummary,
    required this.queryController,
    required this.searchHint,
    required this.searching,
    required this.applying,
    required this.candidateCount,
    required this.hasSelectedCandidate,
    required this.selectedIndex,
    required this.onSearch,
    required this.onClose,
    required this.candidateListBuilder,
    required this.inspectorBuilder,
    required this.applyLabel,
    required this.canApply,
    required this.onApply,
    this.auxField,
    this.providers = const <MetadataMatchProviderOption>[],
    this.selectedProviderId,
    this.onProviderSelected,
    this.onMoveSelection,
    this.footerHint,
    this.errorMessage,
    this.configRequired = false,
    this.canOpenConfigCenter = false,
    this.onOpenConfigCenter,
    this.emptyTitle,
    this.emptyIcon,
    this.searchingMessage,
    this.compactStep = 0,
    this.onCompactStepChanged,
    super.key,
  });

  final String title;
  final String targetSummary;
  final TextEditingController queryController;
  final String searchHint;
  final MetadataMatchAuxFieldConfig? auxField;
  final List<MetadataMatchProviderOption> providers;
  final String? selectedProviderId;
  final ValueChanged<String>? onProviderSelected;
  final bool searching;
  final bool applying;
  final int candidateCount;
  final bool hasSelectedCandidate;
  final int selectedIndex;
  final VoidCallback onSearch;
  final VoidCallback onClose;
  final ValueChanged<int>? onMoveSelection;
  final Widget Function(
    BuildContext context,
    MetadataMatchPalette palette,
    bool switchToInspectorOnTap,
  )
  candidateListBuilder;
  final Widget Function(
    BuildContext context,
    MetadataMatchPalette palette,
    bool compact,
  )
  inspectorBuilder;
  final String applyLabel;
  final bool canApply;
  final VoidCallback onApply;
  final String? footerHint;
  final String? errorMessage;

  /// 为 true 时表示服务端返回“刮削源未在配置中心启用或未配置凭据”，
  /// 呈现中性/琥珀色配置引导态（区分于红叉网络故障态），管理员可直接跳转配置中心。
  final bool configRequired;
  final bool canOpenConfigCenter;
  final VoidCallback? onOpenConfigCenter;
  final String? emptyTitle;
  final IconData? emptyIcon;
  final String? searchingMessage;

  /// 紧凑态当前步骤：0 = 候选列表，1 = 聚焦检视器。
  final int compactStep;
  final ValueChanged<int>? onCompactStepChanged;

  @override
  State<MetadataMatchModalShell> createState() =>
      _MetadataMatchModalShellState();
}

class _MetadataMatchModalShellState extends State<MetadataMatchModalShell> {
  late bool _auxExpanded;

  @override
  void initState() {
    super.initState();
    _auxExpanded =
        widget.auxField != null &&
        widget.auxField!.controller.text.trim().isNotEmpty;
  }

  void _stepSelection(int delta) {
    if (widget.candidateCount <= 1 || widget.onMoveSelection == null) {
      return;
    }
    final next = (widget.selectedIndex + delta).clamp(
      0,
      widget.candidateCount - 1,
    );
    if (next != widget.selectedIndex) {
      widget.onMoveSelection!(next);
    }
  }

  bool _isEditingText() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    if (focusContext.widget is EditableText) return true;
    return focusContext.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  KeyEventResult _handleKeyEvent(
    FocusNode node,
    KeyEvent event, {
    required bool inCompactInspector,
  }) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (widget.applying) {
        return KeyEventResult.handled;
      }
      if (inCompactInspector) {
        widget.onCompactStepChanged?.call(0);
      } else {
        widget.onClose();
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
        event.logicalKey == LogicalKeyboardKey.arrowUp) {
      // 正在输入搜索词或使用输入法选词时不拦截方向键，避免干扰光标与候选词。
      if (_isEditingText()) {
        return KeyEventResult.ignored;
      }
      _stepSelection(event.logicalKey == LogicalKeyboardKey.arrowDown ? 1 : -1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = MetadataMatchPalette.resolve(context);
    final media = MediaQuery.of(context);
    final viewport = media.size;
    final viewInsetsBottom = media.viewInsets.bottom;
    final isHostedDesktop = DesktopShellScope.isHosted(context);
    final isTabletModal = !isHostedDesktop && isMobileTabletModal(context);
    final isPhoneSheet = !isHostedDesktop && !isTabletModal;

    return LayoutBuilder(
      builder: (context, constraints) {
        final boundedW =
            constraints.hasBoundedWidth ? constraints.maxWidth : viewport.width;
        final boundedH =
            constraints.hasBoundedHeight
                ? constraints.maxHeight
                : viewport.height;

        // 桌面走全窗余量；平板弹窗已由 showMobileModalSheet 扣除安全区与软键盘，直接尊重实际约束；
        // 手机贴底抽屉严格扣除顶安全区与软键盘高度，保证矮横屏弹键盘时零溢出。
        final double availW;
        final double availH;
        final double dialogW;
        final double dialogH;
        if (isHostedDesktop) {
          final horizMargin = boundedW < 600 ? 20.0 : 48.0;
          final vertMargin = boundedH < 600 ? 20.0 : 56.0;
          availW = math.max(260.0, boundedW - horizMargin);
          availH = math.max(240.0, boundedH - vertMargin);
          final desktopSplit = availW >= 780.0 && availH >= 430.0;
          dialogW = math.min(availW, desktopSplit ? 920.0 : 560.0);
          dialogH = math.min(availH, desktopSplit ? 650.0 : 680.0);
        } else if (isTabletModal) {
          availW = math.min(boundedW, 920.0);
          availH = boundedH;
          final tabletSplit = availW >= 840.0 && availH >= 430.0;
          dialogW = math.min(availW, tabletSplit ? 920.0 : 560.0);
          dialogH = math.min(availH, tabletSplit ? 650.0 : 680.0);
        } else {
          final topSafe = math.max(media.padding.top + 12.0, 28.0);
          final remainingH = math.max(
            0.0,
            viewport.height - topSafe - viewInsetsBottom,
          );
          availW = math.min(viewport.width, boundedW);
          availH = remainingH;
          dialogW = availW;
          dialogH = math.min(remainingH, viewport.height * 0.92);
        }

        // 平板竖屏（768px）不再强行切 300px 窄双栏：桌面 >= 780dp、平板横屏 >= 840dp 才启用左右双栏。
        final splitMinWidth = isHostedDesktop ? 780.0 : 840.0;
        final splitMode =
            !isPhoneSheet && availW >= splitMinWidth && availH >= 430.0;
        final tightHeight = dialogH < 280.0;
        final inlineAux = dialogW >= 620.0 && !tightHeight;
        final leftRailW = (dialogW * 0.37).clamp(306.0, 344.0);

        final inCompactInspector =
            !splitMode &&
            widget.compactStep == 1 &&
            widget.hasSelectedCandidate;

        final bodyContent = PopScope(
          canPop: !inCompactInspector && !widget.applying,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && inCompactInspector && !widget.applying) {
              widget.onCompactStepChanged?.call(0);
            }
          },
          child: Focus(
            autofocus: isHostedDesktop,
            onKeyEvent:
                (node, event) => _handleKeyEvent(
                  node,
                  event,
                  inCompactInspector: inCompactInspector,
                ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isPhoneSheet && !tightHeight)
                  const MobileSheetDragHandle(topMargin: 10, bottomMargin: 2),
                if (inCompactInspector) ...[
                  // 紧凑态 Step 2：自动收起搜索栏与来源栏，将完整视口留给封面/剧照与字段核对。
                  _buildCompactInspectorTopBar(
                    context,
                    l10n,
                    palette,
                    isTouch: !isHostedDesktop,
                  ),
                  Divider(height: 1, color: palette.line),
                  Expanded(
                    child: widget.inspectorBuilder(context, palette, true),
                  ),
                ] else ...[
                  _buildUnifiedHeader(
                    context,
                    l10n,
                    palette,
                    dialogW: dialogW,
                    isTouch: !isHostedDesktop,
                    tightHeight: tightHeight,
                  ),
                  _buildSearchBand(
                    context,
                    l10n,
                    palette,
                    dialogW: dialogW,
                    inlineAux: inlineAux,
                    isTouch: !isHostedDesktop,
                    tightHeight: tightHeight,
                  ),
                  Divider(height: 1, color: palette.line),
                  if (splitMode)
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: leftRailW,
                            child: ColoredBox(
                              color: palette.railBg,
                              child: _buildCandidateBody(
                                context,
                                l10n,
                                palette,
                                switchOnTap: false,
                                tightHeight: false,
                              ),
                            ),
                          ),
                          VerticalDivider(width: 1, color: palette.line),
                          Expanded(
                            child: widget.inspectorBuilder(
                              context,
                              palette,
                              false,
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Expanded(
                      child: _buildCandidateBody(
                        context,
                        l10n,
                        palette,
                        switchOnTap: true,
                        tightHeight: tightHeight,
                      ),
                    ),
                    if (widget.candidateCount > 0 &&
                        !widget.searching &&
                        !tightHeight) ...[
                      Divider(height: 1, color: palette.line),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          10,
                          16,
                          isPhoneSheet
                              ? math.max(12.0, media.padding.bottom)
                              : 12,
                        ),
                        child: Text(
                          l10n.metadataMatchTapToInspect,
                          textAlign: TextAlign.center,
                          style: palette.nanoStyle,
                        ),
                      ),
                    ],
                  ],
                ],
                if (splitMode || inCompactInspector) ...[
                  Divider(height: 1, color: palette.line),
                  _buildFooter(
                    context,
                    l10n,
                    palette,
                    showHint: splitMode,
                    safeBottom: isPhoneSheet ? media.padding.bottom : 0,
                    isTouch: !isHostedDesktop,
                  ),
                ],
              ],
            ),
          ),
        );

        if (isHostedDesktop) {
          final radius = BorderRadius.circular(DesktopMetrics.radiusDialog);
          final shellSurface = Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient:
                  palette.useGlass
                      ? LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors:
                            palette.isDark
                                ? [
                                  DesktopPalette.panelSolidDark.withValues(
                                    alpha: 0.86,
                                  ),
                                  DesktopPalette.panelSolidDark.withValues(
                                    alpha: 0.92,
                                  ),
                                ]
                                : [
                                  Colors.white.withValues(alpha: 0.90),
                                  Colors.white.withValues(alpha: 0.95),
                                ],
                      )
                      : null,
              color: palette.useGlass ? null : palette.panelSolid,
              borderRadius: radius,
              border: Border.all(
                color:
                    palette.useGlass
                        ? (palette.isDark
                            ? Colors.white.withValues(alpha: 0.14)
                            : Colors.white.withValues(alpha: 0.72))
                        : palette.line2,
              ),
              boxShadow: palette.shadows,
            ),
            child: bodyContent,
          );

          // 桌面弹层外层 `_DesktopModalSurface` 已用全窗口 BackdropFilter(blur: 6) 虚化背景，
          // 此处不再叠第二层 BackdropFilter.grouped(blur: 32)，避免 Windows Impeller
          // 下双层嵌套 BackdropFilter 叠加光标重绘触发频繁整窗黑闪。
          return SizedBox(
            width: dialogW,
            height: dialogH,
            child: Material(
              type: MaterialType.transparency,
              child: Semantics(
                scopesRoute: true,
                namesRoute: true,
                explicitChildNodes: true,
                label: widget.title,
                child: DesktopSurfaceContext(
                  onCardSurface: true,
                  child: shellSurface,
                ),
              ),
            ),
          );
        }

        // 手机 & 平板：走项目原生 MobileModalGlassShell + 软键盘外边距避让。
        final modalCard = SizedBox(
          width: dialogW,
          height: dialogH,
          child: MobileModalGlassShell(
            child: SafeArea(top: false, bottom: false, child: bodyContent),
          ),
        );

        if (isPhoneSheet) {
          return Padding(
            padding: EdgeInsets.only(bottom: viewInsetsBottom),
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: 1.0,
              child: modalCard,
            ),
          );
        }
        return modalCard;
      },
    );
  }

  /// 统一贯通式顶栏：左端标题与当前对象轻胶囊，右端关闭按钮，消除左右分栏错位割裂。
  Widget _buildUnifiedHeader(
    BuildContext context,
    AppLocalizations l10n,
    MetadataMatchPalette palette, {
    required double dialogW,
    required bool isTouch,
    required bool tightHeight,
  }) {
    final compact = dialogW < 520;
    final padH = compact ? 16.0 : 20.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        padH,
        tightHeight ? 4 : (isTouch ? 8 : 14),
        compact ? 10 : 14,
        tightHeight ? 4 : 10,
      ),
      child: Row(
        children: [
          Icon(DesktopIcons.sparkle, size: 16, color: palette.accent),
          const SizedBox(width: 8),
          Text(widget.title, style: palette.titleStyle),
          if (!compact &&
              !tightHeight &&
              widget.targetSummary.trim().isNotEmpty) ...[
            const SizedBox(width: 10),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.line),
                  ),
                  child: Text(
                    widget.targetSummary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: palette.nanoStyle,
                  ),
                ),
              ),
            ),
          ] else
            const Spacer(),
          const SizedBox(width: 8),
          _buildCloseButton(
            context,
            l10n,
            palette,
            isTouch: isTouch,
            floating: false,
          ),
        ],
      ),
    );
  }

  /// 纯净检索与来源筛选带：
  /// - 宽屏（>= 620dp）：主搜索框 + 独立辅助精修框（ISBN/年份）+ 独立主按钮单行等高排布，
  ///   搜索框内部仅保留图标、输入与清空，零多余按钮堆叠；
  /// - 窄屏：主搜索框 + 独立搜索按钮同行，辅助精修切换胶囊放到来源栏中按需展开独立输入行。
  Widget _buildSearchBand(
    BuildContext context,
    AppLocalizations l10n,
    MetadataMatchPalette palette, {
    required double dialogW,
    required bool inlineAux,
    required bool isTouch,
    required bool tightHeight,
  }) {
    final compact = dialogW < 520;
    final padH = compact ? 16.0 : 20.0;
    final fieldHeight = tightHeight ? 34.0 : (isTouch ? 40.0 : 36.0);
    final aux = widget.auxField;

    final queryField = _MatchInputField(
      controller: widget.queryController,
      palette: palette,
      height: fieldHeight,
      hintText: widget.searchHint,
      prefixIcon: DesktopIcons.search,
      enabled: !widget.applying,
      clearTooltip: l10n.coreClose,
      onSubmitted: widget.onSearch,
    );

    final searchButton = _buildSearchButton(
      context,
      l10n,
      palette,
      height: fieldHeight,
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(padH, 0, padH, tightHeight ? 6 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: queryField),
              if (aux != null && inlineAux) ...[
                const SizedBox(width: 8),
                SizedBox(
                  width: aux.inlineWidth,
                  child: _MatchInputField(
                    controller: aux.controller,
                    palette: palette,
                    height: fieldHeight,
                    hintText: aux.hintText,
                    prefixLabel: aux.chipLabel,
                    mono: true,
                    enabled: !widget.applying,
                    clearTooltip: l10n.coreClose,
                    keyboardType: aux.keyboardType,
                    inputFormatters: aux.inputFormatters,
                    maxLength: aux.maxLength,
                    onSubmitted: widget.onSearch,
                  ),
                ),
              ],
              const SizedBox(width: 8),
              searchButton,
            ],
          ),
          if (aux != null && !inlineAux && _auxExpanded && !tightHeight) ...[
            const SizedBox(height: 8),
            _MatchInputField(
              controller: aux.controller,
              palette: palette,
              height: fieldHeight - 2,
              hintText: aux.hintText,
              prefixLabel: aux.chipLabel,
              mono: true,
              enabled: !widget.applying,
              clearTooltip: l10n.coreClose,
              keyboardType: aux.keyboardType,
              inputFormatters: aux.inputFormatters,
              maxLength: aux.maxLength,
              onSubmitted: widget.onSearch,
            ),
          ],
          if (!tightHeight &&
              (widget.providers.isNotEmpty ||
                  (aux != null && !inlineAux) ||
                  widget.candidateCount > 0)) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < widget.providers.length; i++) ...[
                          if (i > 0) const SizedBox(width: 6),
                          _buildProviderPill(
                            context,
                            palette,
                            widget.providers[i],
                            isTouch: isTouch,
                          ),
                        ],
                        if (aux != null && !inlineAux) ...[
                          if (widget.providers.isNotEmpty)
                            const SizedBox(width: 8),
                          _buildAuxToggleChip(
                            context,
                            palette,
                            aux,
                            isTouch: isTouch,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (!widget.searching &&
                    widget.candidateCount > 0 &&
                    dialogW >= 460) ...[
                  const SizedBox(width: 12),
                  Text(
                    l10n.readerMatchResultsCount(widget.candidateCount),
                    style: palette.nanoStyle.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAuxToggleChip(
    BuildContext context,
    MetadataMatchPalette palette,
    MetadataMatchAuxFieldConfig aux, {
    required bool isTouch,
  }) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: aux.controller,
      builder: (context, value, _) {
        final active = _auxExpanded || value.text.trim().isNotEmpty;
        return Semantics(
          button: true,
          toggled: _auxExpanded,
          label: aux.chipLabel,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _auxExpanded = !_auxExpanded),
              child: AnimatedContainer(
                duration: MotionToken.reduced(context, MotionToken.fast),
                padding: EdgeInsets.symmetric(
                  horizontal: isTouch ? 10 : 9,
                  vertical: isTouch ? 6 : 4,
                ),
                decoration: BoxDecoration(
                  color: active ? palette.accentSoft : palette.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: active ? palette.accentBorder : palette.line,
                  ),
                ),
                child: Text(
                  '${_auxExpanded ? '−' : '+'} ${aux.chipLabel}',
                  style: palette.nanoStyle.copyWith(
                    color: active ? palette.accent : palette.text2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchButton(
    BuildContext context,
    AppLocalizations l10n,
    MetadataMatchPalette palette, {
    required double height,
  }) {
    final enabled = !widget.searching && !widget.applying;
    if (palette.isDesktop) {
      return DesktopButton(
        label: l10n.metadataMatchSearch,
        icon: DesktopIcons.search,
        variant: DesktopButtonVariant.primary,
        busy: widget.searching,
        onPressed: enabled ? widget.onSearch : null,
      );
    }
    return Semantics(
      button: true,
      enabled: enabled,
      label: l10n.metadataMatchSearch,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? widget.onSearch : null,
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color:
                  enabled
                      ? palette.accent
                      : palette.accent.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.searching
                      ? Icons.hourglass_top_rounded
                      : DesktopIcons.search,
                  size: 14,
                  color: palette.accentInk,
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.metadataMatchSearch,
                  style: palette.captionStyle.copyWith(
                    color: palette.accentInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProviderPill(
    BuildContext context,
    MetadataMatchPalette palette,
    MetadataMatchProviderOption option, {
    required bool isTouch,
  }) {
    final active = option.id == widget.selectedProviderId;
    return Semantics(
      button: true,
      selected: active,
      label: option.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onProviderSelected?.call(option.id),
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            padding: EdgeInsets.symmetric(
              horizontal: isTouch ? 11 : 9,
              vertical: isTouch ? 6 : 4,
            ),
            decoration: BoxDecoration(
              color: active ? palette.accentSoft : palette.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: active ? palette.accentBorder : palette.line,
              ),
            ),
            child: Text(
              option.label,
              style: palette.nanoStyle.copyWith(
                color: active ? palette.accent : palette.text2,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactInspectorTopBar(
    BuildContext context,
    AppLocalizations l10n,
    MetadataMatchPalette palette, {
    required bool isTouch,
  }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12, isTouch ? 4 : 10, 12, isTouch ? 6 : 10),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: isTouch ? 48 : 32),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap:
                  widget.applying
                      ? null
                      : () => widget.onCompactStepChanged?.call(0),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.arrow_back_rounded,
                      size: 16,
                      color: palette.accent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l10n.metadataMatchBackToCandidates,
                      style: palette.captionStyle.copyWith(
                        color: palette.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          _buildCloseButton(
            context,
            l10n,
            palette,
            isTouch: isTouch,
            floating: false,
          ),
        ],
      ),
    );
  }

  Widget _buildCloseButton(
    BuildContext context,
    AppLocalizations l10n,
    MetadataMatchPalette palette, {
    required bool isTouch,
    required bool floating,
  }) {
    if (palette.isDesktop) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color:
              floating
                  ? (palette.isDark
                      ? Colors.black.withValues(alpha: 0.36)
                      : Colors.white.withValues(alpha: 0.72))
                  : Colors.transparent,
          shape: BoxShape.circle,
          border: floating ? Border.all(color: palette.line) : null,
        ),
        child: DesktopIconButton(
          icon: DesktopIcons.close,
          tooltip: l10n.coreClose,
          size: 30,
          iconSize: 15,
          onPressed: widget.applying ? null : widget.onClose,
        ),
      );
    }

    // 移动端逃生控件严格不低于 48dp 触控热区。
    return SizedBox(
      width: 48,
      height: 48,
      child: Center(
        child: IgnorePointer(
          ignoring: widget.applying,
          child: MobileGlassIconButton(
            tooltip: l10n.coreClose,
            vector: OmniIcons.close,
            size: isTouch ? 40 : 36,
            iconSize: 17,
            onPressed: widget.onClose,
          ),
        ),
      ),
    );
  }

  Widget _buildCandidateBody(
    BuildContext context,
    AppLocalizations l10n,
    MetadataMatchPalette palette, {
    required bool switchOnTap,
    required bool tightHeight,
  }) {
    final contentPad = tightHeight ? 10.0 : 24.0;
    if (widget.searching) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(contentPad),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLoading(),
              if (widget.searchingMessage != null && !tightHeight) ...[
                const SizedBox(height: 12),
                Text(
                  widget.searchingMessage!,
                  textAlign: TextAlign.center,
                  style: palette.captionStyle.copyWith(color: palette.text3),
                ),
              ],
            ],
          ),
        ),
      );
    }
    if (widget.errorMessage != null && widget.candidateCount == 0) {
      if (widget.configRequired) {
        final showConfigCta =
            widget.canOpenConfigCenter && widget.onOpenConfigCenter != null;
        return Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(contentPad),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!tightHeight) ...[
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: palette.warmSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: palette.warm.withValues(alpha: 0.34),
                      ),
                    ),
                    child: Icon(
                      DesktopIcons.settings,
                      size: 20,
                      color: palette.warm,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.metadataMatchConfigRequiredTitle,
                    textAlign: TextAlign.center,
                    style: palette.rowTitleStyle,
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  widget.errorMessage!,
                  textAlign: TextAlign.center,
                  style: palette.captionStyle.copyWith(color: palette.text2),
                ),
                if (!showConfigCta && !tightHeight) ...[
                  const SizedBox(height: 6),
                  Text(
                    l10n.metadataMatchContactAdmin,
                    textAlign: TextAlign.center,
                    style: palette.nanoStyle.copyWith(color: palette.text3),
                  ),
                ],
                SizedBox(height: tightHeight ? 8 : 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (showConfigCta)
                      _buildActionButton(
                        context,
                        palette,
                        label: l10n.metadataMatchOpenConfigCenter,
                        icon: DesktopIcons.settings,
                        primary: true,
                        busy: false,
                        minHeight: tightHeight ? 32 : 36,
                        onPressed: widget.onOpenConfigCenter,
                      ),
                    _buildActionButton(
                      context,
                      palette,
                      label: l10n.metadataMatchRecheck,
                      icon: DesktopIcons.retry,
                      primary: false,
                      busy: false,
                      minHeight: tightHeight ? 32 : 36,
                      onPressed: widget.onSearch,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(contentPad),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!tightHeight) ...[
                Icon(DesktopIcons.error, size: 26, color: palette.danger),
                const SizedBox(height: 10),
              ],
              Text(
                widget.errorMessage!,
                textAlign: TextAlign.center,
                style: palette.bodyStyle,
              ),
              SizedBox(height: tightHeight ? 8 : 14),
              _buildActionButton(
                context,
                palette,
                label: l10n.coreRetry,
                icon: DesktopIcons.retry,
                primary: false,
                busy: false,
                minHeight: tightHeight ? 32 : 36,
                onPressed: widget.onSearch,
              ),
            ],
          ),
        ),
      );
    }
    if (widget.candidateCount == 0) {
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(contentPad),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!tightHeight) ...[
                Icon(
                  widget.emptyIcon ?? DesktopIcons.book,
                  size: 28,
                  color: palette.text3,
                ),
                const SizedBox(height: 10),
              ],
              Text(
                widget.emptyTitle ?? l10n.readerMatchMetadataNoResults,
                textAlign: TextAlign.center,
                style: palette.captionStyle,
              ),
            ],
          ),
        ),
      );
    }
    return widget.candidateListBuilder(context, palette, switchOnTap);
  }

  Widget _buildFooter(
    BuildContext context,
    AppLocalizations l10n,
    MetadataMatchPalette palette, {
    required bool showHint,
    required double safeBottom,
    required bool isTouch,
  }) {
    final bottomPad = math.max(12.0, safeBottom + 10.0);
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 11, 18, bottomPad),
      child: Row(
        children: [
          if (showHint && widget.footerHint != null) ...[
            Icon(DesktopIcons.shield, size: 13, color: palette.text3),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                widget.footerHint!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: palette.nanoStyle,
              ),
            ),
            const SizedBox(width: 12),
          ] else
            const Spacer(),
          _buildActionButton(
            context,
            palette,
            label: l10n.coreCancel,
            primary: false,
            busy: false,
            minHeight: isTouch ? 40 : 36,
            onPressed: widget.applying ? null : widget.onClose,
          ),
          const SizedBox(width: 8),
          _buildActionButton(
            context,
            palette,
            label: widget.applyLabel,
            icon: DesktopIcons.check,
            primary: true,
            busy: widget.applying,
            minHeight: isTouch ? 40 : 36,
            onPressed: widget.canApply ? widget.onApply : null,
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context,
    MetadataMatchPalette palette, {
    required String label,
    required bool primary,
    required bool busy,
    required VoidCallback? onPressed,
    IconData? icon,
    double minHeight = 36,
  }) {
    if (palette.isDesktop) {
      return DesktopButton(
        label: label,
        icon: icon,
        variant:
            primary ? DesktopButtonVariant.primary : DesktopButtonVariant.ghost,
        busy: busy,
        onPressed: onPressed,
      );
    }
    final enabled = onPressed != null && !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onPressed : null,
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            height: minHeight,
            padding: const EdgeInsets.symmetric(horizontal: 15),
            decoration: BoxDecoration(
              color:
                  primary
                      ? (enabled
                          ? palette.accent
                          : palette.accent.withValues(alpha: 0.40))
                      : palette.surface,
              borderRadius: BorderRadius.circular(11),
              border: primary ? null : Border.all(color: palette.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy) ...[
                  Icon(
                    Icons.hourglass_top_rounded,
                    size: 14,
                    color: primary ? palette.accentInk : palette.text,
                  ),
                  const SizedBox(width: 7),
                ] else if (icon != null) ...[
                  Icon(
                    icon,
                    size: 14,
                    color: primary ? palette.accentInk : palette.text2,
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: palette.captionStyle.copyWith(
                    color:
                        primary
                            ? palette.accentInk
                            : (enabled ? palette.text : palette.text3),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 统一候选条目卡片（支持图书与影视两类 2:3 封面、匹配度/评分徽标、选中高光）。
class MetadataMatchCandidateTile extends StatelessWidget {
  const MetadataMatchCandidateTile({
    required this.palette,
    required this.leading,
    required this.title,
    required this.selected,
    required this.onTap,
    this.badgeText,
    this.badgeHighlight = false,
    this.subtitle,
    this.metaLine,
    super.key,
  });

  final MetadataMatchPalette palette;
  final Widget leading;
  final String title;
  final String? badgeText;
  final bool badgeHighlight;
  final String? subtitle;
  final String? metaLine;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final content = AnimatedContainer(
      duration: DesktopMotion.of(context, DesktopMotion.fast),
      curve: DesktopMotion.ease,
      padding: EdgeInsets.symmetric(
        horizontal: 10,
        vertical: palette.isDesktop ? 9 : 11,
      ),
      decoration: BoxDecoration(
        color: selected ? palette.surfaceHover : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selected ? palette.accentBorder : Colors.transparent,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          leading,
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: palette.rowTitleStyle,
                      ),
                    ),
                    if (badgeText != null && badgeText!.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      if (selected)
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(right: 5),
                          decoration: BoxDecoration(
                            color: palette.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      Text(
                        badgeText!,
                        style: palette.monoStyle.copyWith(
                          color:
                              badgeHighlight ? palette.accent : palette.text3,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: palette.captionStyle,
                  ),
                ],
                if (metaLine != null && metaLine!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    metaLine!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: palette.nanoStyle,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    if (palette.isDesktop) {
      return Semantics(
        button: true,
        selected: selected,
        label: title,
        child: DesktopHover(
          builder:
              (context, hovered) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color:
                        !selected && hovered
                            ? palette.surface
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: content,
                ),
              ),
        ),
      );
    }

    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: MobilePressable(onTap: onTap, child: content),
    );
  }
}

/// 经服务端安全代理拉取并渲染的远程封面/海报/剧照组件（跨 Reader 与 Movies 复用）。
class MetadataMatchProxiedImage extends StatefulWidget {
  const MetadataMatchProxiedImage({
    required this.seed,
    required this.title,
    required this.imageUrl,
    required this.fetcher,
    required this.width,
    required this.height,
    required this.isDark,
    this.bookSpineStyle = false,
    this.borderRadius = 6,
    this.fallbackIcon,
    super.key,
  });

  final String seed;
  final String title;
  final String? imageUrl;
  final Future<Uint8List?> Function(String url) fetcher;
  final double? width;
  final double? height;
  final bool isDark;
  final bool bookSpineStyle;
  final double borderRadius;
  final IconData? fallbackIcon;

  /// 清空进程内预览图缓存（供登出清理或测试隔离调用）。
  static void clearPreviewCache() {
    _MetadataMatchProxiedImageState._memoryCache.clear();
    _MetadataMatchProxiedImageState._inFlight.clear();
  }

  @override
  State<MetadataMatchProxiedImage> createState() =>
      _MetadataMatchProxiedImageState();
}

class _MetadataMatchProxiedImageState extends State<MetadataMatchProxiedImage> {
  /// 进程内有界 LRU 预览图缓存（上限 64 张）+ 同 URL 并发去重，
  /// 避免左右分栏与列表滚动重复代理拉取同一远程图片并消除切换闪烁。
  static const int _maxCachedImages = 64;
  static final LinkedHashMap<String, Uint8List> _memoryCache =
      LinkedHashMap<String, Uint8List>();
  static final Map<String, Future<Uint8List?>> _inFlight =
      <String, Future<Uint8List?>>{};

  static Uint8List? _readCache(String url) {
    final hit = _memoryCache.remove(url);
    if (hit != null) {
      _memoryCache[url] = hit;
    }
    return hit;
  }

  static void _writeCache(String url, Uint8List bytes) {
    _memoryCache.remove(url);
    _memoryCache[url] = bytes;
    while (_memoryCache.length > _maxCachedImages) {
      _memoryCache.remove(_memoryCache.keys.first);
    }
  }

  Uint8List? _bytes;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant MetadataMatchProxiedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _load();
    }
  }

  void _load() {
    final url = widget.imageUrl?.trim();
    if (url == null || url.isEmpty) {
      _bytes = null;
      return;
    }
    final cached = _readCache(url);
    if (cached != null) {
      _bytes = cached;
      return;
    }
    _bytes = null;
    final generation = ++_loadGeneration;
    final future = _inFlight.putIfAbsent(url, () async {
      try {
        final fetched = await widget.fetcher(url);
        if (fetched != null && fetched.isNotEmpty) {
          _writeCache(url, fetched);
          return fetched;
        }
        return null;
      } finally {
        unawaited(Future<void>.microtask(() => _inFlight.remove(url)));
      }
    });
    unawaited(
      future
          .then((bytes) {
            if (!mounted || generation != _loadGeneration) return;
            if (bytes != null && bytes.isNotEmpty) {
              setState(() => _bytes = bytes);
            }
          })
          .catchError((Object _) {
            // 远程图床偶发超时时静默保留兜底封面，不打断候选浏览。
          }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    final tone = DesktopPalette.bookToneFor(widget.seed);
    final initial =
        widget.title.trim().isEmpty
            ? 'M'
            : widget.title.trim().characters.first.toUpperCase();

    final radius =
        widget.bookSpineStyle
            ? BorderRadius.only(
              topLeft: const Radius.circular(3),
              bottomLeft: const Radius.circular(3),
              topRight: Radius.circular(widget.borderRadius),
              bottomRight: Radius.circular(widget.borderRadius),
            )
            : BorderRadius.circular(widget.borderRadius);

    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(tone.tone, Colors.white, 0.08)!,
            Color.lerp(tone.tone, Colors.black, 0.28)!,
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.bookSpineStyle)
            Positioned(
              left: 5,
              top: 0,
              bottom: 0,
              child: Container(
                width: 1,
                color: Colors.white.withValues(alpha: 0.18),
              ),
            ),
          Center(
            child:
                widget.fallbackIcon != null
                    ? Icon(
                      widget.fallbackIcon,
                      size: (widget.width ?? 44) * 0.42,
                      color: Colors.white.withValues(alpha: 0.80),
                    )
                    : Padding(
                      padding: EdgeInsets.only(
                        left: widget.bookSpineStyle ? 4 : 0,
                      ),
                      child: Text(
                        initial,
                        style: DesktopType.sectionTitle(
                          Colors.white.withValues(alpha: 0.90),
                        ).copyWith(fontWeight: FontWeight.w500),
                      ),
                    ),
          ),
        ],
      ),
    );

    final imageBox = ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child:
            bytes != null
                ? Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => fallback,
                )
                : fallback,
      ),
    );

    if (widget.width == null || widget.height == null) {
      return imageBox;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: widget.isDark ? 0.36 : 0.16),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: imageBox,
    );
  }
}

/// 统一发丝线字段勾选行，支持「补全 / 覆盖」语义徽标以及「本地原值 → 候选新值」行内 Diff 对比。
class MetadataMatchDiffFieldRow extends StatelessWidget {
  const MetadataMatchDiffFieldRow({
    required this.palette,
    required this.label,
    required this.selected,
    required this.isFill,
    required this.fillLabel,
    required this.replaceLabel,
    required this.onChanged,
    this.localPreview,
    this.candidatePreview,
    this.chips,
    this.leadingMedia,
    this.maxLines = 2,
    this.mono = false,
    super.key,
  });

  final MetadataMatchPalette palette;
  final String label;
  final bool selected;
  final bool isFill;
  final String fillLabel;
  final String replaceLabel;
  final ValueChanged<bool> onChanged;
  final String? localPreview;
  final String? candidatePreview;
  final List<String>? chips;
  final Widget? leadingMedia;
  final int maxLines;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final badgeBg =
        isFill
            ? palette.accentSoft
            : selected
            ? palette.warmSoft
            : palette.surface;
    final badgeFg =
        isFill
            ? palette.accent
            : selected
            ? palette.warm
            : palette.text3;
    final badgeText = isFill ? fillLabel : replaceLabel;
    final showDiff =
        !isFill && localPreview != null && localPreview!.trim().isNotEmpty;

    final rowBody = AnimatedContainer(
      duration: MotionToken.reduced(context, MotionToken.fast),
      padding: EdgeInsets.symmetric(
        horizontal: 8,
        vertical: palette.isDesktop ? 9 : 11,
      ),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: AnimatedContainer(
              duration: MotionToken.reduced(context, MotionToken.fast),
              width: palette.isDesktop ? 16 : 18,
              height: palette.isDesktop ? 16 : 18,
              decoration: BoxDecoration(
                color: selected ? palette.accent : palette.surface,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: selected ? palette.accent : palette.line2,
                ),
              ),
              child:
                  selected
                      ? Icon(
                        DesktopIcons.check,
                        size: 11,
                        color: palette.accentInk,
                      )
                      : null,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: palette.rowTitleStyle.copyWith(
                          color: selected ? palette.text : palette.text2,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color:
                              isFill
                                  ? palette.accentBorder
                                  : selected
                                  ? palette.warm.withValues(alpha: 0.36)
                                  : palette.line,
                        ),
                      ),
                      child: Text(
                        badgeText,
                        style: palette.nanoStyle.copyWith(
                          color: badgeFg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                if (showDiff) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 5),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      localPreview!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: palette.nanoStyle.copyWith(
                        decoration: TextDecoration.lineThrough,
                        color: palette.text3,
                      ),
                    ),
                  ),
                ],
                if (chips != null && chips!.isNotEmpty)
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (final tag in chips!)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: palette.line),
                          ),
                          child: Text(
                            tag,
                            style: palette.nanoStyle.copyWith(
                              color: palette.text2,
                            ),
                          ),
                        ),
                    ],
                  )
                else if (leadingMedia != null)
                  Row(
                    children: [
                      leadingMedia!,
                      const SizedBox(width: 9),
                      if (candidatePreview != null)
                        Expanded(
                          child: Text(
                            candidatePreview!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: palette.monoStyle.copyWith(
                              color: palette.text3,
                            ),
                          ),
                        ),
                    ],
                  )
                else if (candidatePreview != null)
                  Text(
                    candidatePreview!,
                    maxLines: maxLines,
                    overflow: TextOverflow.ellipsis,
                    style:
                        mono
                            ? palette.monoStyle.copyWith(
                              color: showDiff ? palette.text : palette.text2,
                            )
                            : palette.captionStyle.copyWith(
                              color: showDiff ? palette.text : palette.text2,
                            ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    if (palette.isDesktop) {
      return Semantics(
        checked: selected,
        label: label,
        child: DesktopHover(
          builder:
              (context, hovered) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(!selected),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: hovered ? palette.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: rowBody,
                ),
              ),
        ),
      );
    }

    return Semantics(
      checked: selected,
      label: label,
      child: MobilePressable(onTap: () => onChanged(!selected), child: rowBody),
    );
  }
}

/// 统一纯净单行输入槽：显式关闭全局 `InputDecorationTheme` 的 `filled` 填充与默认内边距，
/// 彻底避免双层套框异常，并自带克制聚焦边框反馈与单一键清空图标。
class _MatchInputField extends StatefulWidget {
  const _MatchInputField({
    required this.controller,
    required this.palette,
    required this.height,
    required this.hintText,
    required this.enabled,
    required this.clearTooltip,
    required this.onSubmitted,
    this.prefixIcon,
    this.prefixLabel,
    this.mono = false,
    this.keyboardType,
    this.inputFormatters,
    this.maxLength,
  });

  final TextEditingController controller;
  final MetadataMatchPalette palette;
  final double height;
  final String hintText;
  final bool enabled;
  final String clearTooltip;
  final VoidCallback onSubmitted;
  final IconData? prefixIcon;
  final String? prefixLabel;
  final bool mono;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;

  @override
  State<_MatchInputField> createState() => _MatchInputFieldState();
}

class _MatchInputFieldState extends State<_MatchInputField>
    with WidgetsBindingObserver {
  final FocusNode _focusNode = FocusNode();
  bool _lifecycleFocused = true;
  bool _windowFocused = true;

  bool get _effectiveWindowFocused =>
      _lifecycleFocused && desktopWindowFocusedNotifier.value;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    desktopWindowFocusedNotifier.addListener(_onNativeFocusChanged);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _lifecycleFocused =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _windowFocused = _effectiveWindowFocused;
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 窗口失焦（点击外部或切去其他程序）时暂停光标闪烁定时器，
    // 避免 Windows 后台窗体每 500ms 持续提交重绘帧触发全窗黑闪，同时保留焦点与选区。
    _lifecycleFocused = state == AppLifecycleState.resumed;
    _syncWindowFocused();
  }

  void _onNativeFocusChanged() {
    _syncWindowFocused();
  }

  void _syncWindowFocused() {
    final focused = _effectiveWindowFocused;
    if (focused != _windowFocused && mounted) {
      setState(() => _windowFocused = focused);
    }
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    desktopWindowFocusedNotifier.removeListener(_onNativeFocusChanged);
    _focusNode
      ..removeListener(_onFocusChange)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final focused = _focusNode.hasFocus;
    final textStyle =
        widget.mono
            ? palette.monoStyle.copyWith(color: palette.text, height: 1.2)
            : palette.bodyStyle.copyWith(color: palette.text, height: 1.2);
    final hintStyle =
        widget.mono
            ? palette.nanoStyle.copyWith(color: palette.text3, height: 1.2)
            : palette.captionStyle.copyWith(color: palette.text3, height: 1.2);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: widget.enabled ? () => _focusNode.requestFocus() : null,
      child: AnimatedContainer(
        duration: MotionToken.reduced(context, MotionToken.fast),
        height: widget.height,
        padding: const EdgeInsets.only(left: 11, right: 6),
        decoration: BoxDecoration(
          color: focused ? palette.surfaceHover : palette.inputFill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: focused ? palette.accentBorder : palette.line2,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (widget.prefixIcon != null) ...[
              Icon(
                widget.prefixIcon,
                size: 15,
                color: focused ? palette.accent : palette.text3,
              ),
              const SizedBox(width: 8),
            ] else if (widget.prefixLabel != null) ...[
              Text(
                widget.prefixLabel!,
                style: palette.nanoStyle.copyWith(
                  color: focused ? palette.accent : palette.text3,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                enabled: widget.enabled,
                showCursor: _windowFocused,
                keyboardType: widget.keyboardType,
                inputFormatters: widget.inputFormatters,
                maxLength: widget.maxLength,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => widget.onSubmitted(),
                buildCounter:
                    (
                      _, {
                      required int currentLength,
                      required bool isFocused,
                      required int? maxLength,
                    }) => null,
                style: textStyle,
                cursorColor: palette.accent,
                maxLines: 1,
                textAlignVertical: TextAlignVertical.center,
                decoration: InputDecoration(
                  isCollapsed: true,
                  isDense: true,
                  filled: false,
                  fillColor: Colors.transparent,
                  contentPadding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  hintText: widget.hintText,
                  hintStyle: hintStyle,
                ),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: widget.controller,
              builder: (context, value, _) {
                if (!widget.enabled || value.text.isEmpty) {
                  return const SizedBox(width: 4);
                }
                return Semantics(
                  button: true,
                  label: widget.clearTooltip,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => widget.controller.clear(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 6,
                        ),
                        child: Icon(
                          DesktopIcons.close,
                          size: 13,
                          color: palette.text3,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
