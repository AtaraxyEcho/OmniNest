import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';
import 'package:omninest/features/notifications/application/notification_controller.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/media_import_queue_controller.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/profile/application/profile_controller.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';

/// 汇总当前未读通知数与运行中后台任务数，供顶栏头像角标与账户面板行共享。
///
/// [includeLocalQueues] 为 false 时（顶栏头像）仅监听通知与后端任务摘要，
/// 避免首页冷启动触发文件列表拉取或污染仅桩住通知/任务的测试；
/// 账户面板展开后再按需纳入本地导入与上传队列。
({int unread, int running, int failed}) _watchShellActivityCounts(
  WidgetRef ref, {
  bool includeLocalQueues = false,
}) {
  final unread = ref.watch(unreadCountProvider);
  final summary = ref.watch(activeTaskSummaryProvider).asData?.value;
  final localRunning =
      includeLocalQueues
          ? ref
                  .watch(mediaImportQueueProvider)
                  .where((task) => task.isActive)
                  .length +
              (ref
                      .watch(fileBrowserControllerProvider)
                      .asData
                      ?.value
                      .uploadQueueBadgeCount ??
                  0)
          : 0;
  final running = (summary?.activeCount ?? 0) + localRunning;
  return (unread: unread, running: running, failed: summary?.failedCount ?? 0);
}

