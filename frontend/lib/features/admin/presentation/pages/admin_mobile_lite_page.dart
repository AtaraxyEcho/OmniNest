import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/app/theme/severity_colors.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_segment_pager.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_sliding_segment_row.dart';
import 'package:omninest/core/widgets/mobile_state_view.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';
import 'package:omninest/features/admin/application/admin_console_controller.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/domain/admin_console_summary.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_reader_tts_section.dart';
import 'package:omninest/features/reader/application/reader_neural_tts_engine.dart';
import 'package:omninest/features/admin/presentation/pages/admin_operations_pages.dart'
    show
        adminConfigDescription,
        adminConfigFormatValue,
        adminConfigGroupLabel,
        adminConfigIsRemovedKey,
        adminConfigIsSensitive,
        adminConfigTitle,
        adminConfigValueSummary;

part 'admin_tablet_v2_kit.dart';
part 'admin_lite_overview_tab.dart';
part 'admin_lite_security_tab.dart';
part 'admin_lite_config_tab.dart';

enum _AdminLiteTab { overview, security, config }

/// 移动与平板端轻量管理台（概览 / 安全 / 配置中心；任务监控统一收口至「后台任务」全站视角）。
///
/// 平板端采用 Tablet v2 14D 编辑感子页骨架（纯净 `tb.pageBg` + `maxWidth: 1120`
/// + `TabletV2Tokens` `r=20` 卡片与固定左侧栏两栏分栏），手机端保持紧凑单列体验。
class AdminMobileLitePage extends ConsumerStatefulWidget {
  const AdminMobileLitePage({this.initialSectionSegment, super.key});

  /// 路由深链段（如 `sessions` / `config`；`tasks` 自动跳转统一任务中心全站视角）。
  final String? initialSectionSegment;

  @override
  ConsumerState<AdminMobileLitePage> createState() =>
      _AdminMobileLitePageState();
}

class _AdminMobileLitePageState extends ConsumerState<AdminMobileLitePage> {
  late _AdminLiteTab _tab;
  bool _recalculating = false;

  static bool _isTasksSegment(String? segment) {
    final s = segment?.trim().toLowerCase();
    return s == 'tasks' ||
        s == 'logs' ||
        s == 'dlq' ||
        s == 'ops' ||
        s == 'operations';
  }

  static _AdminLiteTab _parseTab(String? segment) {
    return switch (segment?.trim().toLowerCase()) {
      'sessions' || 'users' || 'roles' || 'identity' => _AdminLiteTab.security,
      'config' || 'configuration' => _AdminLiteTab.config,
      _ => _AdminLiteTab.overview,
    };
  }

