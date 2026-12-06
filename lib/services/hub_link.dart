import 'dart:async';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:get/get.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../config/app_constants.dart';
import '../features/social/c/chat/open_room_tracker.dart';
import '../features/social/c/chat/sync/chat_sync_bus.dart';
import '../features/social/c/chat/sync/chat_telemetry.dart';
import 'hub_connection_shared.dart';
import 'hub_session_manager.dart';
import 'storage_service.dart';

typedef HubConnectionFactory = HubConnection Function();
typedef HubTimerFactory = Timer Function(Duration delay, void Function() run);

/// connected = live; reconnecting = being rebuilt; offline = no network, signed out or stopped.
enum HubLinkState { connected, reconnecting, offline }

/// The ONE `HubConnection` of the app (`/hubs/chat`, WebSockets only, no negotiate; R-M2). The chat, notification and
/// banner services are facades over it: they register their events here and keep their public API. A supervisor keeps
/// it live: a failed first start, a close and a network return all schedule a new attempt, and a generation counter
/// drops every result of an attempt that was superseded.
class HubLink with SingleFlightHubConnect {
  HubLink({
    HubConnectionFactory? factory,
    Random? random,
    bool Function()? canConnect,
    HubReconnectPolicy? policy,
    HubTimerFactory? timer,
    Stream<bool>? onlineChanges,
    Future<void> Function()? onSessionExpired,
    bool Function()? visibleRoomOpen,
    DateTime Function()? clock,
    Duration Function()? monotonic,
    ChatTelemetry? telemetry,
  })  : _customFactory = factory,
        _random = random ?? Random(),
        _canConnect = canConnect ?? (() => StorageService.getToken() != null && !isHubSessionLoggingOut),
        _timer = timer ?? Timer.new,
        _onlineChanges = onlineChanges,
        _onSessionExpired = onSessionExpired ?? expireHubSession,
        _visibleRoomOpen = visibleRoomOpen ?? (() => OpenRoomTracker.current != null),
        _clock = clock ?? DateTime.now,
        _telemetry = telemetry {
    _policy = policy ?? HubReconnectPolicy(random: _random);
    if (monotonic != null) {
      _mono = monotonic;
    } else {
      final watch = Stopwatch()..start();
      _mono = () => watch.elapsed;
    }
  }

  static HubLink instance = HubLink();

  static const String path = '/hubs/chat';
  static const String evictedEvent = 'ConnectionEvicted';
  static const String probeMethod = 'LeaveConversation';
  static const String probeArg = 'probe';
  static const int unauthorizedLimit = 2;
  static const Duration oldStopTimeout = Duration(seconds: 1);
  static const Duration netDebounce = Duration(milliseconds: 500);
  static const Duration freshAttempt = Duration(seconds: 2);
  static const Duration offlineRetry = Duration(seconds: 30);
  static const Duration quickCloseWindow = Duration(seconds: 30);
  static const int quickCloseLimit = 3;
  static const Duration evictionFloor = Duration(seconds: 10);
  static const int slowRetryMinMs = 30000;
  static const int slowRetrySpreadMs = 15000;

  final HubConnectionFactory? _customFactory;
  final Random _random;
  final bool Function() _canConnect;
  final HubTimerFactory _timer;
  final Stream<bool>? _onlineChanges;
  final Future<void> Function() _onSessionExpired;
  final bool Function() _visibleRoomOpen;
  final DateTime Function() _clock;
  late final Duration Function() _mono;
  final ChatTelemetry? _telemetry;
  late final HubReconnectPolicy _policy;

  HubConnection? _connection;
  final Map<String, List<MethodInvocationFunc>> _handlers = {};
  final List<void Function(HubConnection c)> _onBuilt = [];
  final List<FutureOr<void> Function()> _onConnected = [];
  final List<void Function()> _onRevalidate = [];
  Timer? _revalidateTimer;
  Timer? _retryTimer;
  StreamSubscription<bool>? _netSub;
  bool _hadSession = false;
  bool _online = true;
  int _generation = 0;
  int _failures = 0;
  int _unauthorized = 0;
  int _hintMs = 0;
  DateTime? _downSince;
  Timer? _netTimer;
  DateTime? _attemptStartedAt;
  int _attemptToken = 0;
  bool _attempting = false;
  DateTime? _connectedAt;
  int _quickCloses = 0;
  bool _slowNext = false;
  Duration? _evictedAt;
  bool _retryIsOffline = false;

