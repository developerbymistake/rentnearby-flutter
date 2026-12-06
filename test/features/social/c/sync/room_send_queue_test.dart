import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/social/c/chat/data/social_chat_api.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_sync_bus.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_telemetry.dart';
import 'package:bakhli/features/social/c/chat/sync/outbox_store.dart';
import 'package:bakhli/features/social/c/chat/sync/room_send_queue.dart';

import '../chat_fakes.dart';

class _Sink implements ChatTelemetrySink {
  @override
  Future<void> send(List<Map<String, dynamic>> events) async {}
}

class _Transport implements DmTransport {
  Future<Map<String, dynamic>?> Function(String cid) onSend = (_) async => null;
  final List<String> log = [];
  int running = 0, maxRunning = 0;

  @override
  Stream<DmEvent> get events => const Stream.empty();

  @override
  Future<Map<String, dynamic>?> send(String roomId, String cid, String text) async {
    log.add('hub:$cid');
    return onSend(cid);
  }

  @override
  void read(String roomId, int seq) {}
}

class _Api extends SocialChatApi {
  Future<BuddyResult<ChatMessageModel>> Function(String cid) onSend = (_) async => const BuddyOffline();
  final List<String> log = [];
  final Set<String> active = {};
  bool overlapped = false;

  @override
  Future<BuddyResult<ChatMessageModel>> send(String roomId, {required String clientMessageId, required String text}) async {
    log.add('rest:$clientMessageId');
    if (!active.add(clientMessageId)) overlapped = true;
    try {
      return await onSend(clientMessageId);
    } finally {
      active.remove(clientMessageId);
    }
  }
}

class _GatedBox extends MemoryOutingBox {
  final gate = Completer<void>();

  @override
  Future<void> write(String key, Object? value) async {
    await gate.future;
    data[key] = value;
  }
}

ChatMessageModel _msg(String cid, int seq) => ChatMessageModel.fromJson(messageJson(seq, sender: myId, cid: cid));

BuddyResult<ChatMessageModel> _ok(String cid, int seq) => BuddyOk(_msg(cid, seq));

