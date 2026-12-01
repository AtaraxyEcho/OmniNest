import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart' show SystemNavigator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/files/file_dashboard.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/portal/application/portal_dashboard_providers.dart';
import 'package:omninest/features/portal/application/weather_provider.dart';
import 'package:omninest/features/portal/presentation/widgets/portal_media_thumbnail.dart';
import 'package:omninest/features/portal/presentation/widgets/portal_mobile_tier.dart';
import 'package:omninest/features/portal/presentation/widgets/weather_detail_sheet.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_cover_image.dart';
import 'package:omninest/features/video/domain/movie_detail_routes.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';

part 'portal_mobile_hosted_content.dart';
part 'portal_mobile_hosted_recent.dart';
part 'portal_mobile_hosted_stats.dart';

/// Portal 移动托管入口：手机与平板共用 Spatial Home，宽屏由路由选择桌面首页。
class PortalMobileShell extends ConsumerStatefulWidget {
  const PortalMobileShell({super.key});

  @override
  ConsumerState<PortalMobileShell> createState() => _PortalMobileShellState();
}

class _PortalMobileShellState extends ConsumerState<PortalMobileShell> {
  DateTime? _lastBackPress;

  Future<void> _onRefresh() async {
    // 用户显式下拉刷新，不受分区节流限制。
    await ref.read(portalDashboardActionsProvider).refreshAll(force: true);
  }

  /// 门户是分支根路由，第一次返回仅提示，第二次确认才退出应用。
  void _handleBackRequest() {
    final now = DateTime.now();
    if (_lastBackPress == null ||
        now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
      _lastBackPress = now;
      showOmniFeedback(
        context,
        AppLocalizations.of(context).portalPressBackAgain,
        duration: const Duration(seconds: 2),
      );
      return;
    }
    unawaited(SystemNavigator.pop());
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBackRequest();
      },
      child: _HostedPortalContent(onRefresh: _onRefresh),
    );
  }
}