  final Rx<HubLinkState> stateRx = HubLinkState.reconnecting.obs;
  DateTime? lastConnectedAt;

  ChatTelemetry get _tm => _telemetry ?? ChatTelemetry.instance;

  HubConnection _build() =>
      (_customFactory ??
          () => HubConnectionBuilder()
              .withUrl(
                '${AppConstants.serverUrl}$path',
                options: HttpConnectionOptions(
                  transport: HttpTransportType.WebSockets,
                  skipNegotiation: true,
                  accessTokenFactory: () async => StorageService.getToken() ?? '',
                ),
              )
              .build())();

  @override
  HubConnection? get currentConnection => _connection;

  HubConnectionState? get state => _connection?.state;

  bool get isConnected => _connection?.state == HubConnectionState.Connected;

  /// True after a second session start (a resume after a drop): listeners refetch what they missed.
  bool get hadSession => _hadSession;

  int get generation => _generation;

  void on(String event, MethodInvocationFunc handler) {
    _handlers.putIfAbsent(event, () => []).add(handler);
    _connection?.on(event, handler);
  }

  /// Removes only [handler]; other facades on the same event keep theirs.
  void off(String event, MethodInvocationFunc handler) {
    final list = _handlers[event];
    if (list == null || !list.remove(handler)) return;
    _connection?.off(event, method: handler);
    if (list.isEmpty) _handlers.remove(event);
  }

  /// Called with every newly built connection (before start), e.g. the DM bridge.
  void addBuiltListener(void Function(HubConnection c) f) {
    if (!_onBuilt.contains(f)) _onBuilt.add(f);
  }

  void removeBuiltListener(void Function(HubConnection c) f) => _onBuilt.remove(f);

  /// Event names with a registered handler (test seam).
  Iterable<String> get debugEvents => _handlers.keys;

  /// Called after the first start and after every reconnect: re-join groups (cheap hub calls, no REST).
  void addConnectedListener(FutureOr<void> Function() f) => _onConnected.add(f);

  void removeConnectedListener(FutureOr<void> Function() f) => _onConnected.remove(f);

  /// Called once per reconnect (at once for the open room, after a random 0-10 s otherwise).
  void addRevalidateListener(void Function() f) => _onRevalidate.add(f);

  void removeRevalidateListener(void Function() f) => _onRevalidate.remove(f);

  int _takeHint() {
    final h = _hintMs;
    _hintMs = 0;
    return h;
  }

  void _onResync(List<Object?>? args) {
    final a = args == null || args.isEmpty ? null : args[0];
    if (a is! Map || a['reason'] != 'restart') return;
    final ms = a['retryAfterMs'];
    if (ms is num && ms > 0) _hintMs = ms.toInt();
  }

  void _setState(HubLinkState s) {
    if (stateRx.value == s) return;
    stateRx.value = s;
    _tm.count(ChatTelemetryNames.hubState, tags: {'state': s.name});
    if (s == HubLinkState.connected) {
      final down = _downSince;
      _downSince = null;
      lastConnectedAt = _clock();
      if (down != null) {
        _tm.timing(ChatTelemetryNames.reconnectMs, _clock().difference(down).inMilliseconds);
        ChatSyncBus.instance.fire(ChatSyncReason.reconnect);
      }
    } else {
      _downSince ??= _clock();
    }
  }

  void _ensureConnectivity() {
    if (_netSub != null) return;
    final stream = _onlineChanges ?? Connectivity().onConnectivityChanged.map((r) => r.any((x) => x != ConnectivityResult.none));
    _netSub = stream.listen(_onNet);
  }

  void _onNet(bool online) {
    _online = online;
    if (!_canConnect()) return;
    _netTimer?.cancel();
    _netTimer = null;
    if (!online) {
      _setState(HubLinkState.offline);
      _scheduleRetry(_generation);
      return;
    }
    _netTimer = _timer(netDebounce, () {
      _netTimer = null;
      if (_online && _canConnect()) unawaited(_onlineSettled());
    });
  }