Future<void> _until(bool Function() cond) async {
  for (var i = 0; i < 200 && !cond(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(cond(), isTrue, reason: 'condition not reached');
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 60));

void main() {
  late _Transport hub;
  late _Api api;
  late OutboxStore outbox;
  late ChatSyncBus bus;
  late DateTime now;
  late String? user;
  late List<String> acked, failed, refused;
  late List<RoomSendQueue> made;

  setUp(() {
    hub = _Transport();
    api = _Api();
    now = DateTime.utc(2026, 12, 6, 10);
    user = 'u1';
    outbox = OutboxStore(box: MemoryOutingBox(), currentUser: () => user, clock: () => now);
    bus = ChatSyncBus();
    acked = [];
    failed = [];
    refused = [];
    made = [];
  });

  tearDown(() {
    for (final q in made) {
      q.dispose();
    }
    bus.dispose();
  });

  RoomSendQueue queue({Duration budget = const Duration(seconds: 30), List<Duration>? backoff}) {
    final q = RoomSendQueue(
      roomId: 'r1',
      transport: hub,
      api: api,
      outbox: outbox,
      clock: () => now,
      telemetry: ChatTelemetry(sink: _Sink()),
      bus: bus,
      sendBudget: budget,
      backoff: backoff ?? const [Duration(hours: 1)],
      onAcked: (cid, _) => acked.add(cid),
      onFailed: (cid, r) => failed.add('$cid:${r.name}'),
      onRefused: (cid, r) => refused.add('$cid:${r.type}'),
    );
    made.add(q);
    return q;
  }

  test('A times out on the hub and goes REST while B waits, order A then B', () async {
    final restA = Completer<BuddyResult<ChatMessageModel>>();
    hub.onSend = (cid) async => null;
    api.onSend = (cid) => cid == 'A' ? restA.future : Future.value(_ok(cid, 2));
    final q = queue();
    await q.enqueue('A', 'one');
    await q.enqueue('B', 'two');
    await _until(() => api.log.contains('rest:A'));
    await _settle();
    expect(hub.log, ['hub:A']);
    expect(api.log, ['rest:A']);
    restA.complete(_ok('A', 1));
    await _until(() => acked.length == 2);
    expect(acked, ['A', 'B']);
    expect(hub.log, ['hub:A', 'hub:B']);
    expect((await outbox.forRoom('r1')), isEmpty);
  });

  test('outbox survives a new queue and is re-sent with the same cid', () async {
    final q1 = queue();
    await q1.enqueue('A', 'one');
    await _until(() => failed.isNotEmpty);
    expect((await outbox.forRoom('r1')).single.cid, 'A');
    q1.dispose();

    api.onSend = (cid) async => _ok(cid, 7);
    final q2 = queue();
    await q2.resume();
    await _until(() => acked.contains('A'));
    expect(api.log.where((l) => l == 'rest:A').length, 2);
    expect((await outbox.forRoom('r1')), isEmpty);
  });

  test('offline then reconnect drains in order', () async {
    final q = queue();
    await q.enqueue('A', 'one');
    await q.enqueue('B', 'two');
    await _until(() => failed.contains('A:offline'));
    await _settle();
    expect(api.log, ['rest:A']);
    expect(q.pending.length, 2);

    api.onSend = (cid) async => _ok(cid, cid == 'A' ? 1 : 2);
    bus.fire(ChatSyncReason.reconnect);
    await _until(() => acked.length == 2);
    expect(acked, ['A', 'B']);
    expect(api.log, ['rest:A', 'rest:A', 'rest:B']);
  });

  test('entry older than 24 h is dropped on load and on retry', () async {
    await outbox.put(OutboxEntry(cid: 'old', roomId: 'r1', text: 'x', createdAt: now.subtract(const Duration(hours: 25))));
    final q = queue();
    await q.resume();
    await _settle();
    expect(api.log, isEmpty);
    expect(hub.log, isEmpty);

    await q.enqueue('A', 'one');
    await _until(() => failed.contains('A:offline'));
    now = now.add(const Duration(hours: 25));
    bus.fire(ChatSyncReason.resume);
    await _until(() => failed.contains('A:expired'));
    expect(q.pending, isEmpty);
    expect(api.log, ['rest:A']);
    expect((await outbox.forRoom('r1')), isEmpty);
  });

  test('a refusal stops auto retry, manual retry sends again', () async {
    api.onSend = (cid) async => const BuddyRefused(type: 'PlusRequired', statusCode: 403);
    final q = queue();
    await q.enqueue('A', 'one');
    await _until(() => refused.isNotEmpty);
    bus.fire(ChatSyncReason.reconnect);
    bus.fire(ChatSyncReason.connectivity);
    await _settle();
    expect(refused, ['A:PlusRequired']);
    expect(api.log, ['rest:A']);

    api.onSend = (cid) async => _ok(cid, 3);
    q.retryNow('A');
    await _until(() => acked.contains('A'));
    expect(api.log, ['rest:A', 'rest:A']);
  });

  test('a hub refusal with a stated wait is not retried, a short throttle is', () async {
    hub.onSend = (cid) async => {'ok': false, 'type': 'TooManyRequests', 'data': {'retryAfterSeconds': 30}};
    final q = queue();
    await q.enqueue('A', 'one');
    await _until(() => refused.isNotEmpty);
    expect(refused, ['A:TooManyRequests']);
    await q.discard('A');

    refused.clear();
    hub.onSend = (cid) async => {'ok': false, 'type': 'TooManyRequests'};
    await q.enqueue('B', 'two');
    await _until(() => failed.contains('B:offline'));
    expect(refused, isEmpty);
    expect(q.pending.single.cid, 'B');
  });

  test('sending longer than the budget becomes failed, a late ack still lands once', () async {
    final slow = Completer<BuddyResult<ChatMessageModel>>();
    api.onSend = (cid) => slow.future;
    final q = queue(budget: const Duration(milliseconds: 30));
    await q.enqueue('A', 'one');
    await _until(() => failed.contains('A:timeout'));
    expect(q.pending.single.state, OutboxState.failed);
    bus.fire(ChatSyncReason.reconnect);
    await _settle();
    expect(api.log, ['rest:A']);

    slow.complete(_ok('A', 5));
    await _until(() => acked.contains('A'));
    expect(acked, ['A']);
    expect(failed, ['A:timeout']);
    expect((await outbox.forRoom('r1')), isEmpty);
  });

  test('the same cid is never sent twice at once', () async {
    final gate = Completer<BuddyResult<ChatMessageModel>>();
    api.onSend = (cid) => gate.future;
    final q = queue();
    await q.enqueue('A', 'one');
    await q.enqueue('A', 'again');
    for (var i = 0; i < 5; i++) {
      bus.fire(ChatSyncReason.reconnect);
      q.retryNow('A');
    }
    await _settle();
    expect(api.log, ['rest:A']);
    expect(api.overlapped, isFalse);
    gate.complete(_ok('A', 1));
    await _until(() => acked.length == 1);
    expect(q.pending, isEmpty);
  });

  test('events of another room do not kick this queue', () async {
    final q = queue();
    await q.enqueue('A', 'one');
    await _until(() => failed.isNotEmpty);
    api.onSend = (cid) async => _ok(cid, 1);
    bus.fire(ChatSyncReason.reconnect, roomId: 'other');
    await _settle();
    expect(acked, isEmpty);
    bus.fire(ChatSyncReason.reconnect, roomId: 'r1');
    await _until(() => acked.contains('A'));
  });
  test('D1: a throttle that states a short wait is retried with the same cid, not refused', () async {
    var n = 0;
    hub.onSend = (cid) async => ++n == 1 ? {'ok': false, 'type': 'TooManyRequests', 'data': {'retryAfterSeconds': 3}} : {'ok': true, 'message': messageJson(1, sender: myId, cid: cid)};
    final q = queue();
    await q.enqueue('A', 'one');
    await _until(() => failed.contains('A:offline'));
    expect(refused, isEmpty);
    expect(q.pending.single.state, OutboxState.failed);
    bus.fire(ChatSyncReason.reconnect);
    await _settle();
    expect(hub.log, ['hub:A']);
    q.retryNow('A');
    await _until(() => acked.contains('A'));
    expect(hub.log, ['hub:A', 'hub:A']);
  });

  test('L2: resume and connectivity events never cut short a stated throttle wait', () async {
    hub.onSend = (cid) async => {'ok': false, 'type': 'TooManyRequests', 'data': {'retryAfterSeconds': 3}};
    final q = queue();
    await q.enqueue('A', 'one');
    await _until(() => failed.contains('A:offline'));
    for (var i = 0; i < 4; i++) {
      bus.fire(ChatSyncReason.resume);
      bus.fire(ChatSyncReason.connectivity);
    }
    await _settle();
    expect(hub.log, ['hub:A']);
  });

  test('D1: a new-chat limit with a short wait is still a refusal', () async {
    hub.onSend = (cid) async => {'ok': false, 'type': 'NewChatLimit', 'data': {'retryAfterSeconds': 3}};
    final q = queue();
    await q.enqueue('A', 'one');
    await _until(() => refused.isNotEmpty);
    expect(refused, ['A:NewChatLimit']);
  });

  test('D2: a refused entry is stored as refused and not re-sent after a restart', () async {
    api.onSend = (cid) async => const BuddyRefused(type: 'PlusRequired', statusCode: 403);
    final q1 = queue();
    await q1.enqueue('A', 'one');
    await _until(() => refused.isNotEmpty);
    expect((await outbox.forRoom('r1')).single.refused, isTrue);
    q1.dispose();

    final q2 = queue();
    await q2.resume();
    await _settle();
    bus.fire(ChatSyncReason.reconnect);
    await _settle();
    expect(api.log, ['rest:A']);
    expect(q2.pending.single.state, OutboxState.failed);

    api.onSend = (cid) async => _ok(cid, 3);
    q2.retryNow('A');
    await _until(() => acked.contains('A'));
    expect(api.log, ['rest:A', 'rest:A']);
  });

  test('S1: a refusal with no screen attached keeps the entry as refused, a network failure keeps it too', () async {
    api.onSend = (cid) async => const BuddyRefused(type: 'RoomNotFound', statusCode: 404);
    final q = queue();
    q.onRefused = null;
    await q.enqueue('A', 'one');
    await _until(() => api.log.isNotEmpty);
    await _settle();
    expect((await outbox.forRoom('r1')).single.refused, isTrue);
    expect(q.pending.single.cid, 'A');
    expect(refused, isEmpty);
    await q.discard('A');

    api.onSend = (cid) async => const BuddyOffline();
    await q.enqueue('B', 'two');
    await _until(() => failed.contains('B:offline'));
    expect((await outbox.forRoom('r1')).single.cid, 'B');
  });

  test('D3: logout during an in-flight send never writes under the next user', () async {
    final gate = Completer<Map<String, dynamic>?>();
    hub.onSend = (cid) => gate.future;
    final q = queue();
    await q.enqueue('A', 'one');
    await _until(() => hub.log.isNotEmpty);
    final waiting = q.whenAttempted('A');
    user = 'u2';
    q.dispose();
    gate.complete({'ok': true, 'message': messageJson(1, sender: myId, cid: 'A')});
    await waiting.timeout(const Duration(seconds: 2));
    await _settle();
    expect(await outbox.all(), isEmpty);
    expect(acked, isEmpty);
    expect(api.log, isEmpty);
  });

  test('D3: a queue keeps the user it was built for', () async {
    final q = queue();
    user = 'u2';
    await q.enqueue('A', 'one');
    await _until(() => failed.isNotEmpty);
    expect(await outbox.all(), isEmpty);
    user = 'u1';
    expect((await outbox.all()).single.cid, 'A');
  });

  test('D4: a retried refused message goes behind the ones already waiting', () async {
    api.onSend = (cid) async => cid == 'A' ? const BuddyRefused(type: 'PlusRequired', statusCode: 403) : const BuddyOffline();
    final q = queue();
    await q.enqueue('A', 'one');
    await _until(() => refused.isNotEmpty);
    now = now.add(const Duration(seconds: 1));
    await q.enqueue('B', 'two');
    await _until(() => failed.contains('B:offline'));
    now = now.add(const Duration(seconds: 1));
    expect(q.retryNow('A'), isTrue);
    expect(q.pending.map((e) => e.cid), ['B', 'A']);
    expect(q.retryNow('B'), isFalse);
  });

  test('D5 D6: every waiting message is told when the head fails, each one only once per round', () async {
    final q = queue();
    await q.enqueue('A', 'one');
    await q.enqueue('B', 'two');
    await _until(() => failed.contains('A:offline') && failed.contains('B:offline'));
    for (var i = 0; i < 3; i++) {
      bus.fire(ChatSyncReason.reconnect);
      await _settle();
    }
    expect(api.log.where((l) => l == 'rest:A').length, 4);
    expect(failed.where((f) => f.startsWith('A:')).length, 4);
    expect(failed.where((f) => f.startsWith('B:')).length, 4);
    q.retryNow('B');
    await _settle();
    expect(failed.where((f) => f.startsWith('B:')).length, 5);
    expect(failed.where((f) => f.startsWith('A:')).length, 4);
  });

  test('C2: endless short throttles stop after the cap, failed for manual retry, later messages go on', () async {
    hub.onSend = (cid) async => cid == 'A' ? {'ok': false, 'type': 'TooManyRequests'} : {'ok': true, 'message': messageJson(1, sender: myId, cid: cid)};
    final q = queue(backoff: const [Duration.zero]);
    await q.enqueue('A', 'one');
    await _until(() => hub.log.length == RoomSendQueue.maxThrottleAttempts + 1);
    await _settle();
    expect(hub.log.length, RoomSendQueue.maxThrottleAttempts + 1);
    expect(refused, isEmpty);
    expect((await outbox.forRoom('r1')).single.refused, isTrue);
    await q.enqueue('B', 'two');
    await _until(() => acked.contains('B'));
    expect(q.pending.single.cid, 'A');
    hub.onSend = (cid) async => {'ok': true, 'message': messageJson(2, sender: myId, cid: cid)};
    q.retryNow('A');
    await _until(() => acked.contains('A'));
  });

  test('C2: throttles lasting longer than the time cap stop auto retry', () async {
    hub.onSend = (cid) async => {'ok': false, 'type': 'TooManyRequests'};
    final q = queue(backoff: const [Duration(seconds: 1)]);
    await q.enqueue('A', 'one');
    await _until(() => failed.contains('A:offline'));
    now = now.add(RoomSendQueue.maxThrottleTime + const Duration(seconds: 1));
    bus.fire(ChatSyncReason.reconnect);
    await _until(() => hub.log.length == 2);
    await _settle();
    bus.fire(ChatSyncReason.reconnect);
    await _settle();
    expect(hub.log.length, 2);
    expect((await outbox.forRoom('r1')).single.refused, isTrue);
  });

  test('C3: equal createdAt keeps insertion order', () async {
    final q = queue();
    for (var i = 0; i < 60; i++) {
      await q.enqueue('m$i', 't');
    }
    expect(q.pending.map((e) => e.cid).toList(), [for (var i = 0; i < 60; i++) 'm$i']);
  });

  test('C3: retryNow persists the new place and the cleared refusal at once', () async {
    api.onSend = (cid) async => const BuddyRefused(type: 'PlusRequired', statusCode: 403);
    final q = queue();
    await q.enqueue('A', 'one');
    await _until(() => refused.isNotEmpty);
    now = now.add(const Duration(seconds: 5));
    final gate = Completer<BuddyResult<ChatMessageModel>>();
    api.onSend = (cid) => gate.future;
    q.retryNow('A');
    await _settle();
    final e = (await outbox.forRoom('r1')).single;
    expect(e.refused, isFalse);
    expect(e.createdAt, now);
    gate.complete(_ok('A', 1));
    await _until(() => acked.contains('A'));
  });

  test('C4: whenAttempted of a retried item behind a backing-off head completes once the woken head fails and tells it', () async {
    api.onSend = (cid) async => const BuddyRefused(type: 'PlusRequired', statusCode: 403);
    final q = queue();
    await q.enqueue('A', 'one');
    await _until(() => refused.length == 1);
    await q.enqueue('B', 'two');
    await _until(() => refused.length == 2);
    api.onSend = (cid) async => const BuddyOffline();
    now = now.add(const Duration(seconds: 1));
    q.retryNow('A');
    await _until(() => failed.contains('A:offline'));
    now = now.add(const Duration(seconds: 1));
    q.retryNow('B');
    var done = false;
    unawaited(q.whenAttempted('B').then((_) => done = true));
    await _until(() => done);
  });

  test('C6: a queue built while nobody is signed in refuses to send', () async {
    user = null;
    final q = queue();
    user = 'u1';
    await q.enqueue('A', 'one');
    expect(failed, ['A:server']);
    expect(q.pending, isEmpty);
    expect(await outbox.all(), isEmpty);
    await q.resume();
    expect(api.log, isEmpty);
  });

  test('C5: a write in flight while the user is wiped does not survive', () async {
    final box = _GatedBox();
    final store = OutboxStore(box: box, currentUser: () => 'u1', clock: () => now);
    final put = store.put(OutboxEntry(cid: 'A', roomId: 'r1', text: 'x', createdAt: now));
    await Future<void>.delayed(Duration.zero);
    final wipe = store.wipeFor('u1');
    box.gate.complete();
    await Future.wait([put, wipe]);
    expect(box.data, isEmpty);
  });

  test('S3: a kick while the first write is pending does not let the ack beat the write', () async {
    final box = _GatedBox();
    outbox = OutboxStore(box: box, currentUser: () => user, clock: () => now);
    api.onSend = (cid) async => _ok(cid, 1);
    hub.onSend = (cid) async => null;
    final q = queue();
    final enq = q.enqueue('A', 'one');
    q.kick();
    await _settle();
    expect(acked, isEmpty);
    box.gate.complete();
    await enq;
    await _until(() => acked.contains('A'));
    await _settle();
    expect(box.data, isEmpty);
  });

  test('S4: kick lets a failing retry notify again', () async {
    final q = queue();
    await q.enqueue('A', 'one');
    await _until(() => failed.length == 1);
    q.kick();
    await _until(() => failed.length == 2);
  });

  test('S4: Retry on a message behind a backing-off head also wakes the head', () async {
    final q = queue();
    await q.enqueue('A', 'one');
    await q.enqueue('B', 'two');
    await _until(() => failed.length == 2);
    api.onSend = (cid) async => _ok(cid, cid == 'A' ? 1 : 2);
    q.retryNow('B');
    await _until(() => acked.length == 2);
    expect(acked, ['A', 'B']);
  });

  test('D6: the send budget outlasts the slowest hub plus REST attempt', () {
    expect(RoomSendQueue.defaultSendBudget, greaterThan(const Duration(seconds: 35)));
  });
}
