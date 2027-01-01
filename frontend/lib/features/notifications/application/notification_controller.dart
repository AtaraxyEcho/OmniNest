import 'dart:async';
import 'package:omninest/app/session/session_epoch.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/realtime_providers.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/features/notifications/application/notification_foreground_presenter.dart';
import 'package:omninest/features/notifications/data/notification_api.dart';
import 'package:omninest/features/notifications/domain/notification_models.dart';
import 'package:omninest/core/log/dev_log.dart';

final notificationApiProvider = Provider<NotificationApi>((ref) {
  return NotificationApi(ref.watch(apiClientProvider));
});

/// Home 活动预览使用的最近通知列表，由通知模块统一负责数据访问。
final notificationRecentPreviewProvider = FutureProvider<List<NotificationDto>>(
  (ref) async {
    ref.watch(sessionEpochProvider);
    final result = await ref.watch(notificationApiProvider).list(size: 3);
    return result.items;
  },
);

final notificationRealtimeSubscriptionProvider =
    Provider<StreamSubscription<Map<String, dynamic>>?>((ref) {
      final coordinator = ref.watch(realtimeCoordinatorProvider);
      if (coordinator == null) {
        return null;
      }
      final subscription = coordinator.notificationMessages.listen((json) {
        try {
          final notification = NotificationDto.fromJson(json);
          final inserted = ref
              .read(notificationControllerProvider.notifier)
              .prepend(notification);
          if (inserted && !notification.read) {
            ref.read(unreadCountProvider.notifier).increment();
          }
          // 转发到前台提示广播流，根部提示组件消费展示。
          ref
              .read(notificationForegroundEventControllerProvider)
              .add(notification);
        } catch (_) {
          return;
        }
      });
      ref.onDispose(() => unawaited(subscription.cancel()));
      return subscription;
    });

final unreadCountProvider = NotifierProvider<UnreadCountNotifier, int>(
  UnreadCountNotifier.new,
);

/// 维护通知未读数量。
class UnreadCountNotifier extends Notifier<int> {
  @override
  int build() {
    ref.watch(sessionEpochProvider);
    // 只跟随登录用户身份：同用户 token 刷新不重建，换号/登出重置计数。
    final userId = ref.watch(
      authSessionProvider.select((async) => async.value?.user?.id),
    );
    final generation = ++_generation;
    if (userId != null) {
      unawaited(_loadInitialCount(generation));
    }
    return 0;
  }

  int _generation = 0;

  Future<void> _loadInitialCount(int generation) async {
    try {
      final count = await ref.read(notificationApiProvider).unreadCount();
      if (ref.mounted && generation == _generation) {
        state = count;
      }
    } on Exception catch (error) {
      if (kDebugMode) {
        devLog('通知未读数初始化失败: ${error.runtimeType}');
      }
    }
  }

  void increment() => state++;

  void set(int value) => state = value;

  /// 从服务端严格刷新未读数量。
  Future<void> refresh() async {
    final generation = _generation;
    final count = await ref.read(notificationApiProvider).unreadCount();
    // 换号窗口内完成的旧请求不得覆盖新账号的未读数。
    if (!ref.mounted || generation != _generation) {
      return;
    }
    state = count;
  }
}

/// 通知中心筛选档位。
enum NotificationFilter { all, unread }

/// 通知列表状态
class NotificationState {
  const NotificationState({
    this.items = const [],
    this.total = 0,
    this.allTotal = 0,
    this.currentPage = 0,
    this.filter = NotificationFilter.all,
    this.isLoading = false,
    this.loadFailed = false,
  });

  final List<NotificationDto> items;

  /// 当前筛选下的通知总数（分页 totalElements）。
  final int total;

  /// 全部通知总数快照：仅在 all 筛选加载时更新，供未读视图下
  /// 「全部通知 (n)」标签展示最近已知值。
  final int allTotal;

  final int currentPage;

  final NotificationFilter filter;

  final bool isLoading;
  final bool loadFailed;

  NotificationState copyWith({
    List<NotificationDto>? items,
    int? total,
    int? allTotal,
    int? currentPage,
    NotificationFilter? filter,
    bool? isLoading,
    bool? loadFailed,
  }) {
    return NotificationState(
      items: items ?? this.items,
      total: total ?? this.total,
      allTotal: allTotal ?? this.allTotal,
      currentPage: currentPage ?? this.currentPage,
      filter: filter ?? this.filter,
      isLoading: isLoading ?? this.isLoading,
      loadFailed: loadFailed ?? this.loadFailed,
    );
  }
}

/// 通知控制器 Provider
final notificationControllerProvider =
    NotifierProvider<NotificationController, NotificationState>(
      NotificationController.new,
    );

/// 通知控制器 — 管理通知列表状态
class NotificationController extends Notifier<NotificationState> {
  @override
  NotificationState build() {
    ref.watch(sessionEpochProvider);
    // 重建时递增代际并清空在途编排：旧账号的响应不得写回新会话。
    _loadGeneration++;
    _activeOperation = null;
    _realtimeRefresh = null;
    _markingReadIds.clear();
    _appendMode = false;
    return const NotificationState();
  }

