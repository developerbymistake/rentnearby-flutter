import 'dart:async';

import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_sync_bus.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_telemetry.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter_test/flutter_test.dart';

class _Port implements DmHubPort {
  @override
  bool connected = true;
  final Map<String, void Function(List<Object?>?)> handlers = {};
  final List<List<Object>> reads = [];
  Object? Function(List<Object>) onRead = (_) => null;
  bool failRead = false;
  Completer<void>? gate;

  @override
  void on(String event, void Function(List<Object?>?) handler) => handlers[event] = handler;

  @override
  void off(String event) => handlers.remove(event);

  @override
  Future<Object?> invoke(String method, List<Object> args) async {
    if (method == 'DmRead') {
      reads.add(args);
      if (gate != null) await gate!.future;
      if (failRead) throw StateError('down');
      return onRead(args);
    }
    return null;
  }
}

class _Sink implements ChatTelemetrySink {
  final List<Map<String, dynamic>> sent = [];

  @override
  Future<void> send(List<Map<String, dynamic>> events) async => sent.addAll(events);
}

const _unread = ChatUnread(people: 1, trips: 0, requests: 0, total: 1);

Future<void> _wait([int ms = 60]) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late ChatSyncBus bus;
  late _Sink sink;
  late _Port port;
  late List<Map<String, dynamic>> restCalls;
  late BuddyResult<ChatUnread> restResult;
  late DmHubBridge bridge;

  setUp(() {
    bus = ChatSyncBus();
    sink = _Sink();
    ChatTelemetry.instance = ChatTelemetry(sink: sink, minGap: Duration.zero);
    port = _Port();
    restCalls = [];
    restResult = const BuddyOk(_unread);
    bridge = DmHubBridge.forTest(
      bus: bus,
      restRead: (r, s) async {
        restCalls.add({'r': r, 's': s});
        return restResult;
      },
    );
  });

  tearDown(() => bridge.reset());

  test('a pending read survives re-attach and is sent on the new connection', () async {
    bridge.attachPort(_Port()..connected = false);
    bridge.read('r1', 5);
    bridge.attachPort(port);
    await _wait();
    expect(port.reads, [
      ['r1', 5],
    ]);
    expect(bridge.pendingReads, isEmpty);
  });

  test('a failed hub read is kept and retried on reconnect', () async {
    port.failRead = true;
    bridge.attachPort(port);
    bridge.read('r1', 7);
    await _wait();
    expect(bridge.pendingReads, {'r1': 7});
    port.failRead = false;
    bus.fire(ChatSyncReason.reconnect);
    await _wait();
    expect(port.reads.last, ['r1', 7]);
    expect(bridge.pendingReads, isEmpty);
  });

  test('a throttled result is retried after retryAfterMs', () async {
    var calls = 0;
    port.onRead = (_) => ++calls == 1 ? {'ok': false, 'throttled': true, 'retryAfterMs': 500} : {'ok': true, 'seq': 3};
    bridge.attachPort(port);
    bridge.read('r1', 3);
    await _wait();
    expect(port.reads.length, 1);
    expect(bridge.pendingReads, {'r1': 3});
    await _wait(650);
    expect(port.reads.length, 2);
    expect(bridge.pendingReads, isEmpty);
  });

  test('an old server answering null counts as acked', () async {
    bridge.attachPort(port);
    bridge.read('r1', 2);
    await _wait();
    expect(bridge.pendingReads, isEmpty);
  });

  test('a newer seq queued during a send is not lost', () async {
    bridge.attachPort(port);
    bridge.read('r1', 2);
    await _wait();
    bridge.read('r1', 4);
    await _wait();
    expect(port.reads.map((e) => e[1]), [2, 4]);
  });

  test('REST fallback when the hub is not connected; keeps entry on failure', () async {
    port.connected = false;
    bridge.attachPort(port);
    final events = <DmEvent>[];
    bridge.events.listen(events.add);
    restResult = BuddyFailed<ChatUnread>(message: 'x');
    bridge.read('r1', 4);
    await _wait();
    expect(restCalls, [
      {'r': 'r1', 's': 4},
    ]);
    expect(bridge.pendingReads, {'r1': 4});
    restResult = const BuddyOk(_unread);
    bus.fire(ChatSyncReason.resume);
    await _wait();
    expect(bridge.pendingReads, isEmpty);
    expect(events.whereType<DmUnreadEvent>().length, 1);
  });

  test('a malformed DmMessage logs parse_fail and fires a room sync', () async {
    bridge.attachPort(port);
    final fired = <ChatSyncEvent>[];
    bus.stream.listen(fired.add);
    port.handlers['DmMessage']!([
      {'roomId': 'r9', 'message': 'not a map'},
    ]);
    await ChatTelemetry.instance.flush(force: true);
    expect(sink.sent.where((e) => e['name'] == 'parse_fail').length, 1);
    expect(fired.single.reason, ChatSyncReason.manual);
    expect(fired.single.roomId, 'r9');
  });

  test('DmRoomChanged without lock parses as null lock', () async {
    bridge.attachPort(port);
    final events = <DmEvent>[];
    bridge.events.listen(events.add);
    port.handlers['DmRoomChanged']!([
      {'roomId': 'r1', 'status': 'Active'},
    ]);
    await _wait(1);
    expect((events.single as DmRoomChangedEvent).lock, isNull);
  });

  test('new server events parse', () async {
    bridge.attachPort(port);
    final events = <DmEvent>[];
    bridge.events.listen(events.add);
    port.handlers['DmSelfRead']!([
      {'roomId': 'r1', 'seq': 4, 'unread': 2},
    ]);
    port.handlers['DmRoomRefresh']!([
      {'roomId': 'r1', 'tripId': 't1'},
    ]);
    port.handlers['DmResync']!([
      {'reason': 'overflow', 'retryAfterMs': 900},
    ]);
    await _wait(1);
    final s = events[0] as DmSelfReadEvent;
    expect([s.roomId, s.seq, s.unread], ['r1', 4, 2]);
    expect((events[1] as DmRoomRefreshEvent).tripId, 't1');
    final r = events[2] as DmResyncEvent;
    expect([r.reason, r.retryAfterMs], ['overflow', 900]);
  });

  test('reset (logout) drops pending reads', () async {
    port.connected = false;
    bridge.attachPort(port);
    restResult = BuddyFailed<ChatUnread>(message: 'x');
    bridge.read('r1', 1);
    bridge.reset();
    expect(bridge.pendingReads, isEmpty);
  });

  test('REST 429 keeps the entry past the refusal cap', () async {
    port.connected = false;
    bridge.attachPort(port);
    restResult = BuddyRefused<ChatUnread>(type: 'RateLimited', statusCode: 429, retryAfterSeconds: 1);
    bridge.read('r1', 3);
    for (var i = 0; i < DmHubBridge.maxRefusedReads + 3; i++) {
      await bridge.flushReads();
    }
    expect(restCalls.length, DmHubBridge.maxRefusedReads + 3);
    expect(bridge.pendingReads, {'r1': 3});
  });

  test('REST 401 keeps the entry, REST 403 is dropped after the cap', () async {
    port.connected = false;
    bridge.attachPort(port);
    restResult = BuddyRefused<ChatUnread>(type: 'Unauthorized', statusCode: 401);
    bridge.read('r1', 3);
    for (var i = 0; i < DmHubBridge.maxRefusedReads + 2; i++) {
      await bridge.flushReads();
    }
    expect(bridge.pendingReads, {'r1': 3});
    restResult = BuddyRefused<ChatUnread>(type: 'Forbidden', statusCode: 403);
    for (var i = 0; i < DmHubBridge.maxRefusedReads; i++) {
      await bridge.flushReads();
    }
    expect(bridge.pendingReads, isEmpty);
  });

  test('reset during an in-flight flush never sends the remaining rooms', () async {
    port.gate = Completer<void>();
    bridge.attachPort(port);
    bridge.read('r1', 1);
    bridge.read('r2', 1);
    final flush = bridge.flushReads();
    await _wait(1);
    bridge.reset();
    port.gate!.complete();
    await flush;
    await _wait();
    expect(port.reads.map((e) => e[0]), ['r1']);
    expect(restCalls, isEmpty);
  });
}
