import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/app/module_entry_refresh_listener.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/notifications/application/notification_controller.dart';
import 'package:omninest/features/notifications/domain/notification_models.dart';
import 'package:omninest/features/notifications/presentation/utils/notification_action.dart';
import 'package:omninest/features/notifications/presentation/utils/notification_time_format.dart';
import 'package:omninest/features/notifications/presentation/utils/notification_type_l10n.dart';

/// 通知中心移动形态（对齐样例 module-overlay）：玻璃横幅 + All/Unread
/// 两档分段 + 全部已读 + 按天分组发丝线列表（图标胶囊 + 未读点 +
/// 动作胶囊），滚动到底自动追加加载下一页。
///
/// 由 [NotificationPage] 在 MobileShellScope 托管态分流渲染；路由经
/// MobileHostedRoute 挂 scope，使页内工位弹窗（清空确认等）走底部面板。
class NotificationMobileView extends ConsumerStatefulWidget {
  const NotificationMobileView({super.key});

  @override
  ConsumerState<NotificationMobileView> createState() =>
      _NotificationMobileViewState();
}

class _NotificationMobileViewState
    extends ConsumerState<NotificationMobileView> {
  static const int _pageSize = 20;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ref.read(notificationControllerProvider.notifier).load(size: _pageSize);
    });
  }

  bool _onBodyScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical &&
        notification.metrics.extentAfter < 240) {
      ref
          .read(notificationControllerProvider.notifier)
          .loadMore(size: _pageSize);
    }
    return false;
  }

  /// 进入通知分支时重拉当前筛选页与未读数。
  ///
  /// 用 `refreshForRealtime` 而不是 `load(page: 0)`：前者保留用户已翻页的
  /// 阅读位置，只把已有页重取，后者会把人弹回第一页。
  Future<void> _refreshOnEntry() async {
    await ref
        .read(notificationControllerProvider.notifier)
        .refreshForRealtime(size: _pageSize);
    if (!mounted) {
      return;
    }
    await ref.read(unreadCountProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(notificationControllerProvider);
    final unreadCount = ref.watch(unreadCountProvider);
    final canManage = ref.watch(userCapabilitiesProvider).canManageOwnActivity;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
    final horizontalPad =
        isTablet ? (viewportWidth * 0.04).clamp(28.0, 52.0) : 20.0;
    final headerHorizontalPad =
        isTablet
            ? (((viewportWidth - 1120.0) / 2.0).clamp(0.0, double.infinity) +
                horizontalPad)
            : 14.0;
    final tabletBg = isTablet ? TabletV2Tokens.of(context).pageBg : null;
    final bodyScaffold = Scaffold(
      backgroundColor: tabletBg ?? Colors.transparent,
      body: MobileOverlayScaffold(
        title: l10n.notificationTitle,
        subtitle:
            unreadCount > 0
                ? l10n.notificationUnreadCount(unreadCount)
                : l10n.notificationSubtitleAllRead,
        headerHorizontalPadding: headerHorizontalPad,
        onBack:
            () => context.canPop() ? context.pop() : context.go('/portal'),
        scrollResetKey: state.filter,
        actions: [
          if (isTablet)
            TabletTopbarActionButton(
              tooltip: l10n.profileNotificationSettings,
              icon: OmniIcons.settings,
              diameter: 40,
              flat: true,
              onTap: () => unawaited(context.push('/profile/notifications')),
            )
          else
            MobileGlassIconButton(
              tooltip: l10n.profileNotificationSettings,
              vector: OmniIcons.settings,
              // push 而非 go：`/profile/notifications` 只是重定向入口，
              // 用 go 会换掉整条栈，之后侧滑没有可弹层直接结束 Activity。
              onPressed:
                  () => unawaited(context.push('/profile/notifications')),
            ),
        ],
            bodyBuilder:
                (context, topInset) => Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    // 对齐原型 tablet.css:221-232：顶栏通栏铺满，正文区在平板使用 1120px 宽舞台。
                    constraints: BoxConstraints(
                      maxWidth: isTablet ? 1120 : 650,
                    ),
                    child: NestedScrollView(
                      headerSliverBuilder:
                          (context, _) => [
                            SliverToBoxAdapter(
                              child: SizedBox(height: topInset),
                            ),
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  horizontalPad,
                                  isTablet ? 20 : 2,
                                  horizontalPad,
                                  14,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: MobileSegmentedControl<
                                        NotificationFilter
                                      >(
                                        values: const [
                                          NotificationFilter.all,
                                          NotificationFilter.unread,
                                        ],
                                        selected: state.filter,
                                        shrinkToFit: true,
                                        labelBuilder:
                                            (filter) => switch (filter) {
                                              NotificationFilter.all =>
                                                AppLocalizations.of(
                                                  context,
                                                ).notificationFilterAllLabel,
                                              NotificationFilter.unread =>
                                                AppLocalizations.of(
                                                  context,
                                                ).notificationFilterUnreadLabel,
                                            },
                                        onSelected: (filter) {
                                          ref
                                              .read(
                                                notificationControllerProvider
                                                    .notifier,
                                              )
                                              .setFilter(
                                                filter,
                                                size: _pageSize,
                                              );
                                        },
                                      ),
                                    ),
                                    if (canManage) ...[
                                      const SizedBox(width: 10),
                                      _NotificationMarkAllButton(
                                        label: l10n.notificationMarkAllRead,
                                        enabled: unreadCount > 0,
                                        onTap: _markAllRead,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                      body: _buildBody(context, state, canManage),
                    ),
                  ),
                ),
          ),
        );
    // 重进通知分支时节流刷新列表与未读数；平板 14D 子页使用纯净 --tb-page，不叠半透模糊层。
    return ModuleEntryRefreshListener(
      modulePath: '/notifications',
      onRefresh: () => unawaited(_refreshOnEntry()),
      child:
          isTablet
              ? BackdropVisualScope(
                data: BackdropVisualData.inactive,
                child: bodyScaffold,
              )
              : MobilePageSurface(
                exposeBackdrop: true,
                backdropOpacity: 0.92,
                child: bodyScaffold,
              ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    NotificationState state,
    bool canManage,
  ) {
    final env = context.env;
    if (state.isLoading && state.items.isEmpty) {
      return Center(
        child: CircularProgressIndicator.adaptive(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(env.inkMuted),
        ),
      );
    }
    if (state.loadFailed && state.items.isEmpty) {
      final l10n = AppLocalizations.of(context);
      return RefreshIndicator(
        onRefresh: _refreshOnEntry,
        child: LayoutBuilder(
          builder:
              (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: EnvEmptyState(
                      icon: OmniIcons.bell,
                      title: l10n.notificationLoadFailed,
                      actionLabel: l10n.commonRetry,
                      onAction:
                          () => ref
                              .read(notificationControllerProvider.notifier)
                              .load(size: 20),
                    ),
                  ),
                ),
              ),
        ),
      );
    }
    if (state.items.isEmpty) {
      final l10n = AppLocalizations.of(context);
      final isUnreadTab = state.filter == NotificationFilter.unread;
      return RefreshIndicator(
        onRefresh: _refreshOnEntry,
        child: LayoutBuilder(
          builder:
              (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: EnvEmptyState(
                      icon: isUnreadTab ? OmniIcons.check : OmniIcons.bell,
                      title:
                          isUnreadTab
                              ? l10n.notificationSubtitleAllRead
                              : l10n.notificationEmpty,
                      message:
                          isUnreadTab
                              ? l10n.notificationEmptyHint
                              : l10n.notificationEmptyHint,
                    ),
                  ),
                ),
              ),
        ),
      );
    }
    final entries = _NotificationListEntry.build(context, state.items);
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
    final horizontalPad =
        isTablet
            ? (MediaQuery.sizeOf(context).width * 0.04).clamp(28.0, 52.0)
            : 20.0;
    if (isTablet) {
      // 对齐原型 tablet.css:226 + tablet-v2.css:2308-2324：平板宽屏通知中心使用
      // 2 列无框发丝线网格（>=900dp 双列并排、窄屏单列），按日期分组展示。
      final tb = TabletV2Tokens.of(context);
      final groups = <({String? label, List<NotificationDto> items})>[];
      for (final entry in entries) {
        if (entry.notification == null) {
          groups.add((label: entry.groupLabel, items: <NotificationDto>[]));
        } else {
          if (groups.isEmpty) {
            groups.add((label: null, items: <NotificationDto>[]));
          }
          groups.last.items.add(entry.notification!);
        }
      }
      Widget buildCell(NotificationDto item) => Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: tb.line)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: _NotificationMobileRow(
          notification: item,
          canManage: canManage,
          onTap: () => _markRead(item),
          onDelete: () => _deleteNotification(item),
        ),
      );
      return RefreshIndicator(
        onRefresh: _refreshOnEntry,
        child: NotificationListener<ScrollNotification>(
          onNotification: _onBodyScrollNotification,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 900;
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  6,
                  horizontalPad,
                  24 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  for (final group in groups) ...[
                    if (group.label != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
                        child: Text(
                          group.label!,
                          style: TextStyle(
                            fontSize: AppTypography.labelMicro,
                            height: 1.45,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w700,
                            color: tb.panelMuted,
                          ),
                        ),
                      ),
                    if (twoCols)
                      for (var i = 0; i < group.items.length; i += 2)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: buildCell(group.items[i])),
                            const SizedBox(width: 16),
                            Expanded(
                              child:
                                  i + 1 < group.items.length
                                      ? buildCell(group.items[i + 1])
                                      : const SizedBox.shrink(),
                            ),
                          ],
                        )
                    else
                      for (final item in group.items) buildCell(item),
                  ],
                  if (state.isLoading) const _NotificationListLoadingFooter(),
                ],
              );
            },
          ),
        ),
      );
    }
    // 对齐原型 polish.css:246-247 `.notif-card`：手机端同样按日期分组收入 r20 圆角卡片。
    final phoneGroups = <({String? label, List<NotificationDto> items})>[];
    for (final entry in entries) {
      if (entry.notification == null) {
        phoneGroups.add((label: entry.groupLabel, items: <NotificationDto>[]));
      } else {
        if (phoneGroups.isEmpty) {
          phoneGroups.add((label: null, items: <NotificationDto>[]));
        }
        phoneGroups.last.items.add(entry.notification!);
      }
    }
    return RefreshIndicator(
      onRefresh: _refreshOnEntry,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onBodyScrollNotification,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            2,
            20,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            for (final group in phoneGroups) ...[
              if (group.label != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 12, 0, 8),
                  child: Text(
                    group.label!,
                    style: TextStyle(
                      fontSize: 11, // ignore: font_size_whitelist
                      height: 1.45,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w700,
                      color: env.groupLabelInk,
                    ),
                  ),
                ),
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color:
                      LowPerfScope.isSolidSurface(context)
                          ? env.surfaceGlass
                          : env.surfaceTint,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: env.line09),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < group.items.length; i++) ...[
                      if (i > 0)
                        Divider(height: 1, thickness: 1, color: env.line07),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: _NotificationMobileRow(
                          notification: group.items[i],
                          canManage: canManage,
                          onTap: () => _markRead(group.items[i]),
                          onDelete: () => _deleteNotification(group.items[i]),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (state.isLoading) const _NotificationListLoadingFooter(),
          ],
        ),
      ),
    );
  }

  Future<void> _markRead(NotificationDto notification) async {
    if (notification.read) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(notificationControllerProvider.notifier)
          .markRead(notification.id);
    } catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          failureToast(l10n, l10n.notificationMarkReadFailed, error),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }

  Future<void> _markAllRead() async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(notificationControllerProvider.notifier).markAllRead();
      if (mounted) {
        showOmniFeedback(
          context,
          l10n.notificationSubtitleAllRead,
          severity: OmniFeedbackSeverity.success,
        );
      }
    } catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          failureToast(l10n, l10n.notificationMarkAllReadFailed, error),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }

  Future<void> _deleteNotification(NotificationDto notification) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(notificationControllerProvider.notifier)
          .deleteNotification(notification.id);
    } catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          failureToast(l10n, l10n.notificationDeleteFailed, error),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }
}