  Future<void> _onlineSettled() async {
    ChatSyncBus.instance.fire(ChatSyncReason.connectivity);
    if (!isConnected) {
      final started = _attemptStartedAt;
      final fresh = _attempting && started != null && _clock().difference(started) < freshAttempt;
      if (!fresh) await restartNow();
      return;
    }
    if (await probeAlive()) {
      _setState(HubLinkState.connected);
    } else {
      await restartNow();
    }
  }

  bool _stale(int gen, HubConnection c) => gen != _generation || !identical(_connection, c);

  @override
  Future<void> performConnect() async {
    final token = ++_attemptToken;
    _attempting = true;
    _attemptStartedAt = _clock();
    try {
      await _performConnect();
    } finally {
      if (token == _attemptToken) _attempting = false;
    }
  }

  Future<void> _performConnect() async {
    if (!_canConnect()) {
      _setState(HubLinkState.offline);
      return;
    }
    _ensureConnectivity();
    _retryTimer?.cancel();
    _retryTimer = null;
    _slowNext = false;
    final gen = ++_generation;
    _setState(_online ? HubLinkState.reconnecting : HubLinkState.offline);
    final old = _connection;
    _connection = null;
    if (old != null) {
      try {
        await old.stop().timeout(oldStopTimeout);
      } catch (_) {}
    }
    if (gen != _generation) return;
    final c = _build();
    _connection = c;
    for (final e in _handlers.entries) {
      for (final h in e.value) {
        c.on(e.key, h);
      }
    }
    c.on('DmResync', _onResync);
    c.on(evictedEvent, (_) {
      _slowNext = true;
      _evictedAt = _mono();
    });
    for (final f in [..._onBuilt]) {
      f(c);
    }
    c.onreconnecting(({Exception? error}) {
      if (_stale(gen, c)) return;
      _setState(HubLinkState.reconnecting);
    });
    c.onreconnected(({String? connectionId}) async {
      if (_stale(gen, c)) return;
      _connectedAt = _clock();
      _failures = 0;
      _setState(HubLinkState.connected);
      await _runConnected(gen);
      if (_stale(gen, c)) return;
      _scheduleRevalidate();
    });
    c.onclose(({Exception? error}) {
      if (_stale(gen, c)) return;
      _noteClose();
      _failures++;
      _setState(_online ? HubLinkState.reconnecting : HubLinkState.offline);
      _scheduleRetry(gen);
    });
    try {
      await c.start();
      if (_stale(gen, c)) {
        try {
          await c.stop();
        } catch (_) {}
        return;
      }
      final recovered = _failures > 0;
      _connectedAt = _clock();
      _failures = 0;
      _unauthorized = 0;
      _slowNext = false;
      _setState(HubLinkState.connected);
      await _runConnected(gen);
      if (_stale(gen, c)) return;
      if (_hadSession || recovered) _scheduleRevalidate();
      _hadSession = true;
    } catch (e) {
      if (_stale(gen, c)) return;
      if (isHubUnauthorized(e)) {
        _unauthorized++;
        if (_unauthorized >= unauthorizedLimit) {
          _setState(HubLinkState.offline);
          try {
            await _onSessionExpired();
          } catch (_) {}
          return;
        }
      } else {
        _unauthorized = 0;
      }
      _failures++;
      _setState(_online ? HubLinkState.reconnecting : HubLinkState.offline);
      _scheduleRetry(gen);
    }
  }

  /// The server aborts the oldest of more than 5 sockets of one user after sending `ConnectionEvicted {reason}`,
  /// so an evicted device that reconnects in 0.1-1 s evicts another one and the two ping-pong. A socket that dies young
  /// three times in a row is treated the same way: the next retry waits 30-45 s. Closes while offline do not count.
  void _noteClose() {
    final at = _connectedAt;
    _connectedAt = null;
    if (!_online) {
      _quickCloses = 0;
      return;
    }
    if (at != null && _clock().difference(at) < quickCloseWindow) {
      if (++_quickCloses >= quickCloseLimit) _slowNext = true;
    } else {
      _quickCloses = 0;
    }
  }

