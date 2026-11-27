import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:omninest/core/realtime/realtime_models.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';
import 'package:omninest/core/log/dev_log.dart';

/// STOMP 传输层连接状态。
enum RealtimeTransportState { disconnected, connecting, connected }

/// 同步协调器依赖的实时传输接口。
abstract interface class RealtimeTransport {
  Stream<RealtimeSyncEvent> get syncEvents;

  Stream<Map<String, dynamic>> get notifications;

  Stream<RealtimeTransportState> get states;

  RealtimeTransportState get state;

  void connect();

  void pause();

  /// 访问令牌已刷新：重置退避并立即重连（仅当仍期望连接时）。
  void notifyAccessTokenRefreshed();

  Future<void> dispose();
}

/// 同步和通知共用的原生 STOMP WebSocket 客户端。
class RealtimeStompClient implements RealtimeTransport {
  RealtimeStompClient({
    required this.url,
    required this.accessTokenResolver,
    this.refreshSession,
    Random? random,
    StompClient Function(StompConfig config)? clientFactory,
  }) : _random = random ?? Random(),
       _clientFactory =
           clientFactory ?? ((config) => StompClient(config: config));

  static const _reconnectDelays = <Duration>[
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 30),
  ];

  /// 握手超时：连接发出 CONNECT 后迟迟收不到 CONNECTED 时必须自行拆链重连，
  /// 否则状态永远停在 connecting，后续 connect() 被短路条件挡回。
  static const _handshakeTimeout = Duration(seconds: 15);

  final String url;

  /// 每次建立连接时实时解析访问令牌；令牌在会话内轮换后重连仍可用。
  final String Function() accessTokenResolver;

  /// 连续重连失败时主动续期：令牌过期造成的握手失败不会触发任何 HTTP 请求，
  /// 只靠退避重连会用同一枚过期令牌无限循环，实时通道永久失联。
  final Future<bool> Function()? refreshSession;
  final Random _random;

  /// STOMP 客户端构造入口，测试用桩替换以复现连接中途断开的竞态。
  final StompClient Function(StompConfig config) _clientFactory;
  final StreamController<RealtimeSyncEvent> _syncEvents =
      StreamController<RealtimeSyncEvent>.broadcast();
  final StreamController<Map<String, dynamic>> _notifications =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<RealtimeTransportState> _states =
      StreamController<RealtimeTransportState>.broadcast();

  StompClient? _client;
  Timer? _reconnectTimer;
  Timer? _connectTimeoutTimer;
  int _reconnectAttempt = 0;
  bool _desired = false;
  bool _disposed = false;
  RealtimeTransportState _state = RealtimeTransportState.disconnected;

  /// 实时同步事件流。
  @override
  Stream<RealtimeSyncEvent> get syncEvents => _syncEvents.stream;

  /// 原始通知 JSON 流。
  @override
  Stream<Map<String, dynamic>> get notifications => _notifications.stream;

  /// STOMP 传输层状态流。
  @override
  Stream<RealtimeTransportState> get states => _states.stream;

  /// 当前传输层状态。
  @override
  RealtimeTransportState get state => _state;

  /// 建立或恢复连接。
  @override
  void connect() {
    if (_disposed) return;
    _desired = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    if (_state == RealtimeTransportState.connected || _client != null) {
      return;
    }
    _open();
  }

  /// 令牌刷新后重置退避并立即重连。
  ///
  /// 过期窗口内的握手失败会迅速退避到 30 秒；新令牌到位后继续等待
  /// 只会让实时通道在本会话内长期失联。
  @override
  void notifyAccessTokenRefreshed() {
    if (_disposed) return;
    _reconnectAttempt = 0;
    if (!_desired) return;
    if (_state == RealtimeTransportState.connected ||
        _state == RealtimeTransportState.connecting) {
      return;
    }
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _open();
  }

  /// 暂停连接且不自动重连。
  @override
  void pause() {
    _desired = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _connectTimeoutTimer?.cancel();
    _connectTimeoutTimer = null;
    final client = _client;
    _client = null;
    _deactivateQuietly(client);
    _setState(RealtimeTransportState.disconnected);
  }

  /// 拆除客户端，容忍「底层 WebSocket 已断开时补发 DISCONNECT 帧」的抛出。
  ///
  /// 库的 `deactivate()` 会先 `dispose()`，连接标记仍在时走 DISCONNECT 帧发送；
  /// 服务端因会话吊销先关链时该帧必然失败并抛状态异常。本地对象此刻已被丢弃，
  /// 异常没有可恢复的语义，逃逸出去只会污染全局错误上报。
  void _deactivateQuietly(StompClient? client) {
    if (client == null) return;
    try {
      client.deactivate();
    } on StompBadStateException catch (error) {
      if (kDebugMode) {
        devLog('实时连接拆除时已断开: $error');
      }
    }
  }

  void _open() {
    if (_disposed || !_desired || _client != null) return;
    _setState(RealtimeTransportState.connecting);
    final accessToken = accessTokenResolver();
    late final StompClient client;
    client = _clientFactory(
      StompConfig(
        url: url,
        onConnect: (frame) => _onConnect(client, frame),
        onDisconnect: (frame) => _onDisconnect(client, frame),
        onStompError: (frame) => _onStompError(client, frame),
        onWebSocketError: (error) => _onWebSocketError(client, error),
        // 反向代理空闲超时、服务端重启或网络切换都会「正常关闭」底层 WebSocket，
        // 走的是 onDone 而不是 onError。不接这个回调时 _client 保持非空、状态停在
        // connected，后续 connect() 被短路，本次会话的推送与通知流永久失效。
        onWebSocketDone: () => _onWebSocketDone(client),
        stompConnectHeaders: {'Authorization': 'Bearer $accessToken'},
        reconnectDelay: const Duration(days: 365),
        heartbeatIncoming: const Duration(seconds: 10),
        heartbeatOutgoing: const Duration(seconds: 10),
      ),
    );
    _client = client;
    _connectTimeoutTimer?.cancel();
    _connectTimeoutTimer = Timer(_handshakeTimeout, () {
      if (_disposed || !identical(_client, client)) return;
      if (_state != RealtimeTransportState.connecting) return;
      _handleConnectionLoss(client, 'STOMP 握手超时');
    });
    client.activate();
  }

  void _onWebSocketDone(StompClient source) {
    _handleConnectionLoss(source, 'WebSocket 连接已关闭');
  }

  void _onConnect(StompClient source, StompFrame frame) {
    if (!identical(_client, source)) return;
    _connectTimeoutTimer?.cancel();
    _connectTimeoutTimer = null;
    if (_disposed || !_desired) {
      pause();
      return;
    }
    _reconnectAttempt = 0;
    _setState(RealtimeTransportState.connected);
    try {
      source.subscribe(
        destination: '/user/queue/sync',
        callback: (f) => _onSyncFrame(source, f),
      );
      source.subscribe(
        destination: '/user/queue/notifications',
        callback: (f) => _onNotificationFrame(source, f),
      );
    } on StompBadStateException {
      // CONNECT 与 SUBSCRIBE 之间底层 WebSocket 已断开时，库在发送帧的位置抛状态异常。
      // 不接住它会逃逸到 zone，并把状态留在 connected、_client 指向已失效连接，
      // 本会话的推送与通知流从此不会再重连。
      _handleConnectionLoss(source, '订阅帧发送时连接已断开');
    }
  }

  void _onSyncFrame(StompClient source, StompFrame frame) {
    if (_disposed || !identical(_client, source)) return;
    final json = _decodeFrame(frame);
    if (json == null) return;
    try {
      _syncEvents.add(RealtimeSyncEvent.fromJson(json));
    } on FormatException catch (error) {
      if (kDebugMode) {
        devLog('实时同步事件格式无效: $error');
      }
    }
  }

  void _onNotificationFrame(StompClient source, StompFrame frame) {
    if (_disposed || !identical(_client, source)) return;
    final json = _decodeFrame(frame);
    if (json != null) {
      _notifications.add(json);
    }
  }

  Map<String, dynamic>? _decodeFrame(StompFrame frame) {
    final body = frame.body;
    if (body == null || body.isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } on FormatException catch (error) {
      if (kDebugMode) {
        devLog('实时消息 JSON 无效: $error');
      }
      return null;
    }
  }

  void _onDisconnect(StompClient source, StompFrame frame) {
    _handleConnectionLoss(source, 'STOMP 连接断开');
  }

  void _onStompError(StompClient source, StompFrame frame) {
    _handleConnectionLoss(source, 'STOMP 协议错误');
  }

  void _onWebSocketError(StompClient source, dynamic error) {
    _handleConnectionLoss(source, 'WebSocket 连接失败');
  }

  void _handleConnectionLoss(StompClient source, String message) {
    // 旧客户端在 deactivate() 后仍可能异步触发断连/错误回调：必须核对引用同一性，
    // 防止旧连接迟到的回调把刚建连的新连接拆毁。
    if (_disposed || !identical(_client, source)) return;
    _connectTimeoutTimer?.cancel();
    _connectTimeoutTimer = null;
    final client = _client;
    _client = null;
    _deactivateQuietly(client);
    _setState(RealtimeTransportState.disconnected);
    if (kDebugMode) {
      devLog(message);
    }
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (!_desired || _disposed || _reconnectTimer?.isActive == true) return;
    final index = min(_reconnectAttempt, _reconnectDelays.length - 1);
    final base = _reconnectDelays[index];
    _reconnectAttempt++;
    final jitter = Duration(
      milliseconds: _random.nextInt(max(1, base.inMilliseconds ~/ 5)),
    );
    _reconnectTimer = Timer(base + jitter, () async {
      _reconnectTimer = null;
      if (_reconnectAttempt >= 2 &&
          refreshSession != null &&
          _desired &&
          _client == null) {
        try {
          await refreshSession!();
        } on Object {
          // 续期失败继续用当前令牌重连，由下一轮退避再试。
        }
      }
      if (_disposed || !_desired || _client != null) {
        return;
      }
      _open();
    });
  }

  void _setState(RealtimeTransportState value) {
    if (_state == value) return;
    _state = value;
    if (!_states.isClosed) {
      _states.add(value);
    }
  }

  /// 永久释放连接和消息流。
  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    pause();
    await Future.wait([
      _syncEvents.close(),
      _notifications.close(),
      _states.close(),
    ]);
  }
}
