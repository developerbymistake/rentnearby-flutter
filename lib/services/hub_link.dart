import 'dart:async';
import 'dart:math';

import 'package:signalr_netcore/signalr_client.dart';

import '../config/app_constants.dart';
import 'hub_connection_shared.dart';
import 'hub_session_manager.dart';
import 'storage_service.dart';

typedef HubConnectionFactory = HubConnection Function();

/// The ONE `HubConnection` of the app (`/hubs/chat`, WebSockets only, no negotiate; R-M2). The chat, notification and
/// banner services are facades over it: they register their events here and keep their public API.
class HubLink with SingleFlightHubConnect {
  HubLink({HubConnectionFactory? factory, Random? random, bool Function()? canConnect})
      : _factory = factory ?? _defaultFactory,
        _random = random ?? Random(),
        _canConnect = canConnect ?? (() => StorageService.getToken() != null && !isHubSessionLoggingOut);

  static HubLink instance = HubLink();

  static const String path = '/hubs/chat';

  final HubConnectionFactory _factory;
  final Random _random;
  final bool Function() _canConnect;

  HubConnection? _connection;
  final Map<String, List<MethodInvocationFunc>> _handlers = {};
  final List<void Function(HubConnection c)> _onBuilt = [];
  final List<FutureOr<void> Function()> _onConnected = [];
  final List<void Function()> _onRevalidate = [];
  Timer? _revalidateTimer;
  bool _hadSession = false;

  static HubConnection _defaultFactory() => HubConnectionBuilder()
      .withUrl(
        '${AppConstants.serverUrl}$path',
        options: HttpConnectionOptions(
          transport: HttpTransportType.WebSockets,
          skipNegotiation: true,
          accessTokenFactory: () async => StorageService.getToken() ?? '',
        ),
      )
      .withAutomaticReconnect(reconnectPolicy: const HubReconnectPolicy())
      .build();

  @override
  HubConnection? get currentConnection => _connection;

  HubConnectionState? get state => _connection?.state;

  bool get isConnected => _connection?.state == HubConnectionState.Connected;

  /// True after a second session start (a resume after a drop): listeners refetch what they missed.
  bool get hadSession => _hadSession;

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

  /// Called once per reconnect after a random 0-10 s; only the visible screen refetches from here.
  void addRevalidateListener(void Function() f) => _onRevalidate.add(f);

  void removeRevalidateListener(void Function() f) => _onRevalidate.remove(f);

  @override
  Future<void> performConnect() async {
    if (!_canConnect()) return;
    final old = _connection;
    if (old != null) {
      try {
        await old.stop();
      } catch (_) {}
    }
    final c = _factory();
    _connection = c;
    for (final e in _handlers.entries) {
      for (final h in e.value) {
        c.on(e.key, h);
      }
    }
    for (final f in [..._onBuilt]) {
      f(c);
    }
    c.onreconnected(({String? connectionId}) async {
      await _runConnected();
      _scheduleRevalidate();
    });
    try {
      await c.start();
      await _runConnected();
      if (_hadSession) _scheduleRevalidate();
      _hadSession = true;
    } catch (_) {
      if (identical(_connection, c)) _connection = null;
    }
  }

  Future<void> _runConnected() async {
    for (final f in [..._onConnected]) {
      try {
        await f();
      } catch (_) {}
    }
  }

  void _scheduleRevalidate() {
    _revalidateTimer?.cancel();
    _revalidateTimer = Timer(HubRevalidateJitter.next(_random), () {
      _revalidateTimer = null;
      for (final f in [..._onRevalidate]) {
        f();
      }
    });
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

  /// Logout / forced 401 only; the handler registry stays so the next session re-attaches it.
  Future<void> disconnect() async {
    _revalidateTimer?.cancel();
    _revalidateTimer = null;
    final c = _connection;
    _connection = null;
    resetConnecting();
    _hadSession = false;
    if (c == null) return;
    try {
      for (final e in _handlers.keys) {
        c.off(e);
      }
      await c.stop();
    } catch (_) {}
  }
}