/// 顶栏账户头像：点击打开承载低频系统能力的账户面板，右上角汇总展示未读通知 + 运行中任务角标。
class MobileAccountAvatar extends ConsumerWidget {
  const MobileAccountAvatar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(userDisplayNameProvider);
    final avatarUrl = ref.watch(userAvatarUrlProvider);
    final online = ref.watch(appOnlineStatusProvider).asData?.value != false;
    final counts = _watchShellActivityCounts(ref);
    final totalBadge = counts.unread + counts.running;
    final badgeLabel =
        totalBadge > 0 ? (totalBadge > 99 ? '99+' : '$totalBadge') : null;
    final initials =
        name.isNotEmpty ? name.characters.first.toUpperCase() : '?';
    return Tooltip(
      message: AppLocalizations.of(context).accountSheetTitle,
      child: MobilePressable(
        semanticLabel: AppLocalizations.of(context).accountSheetTitle,
        onTap: () => showOmniAccountSheet(context),
        child: SizedBox(
          width: 46,
          height: 46,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Align(
                child: ClipOval(
                  child: SizedBox(
                    width: 43,
                    height: 43,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: context.env.avatarBg),
                        if (avatarUrl != null && avatarUrl.isNotEmpty)
                          Image.network(
                            avatarUrl,
                            fit: BoxFit.cover,
                            cacheWidth: quantizedDecodeWidth(
                              logicalWidth: 43,
                              devicePixelRatio: MediaQuery.devicePixelRatioOf(
                                context,
                              ),
                            ),
                            cacheHeight: quantizedDecodeWidth(
                              logicalWidth: 43,
                              devicePixelRatio: MediaQuery.devicePixelRatioOf(
                                context,
                              ),
                            ),
                            errorBuilder:
                                (_, _, _) => _initials(context, initials, 13),
                          )
                        else
                          _initials(context, initials, 13),
                      ],
                    ),
                  ),
                ),
              ),
              if (badgeLabel != null)
                Positioned(
                  right: -2,
                  top: -2,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 19,
                      minHeight: 19,
                    ),
                    child: Container(
                      key: const ValueKey('omninest.mobile.avatar-badge'),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: context.env.accent,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: context.env.surfaceRaised,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        badgeLabel,
                        style: TextStyle(
                          color: context.env.onAccent,
                          fontSize: AppTypography.labelSmall,
                          fontWeight: FontWeight.w700,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                right: 2,
                bottom: 2,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: online ? context.env.accent : context.env.white46,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.env.surfaceRaised,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _initials(BuildContext context, String initials, double fontSize) {
    return Center(
      child: Text(
        initials,
        style: TextStyle(
          color: context.env.avatarFg,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 打开账户面板：头像菜单承载通知、设备、视觉环境与设置等系统能力。
///
/// 面板内容高度封顶 85% 视口并可滚动：矮屏与放大字号下不再溢出。
/// 减弱动效时进出即时完成（noAnimation），面板终态呈现不变。
Future<void> showOmniAccountSheet(BuildContext ownerContext) {
  return showModalBottomSheet<void>(
    context: ownerContext,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: ownerContext.env.modalScrim,
    sheetAnimationStyle:
        MotionToken.prefersReduced(ownerContext)
            ? AnimationStyle.noAnimation
            : null,
    builder:
        (context) => MobileSheetSemantics(
          child: _OmniAccountSheet(ownerContext: ownerContext),
        ),
  );
}

class _OmniAccountSheet extends ConsumerWidget {
  const _OmniAccountSheet({required this.ownerContext});

  final BuildContext ownerContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.env.sheetSolid,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: context.env.line13)),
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _SheetHandle(),
                  const _AccountProfileRow(),
                  const _AccountStatusRow(),
                  _AccountNavRows(ownerContext: ownerContext),
                  const _ManageAccountButton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 自绘拖拽把手（36×4 白 22%），替代 Material 默认把手。
class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: context.env.line25,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

class _AccountProfileRow extends ConsumerWidget {
  const _AccountProfileRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    final name = ref.watch(userDisplayNameProvider);
    final email = profile?.email ?? '';
    final avatarUrl = ref.watch(userAvatarUrlProvider);
    final initials =
        name.isNotEmpty ? name.characters.first.toUpperCase() : '?';
    return MobilePressable(
      semanticLabel: name,
      onTap: () => _closeAnd(context, (router) => router.push('/profile')),
      child: Container(
        constraints: const BoxConstraints(minHeight: 65),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            ClipOval(
              child: SizedBox(
                width: 50,
                height: 50,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: context.env.avatarBg),
                    if (avatarUrl != null && avatarUrl.isNotEmpty)
                      Image.network(
                        avatarUrl,
                        fit: BoxFit.cover,
                        cacheWidth: quantizedDecodeWidth(
                          logicalWidth: 50,
                          devicePixelRatio: MediaQuery.devicePixelRatioOf(
                            context,
                          ),
                        ),
                        cacheHeight: quantizedDecodeWidth(
                          logicalWidth: 50,
                          devicePixelRatio: MediaQuery.devicePixelRatioOf(
                            context,
                          ),
                        ),
                        errorBuilder:
                            (_, _, _) => _initials(context, initials, 15),
                      )
                    else
                      _initials(context, initials, 15),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.env.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (email.isNotEmpty)
                    Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.env.inkMuted,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                ],
              ),
            ),
            OmniIcon(
              icon: OmniIcons.chevron,
              size: 18,
              color: context.env.inkMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _initials(BuildContext context, String initials, double fontSize) {
    return Center(
      child: Text(
        initials,
        style: TextStyle(
          color: context.env.avatarFg,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AccountStatusRow extends ConsumerWidget {
  const _AccountStatusRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final online = ref.watch(appOnlineStatusProvider).asData?.value != false;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 13),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      decoration: BoxDecoration(
        color: context.env.accentInk.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: online ? context.env.accent : context.env.white46,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  online
                      ? l10n.accountStatusHealthy
                      : l10n.accountStatusOffline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.env.ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            online ? l10n.accountStatusSyncNote : l10n.accountStatusOfflineNote,
            style: TextStyle(color: context.env.inkMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _AccountNavRows extends ConsumerWidget {
  const _AccountNavRows({required this.ownerContext});

  final BuildContext ownerContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final counts = _watchShellActivityCounts(ref, includeLocalQueues: true);
    final unread = counts.unread;
    final running = counts.running;
    final sessions = ref.watch(userSessionsProvider).asData?.value;
    final backdrop = ref.watch(appBackdropControllerProvider).asData?.value;
    final backdropTitle = backdrop?.selectedBackdrop?.title;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.env.line13)),
      ),
      child: Column(
        children: [
          _AccountSheetRow(
            icon: OmniIcons.bell,
            label: l10n.accountEntryNotifications,
            subtitle:
                unread > 0
                    ? l10n.accountEntryNotificationsSub(unread)
                    : l10n.accountEntryNotificationsNone,
            badge: unread > 0 ? (unread > 99 ? '99+' : '$unread') : null,
            onTap:
                () => _closeAnd(
                  context,
                  (router) => router.push('/notifications'),
                ),
          ),
          _AccountSheetRow(
            icon: OmniIcons.queue,
            label: l10n.desktopBackgroundTasks,
            subtitle:
                running > 0
                    ? l10n.desktopTasksSummary(running, counts.failed)
                    : l10n.desktopNothingRunning,
            badge: running > 0 ? (running > 99 ? '99+' : '$running') : null,
            onTap: () => _closeAnd(context, (router) => router.push('/tasks')),
          ),
          _AccountSheetRow(
            icon: OmniIcons.device,
            label: l10n.accountEntryDevices,
            subtitle:
                sessions == null
                    ? null
                    : l10n.accountEntryDevicesSub(sessions.length),
            onTap:
                () => _closeAnd(
                  context,
                  (router) => router.push('/profile?section=security'),
                ),
          ),
          _AccountSheetRow(
            icon: OmniIcons.image,
            label: l10n.accountEntryEnvironment,
            subtitle:
                backdropTitle?.isNotEmpty == true
                    ? backdropTitle
                    : l10n.accountEntryEnvironmentDefault,
            // 移动端改用样例 EnvSettings 全覆盖抽屉（视觉环境专页），经 _closeAnd 串行退场。
            onTap: () => _openBackdrop(context),
          ),
          _AccountSheetRow(
            icon: OmniIcons.grid,
            label: l10n.toolsEntryLabel,
            subtitle: l10n.toolsEntrySub,
            onTap: () => _closeAnd(context, (router) => router.push('/tools')),
          ),
          _AccountSheetRow(
            icon: OmniIcons.settings,
            label: l10n.accountEntrySettings,
            subtitle: l10n.accountEntrySettingsSub,
            onTap:
                () => _closeAnd(
                  context,
                  (router) => router.push('/profile?section=appearance'),
                ),
          ),
        ],
      ),
    );
  }

  void _openBackdrop(BuildContext sheetContext) {
    _closeAnd(sheetContext, (_) {
      if (ownerContext.mounted) {
        unawaited(showMobileEnvSettingsSheet(ownerContext));
      }
    });
  }
}

/// 关闭账户面板，等它真正退场后再发起跳转。
///
/// 同帧 pop + push 会让两条路由动画并发：整屏玻璃模糊与两层内容同帧重绘，
/// 而推入页按背景策略是透明表面（见 `RouteEnvironmentSurface`），于是正在
/// 下滑的面板和它的遮罩会从新页面底下透出来。串行化后同一时刻只有一条动画。
///
/// 跳转句柄收 `GoRouter` 而不是沿用面板的 `BuildContext`：面板 pop 之后该
/// context 即失效，延迟执行再走 context 就是跨生命周期访问。看门狗定时器
/// 保证跳转不会被丢掉——兜住任何不再派发 `dismissed` 的退场路径。
void _closeAnd(
  BuildContext sheetContext,
  void Function(GoRouter router) action,
) {
  // 只弹面板自身（modal 路由）；根导航 pop 会炸掉最后一页。
  final router = GoRouter.of(sheetContext);
  final navigator = Navigator.of(sheetContext);
  final animation = ModalRoute.of(sheetContext)?.animation;
  if (animation == null) {
    navigator.pop();
    action(router);
    return;
  }

  var dispatched = false;
  late Timer watchdog;
  late void Function(AnimationStatus) onStatus;

  void dispatch() {
    if (dispatched) {
      return;
    }
    dispatched = true;
    watchdog.cancel();
    animation.removeStatusListener(onStatus);
    action(router);
  }

  onStatus = (status) {
    if (status == AnimationStatus.dismissed) {
      dispatch();
    }
  };
  watchdog = Timer(_sheetDismissWatchdog, dispatch);
  animation.addStatusListener(onStatus);
  navigator.pop();
}

/// 面板退场约 250ms，留一档冗余；超过这个时间还没收到退场事件就照常跳转。
const Duration _sheetDismissWatchdog = Duration(milliseconds: 400);

class _AccountSheetRow extends StatelessWidget {
  const _AccountSheetRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.badge,
  });

  final OmniIconsData icon;
  final String label;

  /// 行副标题（真实数据：未读数 / 设备数 / 壁纸名 / 设置域）。
  final String? subtitle;
  final VoidCallback onTap;

  /// 行尾数量徽标（如未读通知数）。
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return MobilePressable(
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 61),
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.env.line07)),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: context.env.surfaceTint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: OmniIcon(
                  icon: icon,
                  size: 18,
                  color: context.env.accentInk,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.env.ink,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.env.inkMuted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (badge != null) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.env.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(
                      color: context.env.onAccent,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
            OmniIcon(
              icon: OmniIcons.chevron,
              size: 18,
              color: context.env.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _ManageAccountButton extends StatelessWidget {
  const _ManageAccountButton();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: OutlinedButton(
        onPressed:
            () => _closeAnd(context, (router) => router.push('/profile')),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(47),
          foregroundColor: context.env.ink,
          backgroundColor: context.env.line07,
          side: BorderSide.none,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(l10n.accountManageAccount),
      ),
    );
  }
}