  NotificationApi get _api => ref.read(notificationApiProvider);

  Future<void>? _activeOperation;
  Future<void>? _realtimeRefresh;
  final Set<String> _markingReadIds = <String>{};
  int _loadGeneration = 0;

  bool get _unreadOnly => state.filter == NotificationFilter.unread;

  /// 列表是否为「滚动追加」形态：`loadMore` 置真，跳页/切档重置。
  /// `_refreshPages` 据此决定是否需要重拉当前页之前的各页。
  bool _appendMode = false;

  /// 加载通知列表（当前筛选）。
  Future<void> load({int page = 0, int size = 20}) async {
    final operation = _loadPage(page: page, size: size);
    _activeOperation = operation;
    try {
      await operation;
    } finally {
      if (identical(_activeOperation, operation)) {
        _activeOperation = null;
      }
    }
  }

  /// 切换筛选档位并回到第一页。
  Future<void> setFilter(NotificationFilter filter, {int size = 20}) async {
    if (state.filter == filter) return;
    state = state.copyWith(filter: filter, currentPage: 0, isLoading: true);
    await load(page: 0, size: size);
  }

  /// 跳转到指定页（0 基）。
  Future<void> goToPage(int page, {int size = 20}) async {
    if (page < 0 || page == state.currentPage) return;
    await load(page: page, size: size);
  }

  /// 追加加载下一页（移动端滚动加载）：按 id 去重后拼接到现有列表，
  /// 失败静默保持现状，翻页游标仅在成功时前移。
  Future<void> loadMore({int size = 20}) async {
    if (state.isLoading) {
      return;
    }
    _appendMode = true;
    final nextPage = state.currentPage + 1;
    final maxPage = (state.total / size).ceil() - 1;
    if (nextPage > maxPage) {
      return;
    }
    state = state.copyWith(isLoading: true);
    final generation = _loadGeneration;
    final filter = state.filter;
    try {
      final unreadOnly = filter == NotificationFilter.unread;
      final result = await _api.list(
        page: nextPage,
        size: size,
        unreadOnly: unreadOnly,
      );
      if (!ref.mounted ||
          generation != _loadGeneration ||
          filter != state.filter) {
        return;
      }
      // 实时刷新可能已替换列表：以当前列表为准按 id 去重后追加。
      final existingIds = state.items.map((item) => item.id).toSet();
      state = state.copyWith(
        items: [
          ...state.items,
          for (final item in result.items)
            if (!existingIds.contains(item.id)) item,
        ],
        total: result.total,
        allTotal: unreadOnly ? state.allTotal : result.total,
        currentPage: nextPage,
        isLoading: false,
      );
    } catch (_) {
      if (!ref.mounted || generation != _loadGeneration) {
        return;
      }
      state = state.copyWith(isLoading: false);
    }
  }

  /// 严格刷新当前通知分页，失败时保留失效记录等待重试。
  Future<void> refreshForRealtime({int size = 20}) async {
    final existing = _realtimeRefresh;
    if (existing != null) {
      await existing;
      return;
    }
    final operation = _refreshAfterCurrentOperation(size);
    _realtimeRefresh = operation;
    try {
      await operation;
    } finally {
      if (identical(_realtimeRefresh, operation)) {
        _realtimeRefresh = null;
      }
    }
  }

  Future<void> _refreshAfterCurrentOperation(int size) async {
    final active = _activeOperation;
    if (active != null) {
      await active;
    }
    final operation = _refreshPages(size);
    _activeOperation = operation;
    try {
      await operation;
    } finally {
      if (identical(_activeOperation, operation)) {
        _activeOperation = null;
      }
    }
  }

  Future<void> _refreshPages(int size) async {
    final current = state;
    final generation = _loadGeneration;
    final unreadOnly = _unreadOnly;
    // 桌面跳页只加载了当前一页，把所有页拼起来会把单页视图塞成整段历史；
    // 滚动追加模式（items 是 0..currentPage 的拼接）才需要重拉前面各页，
    // 缩减成前两页会让已经滚动过的列表在标记已读后突然变短。
    final pages =
        _appendMode
            ? await Future.wait([
              for (var page = 0; page <= current.currentPage; page++)
                _api.list(page: page, size: size, unreadOnly: unreadOnly),
            ])
            : [
              await _api.list(
                page: current.currentPage,
                size: size,
                unreadOnly: unreadOnly,
              ),
            ];
    if (!ref.mounted ||
        generation != _loadGeneration ||
        current.filter != state.filter) {
      return;
    }
    final seenIds = <String>{};
    final dedupedItems = <NotificationDto>[
      for (final page in pages)
        for (final item in page.items)
          if (seenIds.add(item.id)) item,
    ];
    state = NotificationState(
      items: dedupedItems,
      total: pages.last.total,
      allTotal: _unreadOnly ? current.allTotal : pages.last.total,
      currentPage: current.currentPage,
      filter: current.filter,
    );
  }