  void _scheduleRetry(int gen) {
    _retryTimer?.cancel();
    _retryIsOffline = !_online;
    if (!_online) {
      _retryTimer = _timer(offlineRetry, () {
        _retryTimer = null;
        if (gen != _generation || !_canConnect()) return;
        unawaited(reconnectNow());
      });
      return;
    }
    final first = _failures <= 1;
    var ms = _policy.nextDelayMs(max(0, _failures - 1)) + (first ? _takeHint() : 0);
    if (_slowNext) {
      _slowNext = false;
      ms = max(ms, slowRetryMinMs + _random.nextInt(slowRetrySpreadMs + 1));
    }
    _retryTimer = _timer(Duration(milliseconds: ms), () {
      _retryTimer = null;
      if (gen != _generation || !_canConnect()) return;
      unawaited(reconnectNow());
    });
  }

  Future<void> _runConnected(int gen) async {
    for (final f in [..._onConnected]) {
      if (gen != _generation) return;
      try {
        await f();
      } catch (_) {}
    }
  }

  void _scheduleRevalidate() {
    _revalidateTimer?.cancel();
    _revalidateTimer = _timer(HubRevalidateJitter.next(_random, visibleRoomOpen: _visibleRoomOpen()), () {
      _revalidateTimer = null;
      for (final f in [..._onRevalidate]) {
        f();
      }
    });
  }

  Duration _clampFloor(Duration left) => left > evictionFloor ? evictionFloor : left;

  /// Stop and start again at once (no jitter): the socket is suspect or the network just came back.
  Future<void> restartNow() async {
    if (!_canConnect()) return;
    final evicted = _evictedAt;
    if (evicted != null) {
      final left = _clampFloor(evictionFloor - (_mono() - evicted));
      if (left > Duration.zero) {
        if (_retryTimer == null || _retryIsOffline) {
          _retryTimer?.cancel();
          _retryIsOffline = false;
          final gen = _generation;
          _retryTimer = _timer(left, () {
            _retryTimer = null;
            if (gen != _generation || !_canConnect()) return;
            unawaited(reconnectNow());
          });
        }
        return;
      }
    }
    _slowNext = false;
    _retryTimer?.cancel();
    _retryTimer = null;
    await reconnectNow();
  }

  /// True only if the hub answers a cheap call within [timeout]; a half-dead socket answers nothing.
  Future<bool> probeAlive({Duration timeout = const Duration(seconds: 5)}) async {
    final c = _connection;
    if (c == null || c.state != HubConnectionState.Connected) return false;
    try {
      await c.invoke(probeMethod, args: [probeArg]).timeout(timeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Object?> invoke(String method, [List<Object>? args]) async {
    final c = _connection;
    if (c == null || c.state != HubConnectionState.Connected) return null;
    try {
      return await c.invoke(method, args: args);
    } catch (_) {
      return null;
    }
  }

  /// Like [invoke] but rethrows, so the caller can retry and report a failure.
  Future<Object?> invokeOrThrow(String method, [List<Object>? args]) async {
    final c = _connection;
    if (c == null || c.state != HubConnectionState.Connected) throw StateError('hub not connected');
    return c.invoke(method, args: args);
  }

  /// Logout / forced 401 only; the handler registry stays so the next session re-attaches it.
  Future<void> disconnect() async {
    _generation++;
    _revalidateTimer?.cancel();
    _revalidateTimer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    _netTimer?.cancel();
    _netTimer = null;
    final sub = _netSub;
    _netSub = null;
    unawaited(sub?.cancel());
    final c = _connection;
    _connection = null;
    resetConnecting();
    _hadSession = false;
    _failures = 0;
    _unauthorized = 0;
    _hintMs = 0;
    _connectedAt = null;
    _quickCloses = 0;
    _slowNext = false;
    _evictedAt = null;
    _setState(HubLinkState.offline);
    if (c == null) return;
    try {
      for (final e in _handlers.keys) {
        c.off(e);
      }
      await c.stop();
    } catch (_) {}
  }
}