/// 对齐原型 polish.css:239-241 `.notif-mark-btn`：常驻 36dp 胶囊，无未读时降至 0.42 透明禁用。
class _NotificationMarkAllButton extends StatelessWidget {
  const _NotificationMarkAllButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final tb = TabletV2Tokens.of(context);
    final isLight = env.brightness == Brightness.light;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    return IgnorePointer(
      ignoring: !enabled,
      child: AnimatedOpacity(
        opacity: enabled ? 1.0 : 0.42,
        alwaysIncludeSemantics: true,
        duration: MotionToken.reduced(context, MotionToken.fast),
        child: Material(
          color:
              solidSurface || isLight
                  ? env.surfaceGlass
                  : (tb.panelColor ?? env.line07),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: isLight ? tb.line2 : env.line10),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: enabled ? onTap : null,
            child: Container(
              constraints: const BoxConstraints(minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OmniIcon(icon: OmniIcons.check, size: 14, color: env.ink),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      fontWeight: FontWeight.w500,
                      color: env.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 分组行模型：通知流按样例两档（今天/更早）插入分组眉标。
class _NotificationListEntry {
  const _NotificationListEntry({this.notification, this.groupLabel});

  final NotificationDto? notification;
  final String? groupLabel;

  static List<_NotificationListEntry> build(
    BuildContext context,
    List<NotificationDto> items,
  ) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entries = <_NotificationListEntry>[];
    String? lastGroup;
    for (final item in items) {
      final created = DateTime(
        item.createdAt.year,
        item.createdAt.month,
        item.createdAt.day,
      );
      final String group =
          created == today
              ? l10n.notificationGroupToday
              : l10n.notificationGroupEarlier;
      if (group != lastGroup) {
        entries.add(_NotificationListEntry(groupLabel: group));
        lastGroup = group;
      }
      entries.add(_NotificationListEntry(notification: item));
    }
    return entries;
  }
}

/// 单条通知（样例 .notif-row）：42px 圆角方形图标 + 主体列（标题 12/
/// 正文 9/动作链接）+ 右侧时间戳竖列（未读点在下），行高不小于 68，
/// 发丝线分隔，已读整行 55% 透明度；末滑删除（具备写权限时），点击
/// 整行标记已读。
class _NotificationMobileRow extends StatelessWidget {
  const _NotificationMobileRow({
    required this.notification,
    required this.canManage,
    required this.onTap,
    required this.onDelete,
  });

  final NotificationDto notification;
  final bool canManage;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final isUnread = !notification.read;
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
    final tb = TabletV2Tokens.of(context);
    final row = Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: EdgeInsets.symmetric(
        horizontal: isTablet ? 8 : 0,
        vertical: 12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Builder(
            builder: (context) {
              final upper = notification.type.toUpperCase();
              final iconTint =
                  upper.contains('FAIL') ||
                          upper.contains('ERROR') ||
                          upper.contains('THREAT')
                      ? env.statusDanger
                      : upper.contains('WARN') || upper.contains('QUOTA')
                      ? env.statusWarning
                      : upper.contains('SYSTEM') || upper.contains('SECURITY')
                      ? env.ink
                      : env.accentInk;
              return Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  color: iconTint.withValues(alpha: 0.11),
                ),
                child: Icon(
                  notificationIconFor(notification),
                  size: 19,
                  color: iconTint,
                ),
              );
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (notification.title?.trim().isNotEmpty == true
                          ? notification.title!.trim()
                          : null) ??
                      synthesizedNotificationText(notification, l10n) ??
                      l10n.notificationNoTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize:
                        isTablet
                            ? AppTypography.miniPlayerTabletWideTitle
                            : AppTypography.bodyMedium,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                    color: isTablet ? tb.panelInk : env.ink,
                  ),
                ),
                if (notification.message?.isNotEmpty == true) ...[
                  const SizedBox(height: 3),
                  Text(
                    notification.message!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize:
                          isTablet
                              ? AppTypography.bodyMedium
                              : AppTypography.labelSmall,
                      height: 1.45,
                      color: isTablet ? tb.panelMuted : env.inkMuted,
                    ),
                  ),
                ],
                if (notificationActionFor(notification, l10n)
                    case final action?) ...[
                  const SizedBox(height: 2),
                  _NotificationActionLink(
                    action: action,
                    beforeNavigate: canManage && isUnread ? onTap : null,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                formatNotificationTime(context, notification.createdAt),
                style: TextStyle(
                  fontSize: AppTypography.labelSmall,
                  color: isTablet ? tb.panelMuted : env.inkMuted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (isUnread) ...[
                const SizedBox(height: 7),
                Builder(
                  builder: (context) {
                    final dotColor =
                        isTablet
                            ? tb.progAccent
                            : (env.brightness == Brightness.light
                                ? env.accentInk
                                : env.accent);
                    return Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: dotColor.withValues(alpha: 0.30),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ],
      ),
    );
    final tappableRow =
        canManage
            ? Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTap,
                child: row,
              ),
            )
            : row;
    final dimmedRow =
        isUnread
            ? tappableRow
            : Opacity(
              opacity: 0.55,
              alwaysIncludeSemantics: true,
              child: tappableRow,
            );
    if (!canManage) {
      return dimmedRow;
    }
    return Dismissible(
      key: ValueKey<String>('mobile-notification-${notification.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: env.statusDanger.withValues(alpha: 0.12),
          border: Border(
            top: BorderSide(color: env.line09),
            bottom: BorderSide(color: env.line07),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OmniIcon(icon: OmniIcons.trash, size: 18, color: env.statusDanger),
            const SizedBox(width: 7),
            Text(
              AppLocalizations.of(context).notificationDelete,
              style: TextStyle(
                fontSize: 11, // ignore: font_size_whitelist
                fontWeight: FontWeight.w700,
                color: env.statusDanger,
              ),
            ),
          ],
        ),
      ),
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) => onDelete(),
      child: dimmedRow,
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    if (MobileShellScope.isHosted(context)) {
      return showMobileConfirmSheet(
        context,
        title: l10n.notificationDelete,
        message: l10n.notificationDeleteConfirmMessage,
        confirmLabel: l10n.notificationDelete,
        destructive: true,
      );
    }
    return showWorkstationConfirmDialog(
      context,
      title: l10n.notificationDelete,
      message: l10n.notificationDeleteConfirmMessage,
      confirmLabel: l10n.notificationDelete,
      destructive: true,
    );
  }
}

/// 动作链接（样例 .notif-action）：酸绿文字 + 小箭头，无底色。
class _NotificationActionLink extends StatelessWidget {
  const _NotificationActionLink({required this.action, this.beforeNavigate});

  final NotificationAction action;
  final VoidCallback? beforeNavigate;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          beforeNavigate?.call();
          // 方式判定收在 helper 里：三个通知类型的目标是 /files（壳层分支路由），
          // 从壳外的通知页 push 分支路由会让 go_router 再压入第二个壳层页面并触发
          // Navigator 的重复 page key 断言；根级目标（/video、/profile）继续 push，
          // 系统返回才落得回通知中心。
          navigateNotificationAction(context, action.route);
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 35),
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                action.label,
                style: TextStyle(
                  fontSize: 11, // ignore: font_size_whitelist
                  fontWeight: FontWeight.w600,
                  color: env.accentInk,
                ),
              ),
              const SizedBox(width: 2),
              OmniIcon(icon: OmniIcons.chevron, size: 13, color: env.accentInk),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationListLoadingFooter extends StatelessWidget {
  const _NotificationListLoadingFooter();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 18),
      child: Center(
        child: SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator.adaptive(strokeWidth: 2),
        ),
      ),
    );
  }
}