  /// 在列表头部插入一条通知（WebSocket 推送时使用）。
  /// 未读筛选视图下已读推送不可见；total/allTotal 分别跟随可见性与全量。
  bool prepend(NotificationDto notification) {
    final exists = state.items.any((item) => item.id == notification.id);
    final visibleInFilter = !_unreadOnly || !notification.read;
    state = state.copyWith(
      items:
          visibleInFilter
              ? [
                notification,
                for (final item in state.items)
                  if (item.id != notification.id) item,
              ]
              : state.items,
      total: !exists && visibleInFilter ? state.total + 1 : state.total,
      allTotal: !exists ? state.allTotal + 1 : state.allTotal,
    );
    return !exists;
  }

  Future<void> _loadPage({required int page, required int size}) async {
    // 首页、跳页与切档都只承载单页，后续刷新不能按追加形态拼历史。
    _appendMode = false;
    final generation = ++_loadGeneration;
    final filter = state.filter;
    final unreadOnly = filter == NotificationFilter.unread;
    state = state.copyWith(isLoading: true);
    try {
      final result = await _api.list(
        page: page,
        size: size,
        unreadOnly: unreadOnly,
      );
      if (!ref.mounted || generation != _loadGeneration) {
        return;
      }
      state = NotificationState(
        items: result.items,
        total: result.total,
        allTotal: unreadOnly ? state.allTotal : result.total,
        currentPage: page,
        filter: filter,
        loadFailed: false,
      );
    } catch (_) {
      if (!ref.mounted || generation != _loadGeneration) {
        return;
      }
      state = state.copyWith(isLoading: false, loadFailed: true);
    }
  }

  /// 标记指定通知为已读。未读筛选视图下已读条目随即移出列表。
  Future<void> markRead(String id) async {
    if (!_markingReadIds.add(id)) {
      return;
    }
    final generation = _loadGeneration;
    try {
      await _api.markRead([id]);
      if (!ref.mounted || generation != _loadGeneration) {
        return;
      }
      final wasUnread = state.items.any((item) => item.id == id && !item.read);
      if (_unreadOnly) {
        state = state.copyWith(
          items: [
            for (final n in state.items)
              if (n.id != id) n,
          ],
          total:
              wasUnread ? (state.total - 1).clamp(0, state.total) : state.total,
        );
      } else {
        state = state.copyWith(
          items: [
            for (final n in state.items)
              if (n.id == id) n.copyWith(read: true) else n,
          ],
        );
      }
      if (wasUnread) {
        final unread = ref.read(unreadCountProvider);
        ref
            .read(unreadCountProvider.notifier)
            .set((unread - 1).clamp(0, unread));
      }
    } finally {
      _markingReadIds.remove(id);
    }
  }

  /// 全部标记已读。未读筛选视图下列表清空。
  Future<void> markAllRead() async {
    final generation = _loadGeneration;
    await _api.markAllRead();
    if (!ref.mounted || generation != _loadGeneration) {
      return;
    }
    if (_unreadOnly) {
      state = state.copyWith(items: [], total: 0);
    } else {
      state = state.copyWith(
        items: [for (final n in state.items) n.copyWith(read: true)],
      );
    }
    ref.read(unreadCountProvider.notifier).set(0);
  }

  /// 删除指定通知（先同步乐观移除，满足 Dismissible 同帧退树要求，失败时仅恢复该条记录）。
  Future<void> deleteNotification(String id) async {
    final generation = _loadGeneration;
    final previousIndex = state.items.indexWhere((item) => item.id == id);
    final notification = previousIndex >= 0 ? state.items[previousIndex] : null;
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.id != id) item,
      ],
      total: (state.total - 1).clamp(0, state.total),
      allTotal: (state.allTotal - 1).clamp(0, state.allTotal),
    );
    if (notification != null && !notification.read) {
      final currentUnread = ref.read(unreadCountProvider);
      ref
          .read(unreadCountProvider.notifier)
          .set((currentUnread - 1).clamp(0, currentUnread));
    }
    try {
      await _api.deleteNotification(id);
    } on Object {
      if (ref.mounted &&
          generation == _loadGeneration &&
          notification != null) {
        // 仅回插失败条目，不整体回退为旧快照，避免覆盖并发已成功删除的其它通知。
        if (!state.items.any((item) => item.id == id)) {
          final restored = List.of(state.items);
          final insertAt = previousIndex.clamp(0, restored.length);
          restored.insert(insertAt, notification);
          state = state.copyWith(
            items: restored,
            total: state.total + 1,
            allTotal: state.allTotal + 1,
          );
        }
        if (!notification.read) {
          final currentUnread = ref.read(unreadCountProvider);
          ref.read(unreadCountProvider.notifier).set(currentUnread + 1);
        }
      }
      rethrow;
    }
  }

  /// 清空当前账户的全部通知。
  Future<void> clearAll() async {
    final generation = _loadGeneration;
    await _api.clearAll();
    if (!ref.mounted || generation != _loadGeneration) {
      return;
    }
    state = NotificationState(filter: state.filter);
    ref.read(unreadCountProvider.notifier).set(0);
  }
}