  @override
  void initState() {
    super.initState();
    _tab = _parseTab(widget.initialSectionSegment);
    if (_isTasksSegment(widget.initialSectionSegment)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(context.push('/tasks?scope=all'));
      });
    }
  }

  @override
  void didUpdateWidget(covariant AdminMobileLitePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSectionSegment != widget.initialSectionSegment &&
        widget.initialSectionSegment != null) {
      if (_isTasksSegment(widget.initialSectionSegment)) {
        unawaited(context.push('/tasks?scope=all'));
        return;
      }
      final next = _parseTab(widget.initialSectionSegment);
      if (next != _tab) {
        setState(() => _tab = next);
      }
    }
  }

  void _openFailedTasks() {
    OmniHaptic.tap();
    unawaited(context.push('/tasks?scope=all&filter=failed'));
  }

  void _refreshActive() {
    OmniHaptic.tap();
    switch (_tab) {
      case _AdminLiteTab.overview:
        ref.invalidate(adminConsoleControllerProvider);
        ref.invalidate(adminAnalyticsProvider(14));
      case _AdminLiteTab.security:
        ref.invalidate(adminSessionsProvider);
        ref.invalidate(adminLoginAuditProvider);
      case _AdminLiteTab.config:
        ref.invalidate(adminConfigsProvider);
        ref.invalidate(readerTtsConfigStatusProvider);
    }
  }

  bool _canManageConfig() {
    final user = ref.watch(authSessionProvider).value?.user;
    if (user == null) return false;
    return user.role == 'SUPER_ADMIN' ||
        user.role == 'ADMIN' ||
        user.roles.contains('SUPER_ADMIN') ||
        user.roles.contains('ADMIN') ||
        user.permissions.contains('system:config:manage');
  }

  Future<void> _recalculateStorage() async {
    if (_recalculating || !_canManageConfig()) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _recalculating = true);
    try {
      await ref.read(adminOperationsActionsProvider).recalculateStorage();
      if (!mounted) return;
      OmniHaptic.success();
      ref.invalidate(adminConsoleControllerProvider);
      showOmniFeedback(
        context,
        l10n.adminRecalculateStorageTitle,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      OmniHaptic.warn();
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.adminRecalculateStorageTitle, error),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) {
        setState(() => _recalculating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewport = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(viewport);
    final tb = TabletV2Tokens.of(context);
    final hPad = isTablet ? (viewport.width * 0.04).clamp(28.0, 52.0) : 20.0;
    final headerPad =
        isTablet
            ? (((viewport.width - 1120.0) / 2.0).clamp(0.0, double.infinity) +
                hPad)
            : null;
    final failedCount =
        ref.watch(adminConsoleControllerProvider).asData?.value.tasks.failed ??
        0;

    final scaffold = Scaffold(
      backgroundColor: isTablet ? tb.pageBg : Colors.transparent,
      body: MobileOverlayScaffold(
        title: l10n.desktopNavAdmin,
        subtitle: l10n.adminOverviewSubtitle,
        headerHorizontalPadding: headerPad,
        onBack: () {
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          } else {
            context.go('/portal');
          }
        },
        scrollResetKey: _tab,
        actions: [
          if (isTablet)
            TabletTopbarActionButton(
              tooltip: l10n.videoRefreshTooltip,
              icon: OmniIcons.refresh,
              diameter: 40,
              flat: true,
              onTap: _refreshActive,
            )
          else
            MobileGlassIconButton(
              tooltip: l10n.videoRefreshTooltip,
              vector: OmniIcons.refresh,
              onPressed: _refreshActive,
            ),
        ],
        bodyBuilder: (context, topInset) {
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isTablet ? 1120 : 650),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: topInset + (isTablet ? 12 : 4)),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      hPad,
                      0,
                      hPad,
                      isTablet ? 14 : 10,
                    ),
                    child:
                        isTablet
                            ? _AdminTabletTabStrip(
                              selected: _tab,
                              onSelected: (next) {
                                OmniHaptic.tap();
                                setState(() => _tab = next);
                              },
                            )
                            : _AdminNeutralSeg<_AdminLiteTab>(
                              values: _AdminLiteTab.values,
                              selected: _tab,
                              labelBuilder: (tab) => _adminTabLabel(l10n, tab),
                              onSelected: (next) {
                                OmniHaptic.tap();
                                setState(() => _tab = next);
                              },
                            ),
                  ),
                  if (failedCount > 0)
                    Padding(
                      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
                      child: _AdminFailedTasksBanner(
                        failedCount: failedCount,
                        onOpenFailedTasks: _openFailedTasks,
                      ),
                    ),
                  Expanded(
                    child: MobileSegmentPager<_AdminLiteTab>(
                      sections: _AdminLiteTab.values,
                      current: _tab,
                      onChanged: (next) => setState(() => _tab = next),
                      pageBuilder:
                          (context, tab) => switch (tab) {
                            _AdminLiteTab.overview => _AdminLiteOverviewTab(
                              horizontalPad: hPad,
                              recalculating: _recalculating,
                              canRecalculate: _canManageConfig(),
                              onRecalculate: _recalculateStorage,
                              onOpenFailedTasks: _openFailedTasks,
                            ),
                            _AdminLiteTab.security => _AdminLiteSecurityTab(
                              horizontalPad: hPad,
                            ),
                            _AdminLiteTab.config => _AdminLiteConfigTab(
                              horizontalPad: hPad,
                            ),
                          },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (isTablet) {
      return BackdropVisualScope(
        data: BackdropVisualData.inactive,
        child: scaffold,
      );
    }
    return MobilePageSurface(backdropOpacity: 0.92, child: scaffold);
  }
}

String _adminTabLabel(AppLocalizations l10n, _AdminLiteTab tab) =>
    switch (tab) {
      _AdminLiteTab.overview => l10n.filesInspectorTabOverview,
      _AdminLiteTab.security => l10n.profileGroupSecurity,
      _AdminLiteTab.config => l10n.adminConfigCenter,
    };

/// 平板端管理台滑动药丸页签条：单层高亮胶囊在页签间平滑滑移，与媒体分段导航保持一致手感。
class _AdminTabletTabStrip extends StatelessWidget {
  const _AdminTabletTabStrip({
    required this.selected,
    required this.onSelected,
  });

  final _AdminLiteTab selected;
  final ValueChanged<_AdminLiteTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selectedIndex = _AdminLiteTab.values.indexOf(selected);
    return _AdminSlidingPillBar(
      height: 40,
      isPrimaryTab: true,
      selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
      onSelected: (index) => onSelected(_AdminLiteTab.values[index]),
      items: [
        for (final tab in _AdminLiteTab.values)
          _AdminSlidingPillItem(label: _adminTabLabel(l10n, tab)),
      ],
    );
  }
}

class _AdminFailedTasksBanner extends StatelessWidget {
  const _AdminFailedTasksBanner({
    required this.failedCount,
    required this.onOpenFailedTasks,
  });

  final int failedCount;
  final VoidCallback onOpenFailedTasks;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final tb = TabletV2Tokens.of(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    return MobilePressable(
      onTap: onOpenFailedTasks,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isTablet ? 16 : 14,
          vertical: isTablet ? 11 : 12,
        ),
        decoration: BoxDecoration(
          color: env.statusWarning.withValues(alpha: tb.isLight ? 0.12 : 0.16),
          borderRadius: BorderRadius.circular(isTablet ? 16 : 14),
          border: Border.all(color: env.statusWarning.withValues(alpha: 0.34)),
        ),
        child: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              size: 18,
              color: env.statusWarning,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.adminFailedTasksBanner(failedCount),
                style: TextStyle(
                  color: isTablet ? tb.panelInk : env.ink,
                  fontSize: AppTypography.bodySmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            OmniIcon(
              icon: OmniIcons.chevron,
              size: 14,
              color: isTablet ? tb.panelMuted : env.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}
