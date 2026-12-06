import 'dart:async';
import 'dart:math';

import 'package:bakhli/features/social/c/chat/sync/chat_telemetry.dart';
import 'package:bakhli/services/hub_connection_shared.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_sync_bus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:signalr_netcore/signalr_client.dart';

class _Sink implements ChatTelemetrySink {
  @override
  Future<void> send(List<Map<String, dynamic>> events) async {}
}

class FakeConn implements HubConnection {
  FakeConn(this.onStart);

  final Future<void> Function(FakeConn c) onStart;
  HubConnectionState _s = HubConnectionState.Disconnected;
  int starts = 0;
  int stops = 0;
  final handlers = <String, List<MethodInvocationFunc>>{};
  ClosedCallback? closed;
  bool invokeSilent = false;
  bool stopSilent = false;

  @override
  HubConnectionState? get state => _s;

  @override
  Future<void> start() async {
    starts++;
    _s = HubConnectionState.Connecting;
    try {
      await onStart(this);
      _s = HubConnectionState.Connected;
    } catch (_) {
      _s = HubConnectionState.Disconnected;
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    stops++;
    if (stopSilent) await Completer<void>().future;
    _s = HubConnectionState.Disconnected;
  }

  @override
  Future<Object?> invoke(String methodName, {List<Object>? args}) => invokeSilent ? Completer<Object?>().future : Future.value(null);

  @override
  void onclose(ClosedCallback callback) => closed = callback;

  @override
  void onreconnecting(ReconnectingCallback callback) {}

  @override
  void onreconnected(ReconnectedCallback callback) {}

  @override
  void on(String methodName, MethodInvocationFunc newMethod) => handlers.putIfAbsent(methodName, () => []).add(newMethod);

  @override
  void off(String methodName, {MethodInvocationFunc? method}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTimer implements Timer {
  _FakeTimer(this.delay, this.run);
  final Duration delay;
  final void Function() run;
  bool cancelled = false;
  bool fired = false;

  @override
  void cancel() => cancelled = true;
  @override
  bool get isActive => !cancelled && !fired;
  @override
  int get tick => 0;
}

class _Rig {
  final timers = <_FakeTimer>[];
  final net = StreamController<bool>.broadcast(sync: true);
  final conns = <FakeConn>[];
  final connected = <int>[];
  int expired = 0;
  late final HubLink link;

  _Rig(Future<void> Function(FakeConn c, int index) onStart, {bool Function()? canConnect, bool foreground = true, DateTime Function()? clock, Duration Function()? monotonic}) {
    link = HubLink(
      factory: () {
        final i = conns.length;
        final c = FakeConn((c) => onStart(c, i));
        conns.add(c);
        return c;
      },
      canConnect: canConnect ?? () => true,
      policy: HubReconnectPolicy(random: _Fixed(), isForeground: () => foreground),
      timer: (d, f) {
        final t = _FakeTimer(d, f);
        timers.add(t);
        return t;
      },
      onlineChanges: net.stream,
      onSessionExpired: () async => expired++,
      visibleRoomOpen: () => false,
      clock: clock,
      monotonic: monotonic,
      telemetry: ChatTelemetry(sink: _Sink()),
    );
    link.addConnectedListener(() => connected.add(link.generation));
  }

  _FakeTimer get lastRetry => timers.lastWhere((t) => !t.cancelled && !t.fired);

  Future<void> fire(_FakeTimer t) async {
    t.fired = true;
    t.run();
    await pump();
  }

  Future<void> pump() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }
}

class _Fixed implements Random {
  @override
  int nextInt(int max) => max - 1;
  @override
  double nextDouble() => 0.5;
  @override
  bool nextBool() => false;
}

void main() {
  test('first start throws, a retry is scheduled in under 1.1 s and then succeeds', () async {
    final rig = _Rig((c, i) async {
      if (i == 0) throw Exception('network');
    });
    await rig.link.connect();
    expect(rig.link.stateRx.value, HubLinkState.reconnecting);
    expect(rig.connected, isEmpty);
    expect(rig.lastRetry.delay.inMilliseconds, lessThanOrEqualTo(1100));
    await rig.fire(rig.lastRetry);
    expect(rig.conns.length, 2);
    expect(rig.link.stateRx.value, HubLinkState.connected);
    expect(rig.connected.length, 1);
    expect(rig.link.lastConnectedAt, isNotNull);
  });

  test('onclose schedules a new start', () async {
    final rig = _Rig((c, i) async {});
    await rig.link.connect();
    rig.conns[0].closed!(error: Exception('x'));
    expect(rig.link.stateRx.value, HubLinkState.reconnecting);
    await rig.fire(rig.lastRetry);
    expect(rig.conns.length, 2);
    expect(rig.link.stateRx.value, HubLinkState.connected);
  });

  test('network regained triggers an immediate attempt without waiting for the timer', () async {
    final rig = _Rig((c, i) async {
      if (i == 0) throw Exception('network');
    });
    await rig.link.connect();
    rig.net.add(false);
    expect(rig.link.stateRx.value, HubLinkState.offline);
    rig.net.add(true);
    expect(rig.conns.length, 1, reason: 'online events are debounced');
    await rig.fire(rig.lastRetry);
    expect(rig.conns.length, 2);
    expect(rig.link.stateRx.value, HubLinkState.connected);
  });

  test('after 3 failures the wide spread is kept', () async {
    final rig = _Rig((c, i) async => throw Exception('down'));
    await rig.link.connect();
    for (var k = 0; k < 3; k++) {
      await rig.fire(rig.lastRetry);
    }
    expect(rig.lastRetry.delay.inMilliseconds, greaterThanOrEqualTo(10000));
  });

  test('a DmResync restart hint widens the first delay', () async {
    final rig = _Rig((c, i) async {});
    await rig.link.connect();
    for (final h in rig.conns[0].handlers['DmResync']!) {
      h([
        {'reason': 'restart', 'retryAfterMs': 5000}
      ]);
    }
    rig.conns[0].closed!(error: Exception('x'));
    expect(rig.lastRetry.delay.inMilliseconds, greaterThanOrEqualTo(5100));
  });

  test('probeAlive is false on a silent socket and restartNow rebuilds without jitter', () async {
    final rig = _Rig((c, i) async {});
    await rig.link.connect();
    expect(await rig.link.probeAlive(timeout: const Duration(milliseconds: 20)), isTrue);
    rig.conns[0].invokeSilent = true;
    expect(await rig.link.probeAlive(timeout: const Duration(milliseconds: 20)), isFalse);
    final before = rig.timers.length;
    await rig.link.restartNow();
    expect(rig.conns.length, 2);
    expect(rig.conns[0].stops, greaterThan(0));
    expect(rig.timers.length - before, 1, reason: 'only the list revalidate timer, no retry wait before the rebuild');
    expect(rig.link.stateRx.value, HubLinkState.connected);
  });

  test('a stale attempt after logout never runs connected listeners', () async {
    final gate = Completer<void>();
    final rig = _Rig((c, i) => gate.future);
    final f = rig.link.connect();
    await rig.pump();
    await rig.link.disconnect();
    gate.complete();
    await f;
    await rig.pump();
    expect(rig.connected, isEmpty);
    expect(rig.link.stateRx.value, HubLinkState.offline);
  });

  test('two handshake 401s in a row force one logout and stop retrying', () async {
    final rig = _Rig((c, i) async => throw Exception('HTTP status code: 401'));
    await rig.link.connect();
    expect(rig.expired, 0);
    await rig.fire(rig.lastRetry);
    expect(rig.expired, 1);
    expect(rig.timers.where((t) => t.isActive), isEmpty);
  });

  test('a 401 on the reconnect after a drop of a connected socket forces logout', () async {
    final rig = _Rig((c, i) async {
      if (i > 0) throw Exception('HTTP status code: 401');
    });
    await rig.link.connect();
    rig.conns[0].closed!(error: Exception('drop'));
    await rig.fire(rig.lastRetry);
    expect(rig.expired, 0);
    await rig.fire(rig.lastRetry);
    expect(rig.expired, 1);
  });

  test('a first start that succeeds late schedules the revalidate', () async {
    final rig = _Rig((c, i) async {
      if (i == 0) throw Exception('network');
    });
    var revalidated = 0;
    rig.link.addRevalidateListener(() => revalidated++);
    await rig.link.connect();
    final before = rig.timers.length;
    await rig.fire(rig.lastRetry);
    expect(rig.timers.length, greaterThan(before));
    await rig.fire(rig.lastRetry);
    expect(revalidated, 1);
  });

  test('a half-dead old socket whose stop never returns does not block the rebuild', () async {
    final rig = _Rig((c, i) async {});
    await rig.link.connect();
    rig.conns[0].stopSilent = true;
    await rig.link.restartNow().timeout(const Duration(seconds: 5));
    expect(rig.conns.length, 2);
    expect(rig.link.stateRx.value, HubLinkState.connected);
  });

  test('a non-401 failure resets the 401 counter', () async {
    final errors = ['401', 'timeout', '401'];
    final rig = _Rig((c, i) async => throw Exception(errors[i]));
    await rig.link.connect();
    await rig.fire(rig.lastRetry);
    await rig.fire(rig.lastRetry);
    expect(rig.expired, 0);
  });

  test('a reconnect after a drop and a returning network each fire a chat sync signal', () async {
    final bus = ChatSyncBus.instance;
    final seen = <ChatSyncReason>[];
    final sub = bus.stream.listen((e) => seen.add(e.reason));
    final rig = _Rig((c, i) async {});
    await rig.link.connect();
    expect(seen, isEmpty);
    rig.conns[0].closed!(error: Exception('x'));
    await rig.fire(rig.lastRetry);
    expect(seen, contains(ChatSyncReason.reconnect));
    rig.net.add(true);
    await rig.fire(rig.lastRetry);
    expect(seen, contains(ChatSyncReason.connectivity));
    await sub.cancel();
  });

  test('a socket that dies young three times waits 30 s or more before the next try', () async {
    var t = DateTime.utc(2026, 12, 6, 10);
    final rig = _Rig((c, i) async {}, clock: () => t);
    await rig.link.connect();
    for (var k = 0; k < 2; k++) {
      t = t.add(const Duration(seconds: 2));
      rig.conns[k].closed!(error: Exception('evicted'));
      expect(rig.lastRetry.delay.inMilliseconds, lessThan(HubLink.slowRetryMinMs));
      await rig.fire(rig.lastRetry);
    }
    t = t.add(const Duration(seconds: 2));
    rig.conns[2].closed!(error: Exception('evicted'));
    expect(rig.lastRetry.delay.inMilliseconds, greaterThanOrEqualTo(HubLink.slowRetryMinMs));
    await rig.fire(rig.lastRetry);
    t = t.add(const Duration(minutes: 5));
    rig.conns[3].closed!(error: Exception('plain drop'));
    expect(rig.lastRetry.delay.inMilliseconds, lessThan(HubLink.slowRetryMinMs));
  });

  test('young closes while offline are not counted', () async {
    var t = DateTime.utc(2026, 12, 6, 10);
    final rig = _Rig((c, i) async {}, clock: () => t);
    await rig.link.connect();
    rig.net.add(false);
    for (var k = 0; k < 3; k++) {
      t = t.add(const Duration(seconds: 2));
      rig.conns[k].closed!(error: Exception('offline'));
      await rig.fire(rig.lastRetry);
    }
    rig.net.add(true);
    final debounce = rig.timers.lastWhere((x) => x.delay == HubLink.netDebounce && !x.cancelled);
    await rig.fire(debounce);
    t = t.add(const Duration(seconds: 2));
    rig.conns.last.closed!(error: Exception('real drop'));
    expect(rig.lastRetry.delay.inMilliseconds, lessThan(HubLink.slowRetryMinMs));
  });

  test('a restart within 10 s of an eviction waits, later restarts go at once', () async {
    var t = DateTime.utc(2026, 12, 6, 10);
    final rig = _Rig((c, i) async {}, clock: () => t, monotonic: () => t.difference(DateTime.utc(2026, 12, 6, 10)));
    await rig.link.connect();
    rig.conns[0].handlers[HubLink.evictedEvent]!.first([]);
    rig.conns[0].closed!(error: Exception('aborted'));
    final slow = rig.lastRetry;
    t = t.add(const Duration(seconds: 3));
    await rig.link.restartNow();
    expect(rig.conns.length, 1);
    expect(slow.cancelled, isFalse);
    t = t.add(const Duration(seconds: 8));
    await rig.link.restartNow();
    expect(rig.conns.length, 2);
  });

  test('S2: a wall clock moved backwards does not stretch the eviction wait', () async {
    var wall = DateTime.utc(2026, 12, 6, 10);
    var mono = Duration.zero;
    final rig = _Rig((c, i) async {}, clock: () => wall, monotonic: () => mono);
    await rig.link.connect();
    rig.conns[0].handlers[HubLink.evictedEvent]!.first([]);
    rig.conns[0].closed!(error: Exception('aborted'));
    wall = wall.subtract(const Duration(hours: 3));
    mono += const Duration(seconds: 11);
    await rig.link.restartNow();
    expect(rig.conns.length, 2);
  });

  test('S2: offline then online inside the eviction floor reconnects at the remaining floor, not after 30 s', () async {
    var mono = Duration.zero;
    final rig = _Rig((c, i) async {}, monotonic: () => mono);
    await rig.link.connect();
    rig.conns[0].handlers[HubLink.evictedEvent]!.first([]);
    rig.conns[0].closed!(error: Exception('aborted'));
    mono += const Duration(seconds: 2);
    rig.net.add(false);
    expect(rig.lastRetry.delay, HubLink.offlineRetry);
    final offline = rig.lastRetry;
    mono += const Duration(seconds: 2);
    rig.net.add(true);
    await rig.link.restartNow();
    expect(offline.cancelled, isTrue);
    expect(rig.lastRetry.delay, const Duration(seconds: 6));
  });

  test('a ConnectionEvicted event makes the next retry slow at once', () async {
    final rig = _Rig((c, i) async {});
    await rig.link.connect();
    rig.conns[0].handlers[HubLink.evictedEvent]!.first([]);
    rig.conns[0].closed!(error: Exception('aborted'));
    expect(rig.lastRetry.delay.inMilliseconds, greaterThanOrEqualTo(HubLink.slowRetryMinMs));
  });

  test('online flaps are debounced into one restart and offline keeps a slow retry', () async {
    final rig = _Rig((c, i) async {
      if (i == 0) throw Exception('network');
    });
    await rig.link.connect();
    rig.net.add(false);
    expect(rig.lastRetry.delay, HubLink.offlineRetry);
    rig.net.add(true);
    rig.net.add(false);
    rig.net.add(true);
    final debounces = rig.timers.where((t) => t.delay == HubLink.netDebounce && !t.cancelled).toList();
    expect(debounces.length, 1);
    await rig.fire(debounces.single);
    expect(rig.conns.length, 2);
  });
}
