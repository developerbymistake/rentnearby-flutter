import 'dart:async';

import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/open_room_tracker.dart';
import 'package:bakhli/features/social/c/chat/room_controller.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_sync_bus.dart';
import 'package:bakhli/features/social/c/chat/sync/room_cache_store.dart';
import 'package:bakhli/features/social/c/chat/sync/seq_window.dart';
import 'package:bakhli/features/social/c/chat/sync/server_clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'chat_fakes.dart';

class _GatedApi extends FakeChatApi {
  Completer<void>? pageGate;

  @override
  Future<BuddyResult<MessagesPage>> messages(String roomId, {int? beforeSeq, int? afterSeq, int limit = 50}) async {
    if (afterSeq == null && beforeSeq == null) await pageGate?.future;
    return super.messages(roomId, beforeSeq: beforeSeq, afterSeq: afterSeq, limit: limit);
  }
}

class _FakeTimer implements Timer {
  _FakeTimer(this.run);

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

class _CountingCache extends RoomCacheStore {
  _CountingCache({required DateTime Function() clock}) : super(box: MemoryOutingBox(), currentUser: () => 'u1', clock: clock);

  int saves = 0;

  @override
  Future<void> save(String roomId, List<Map<String, dynamic>> messages, int lastSeq) {
    saves++;
    return super.save(roomId, messages, lastSeq);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _GatedApi api;
  late FakeTransport hub;
  late ChatSyncBus bus;
  late List<(Duration, _FakeTimer)> scheduled;
  var clock = DateTime.utc(2026, 11, 26, 10);

  setUp(() {
    api = _GatedApi();
    hub = FakeTransport();
    bus = ChatSyncBus();
    scheduled = [];
    clock = DateTime.utc(2026, 11, 26, 10);
  });
  tearDown(() {
    OpenRoomTracker.clear();
    Get.reset();
  });

  Timer fakeSchedule(Duration d, void Function() run) {
    final t = _FakeTimer(run);
    scheduled.add((d, t));
    return t;
  }

  void fireRetry() {
    final t = scheduled.lastWhere((s) => s.$2.isActive).$2;
    t.fired = true;
    t.run();
  }

  List<ChatMessageModel> run(int from, int to) => [for (var i = from; i <= to; i++) msgOf(i)];

  Future<RoomController> open({RoomCacheStore? cache, ServerClock? serverClock, String roomId = 'r1', Duration headEvery = const Duration(days: 1), Duration saveDebounce = Duration.zero}) async {
    final c = Get.put(RoomController(
      roomId: roomId,
      api: api,
      transport: hub,
      myId: () => myId,
      now: () => clock,
      newId: () => 'cid0',
      foreground: () => true,
      bus: bus,
      schedule: fakeSchedule,
      serverClock: serverClock ?? ServerClock(device: () => clock),
      cache: cache ?? RoomCacheStore(box: MemoryOutingBox(), currentUser: () => null),
      headCheckEvery: headEvery,
      saveDebounce: saveDebounce,
    ));
    await settle();
    return c;
  }

  Future<RoomController> openAt10() async {
    api.messagesResult = BuddyOk(MessagesPage(items: run(1, 10), lastSeq: 10));
    final c = await open();
    api.afterCalls.clear();
    return c;
  }

  group('F1 S3 ack over a hole', () {
    test('a hub ack above a missing message fills first, then shows both and moves lastSeq', () async {
      final c = await openAt10();
      api.afterQueue.add(BuddyOk(MessagesPage(items: [msgOf(11), msgOf(12, sender: myId, cid: 'cid0')], lastSeq: 12)));
      hub.hubReplies.add({'ok': true, 'message': messageJson(12, sender: myId, cid: 'cid0')});
      await c.send('Hi');
      await settle();
      expect(api.afterCalls, [10]);
      expect(c.messages.map((m) => m.seq), [for (var i = 1; i <= 12; i++) i]);
      expect(c.messages.any((m) => m.isLocal), isFalse);
      expect(c.lastSeq, 12);
    });

    test('the same over the REST ack', () async {
      final c = await openAt10();
      api.afterQueue.add(BuddyOk(MessagesPage(items: [msgOf(11), msgOf(12, sender: myId, cid: 'cid0')], lastSeq: 12)));
      api.sendResults.add(BuddyOk(msgOf(12, sender: myId, cid: 'cid0')));
      await c.send('Hi');
      await settle();
      expect(c.messages.map((m) => m.seq).toList(), [for (var i = 1; i <= 12; i++) i]);
      expect(c.lastSeq, 12);
    });

    test('a late live message 11 is not dropped after the ack for 12', () async {
      final c = await openAt10();
      api.afterQueue.add(const BuddyOffline());
      hub.hubReplies.add({'ok': true, 'message': messageJson(12, sender: myId, cid: 'cid0')});
      await c.send('Hi');
      await settle();
      expect(c.lastSeq, 10);
      expect(c.messages.where((m) => m.seq == 12), isEmpty);
      expect(c.messages.last.isLocal, isTrue);
      hub.controller.add(DmMessageEvent(roomId: 'r1', kind: 'D', roomStatus: 'Active', message: msgOf(11)));
      await settle();
      expect(c.messages.map((m) => m.seq).where((s) => s > 0).toList(), [for (var i = 1; i <= 12; i++) i]);
      expect(c.messages.any((m) => m.isLocal), isFalse);
    });
  });

  group('F2 T7 pending drain', () {
    test('a message above a hole after a fill that stopped short triggers another pass', () async {
      final c = await openAt10();
      final gate = Completer<void>();
      api.afterGate = gate;
      api.afterQueue
        ..add(const BuddyOk(MessagesPage(items: [], lastSeq: 10)))
        ..add(BuddyOk(MessagesPage(items: [msgOf(11), msgOf(12)], lastSeq: 12)));
      final fill = c.fillGap();
      await c.applyIncoming(msgOf(12));
      gate.complete();
      await fill;
      expect(c.lastSeq, 10);
      expect(c.messages.map((m) => m.seq), run(1, 10).map((m) => m.seq));
      fireRetry();
      await settle();
      expect(c.messages.map((m) => m.seq), [for (var i = 1; i <= 12; i++) i]);
      expect(c.lastSeq, 12);
    });
  });

  group('F5 S4 G7 load race', () {
    test('a live message delivered while the first page is in flight is kept', () async {
      api.pageGate = Completer<void>();
      final c = await open();
      hub.controller.add(DmMessageEvent(roomId: 'r1', kind: 'D', roomStatus: 'Active', message: msgOf(10)));
      await settle();
      expect(c.messages, isEmpty);
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 9), lastSeq: 9));
      api.pageGate!.complete();
      await settle();
      expect(c.messages.map((m) => m.seq), [for (var i = 1; i <= 10; i++) i]);
      expect(c.lastSeq, 10);
      expect(c.view.value, RoomView.ready);
    });

    test('a page older than the live head never lowers lastSeq and a fill follows the page', () async {
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 9), lastSeq: 9));
      final c = await open();
      expect(api.afterCalls, [9]);
      expect(c.lastSeq, 9);
    });
  });

  group('F8 invisible tail', () {
    test('a head above the last visible message moves the cursor and later messages need no REST fill', () async {
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 10), lastSeq: 12));
      final c = await open();
      api.afterCalls.clear();
      expect(c.lastSeq, 12);
      await c.applyIncoming(msgOf(13));
      expect(api.afterCalls, isEmpty);
      expect(c.messages.last.seq, 13);
      expect(c.lastSeq, 13);
    });
  });

  group('S5 retry on backoff', () {
    test('a failed fill is retried with 1, 2 s and the message appears without a new event', () async {
      final c = await openAt10();
      api.afterQueue
        ..add(const BuddyOffline())
        ..add(const BuddyRefused(type: 'TooManyRequests', statusCode: 429))
        ..add(BuddyOk(MessagesPage(items: [msgOf(11), msgOf(12)], lastSeq: 12)));
      await c.applyIncoming(msgOf(12));
      expect(c.messages.last.seq, 10);
      expect(scheduled.map((s) => s.$1), [const Duration(seconds: 1)]);
      fireRetry();
      await settle();
      expect(scheduled.map((s) => s.$1), [const Duration(seconds: 1), const Duration(seconds: 2)]);
      fireRetry();
      await settle();
      expect(c.messages.map((m) => m.seq), [for (var i = 1; i <= 12; i++) i]);
      expect(c.syncStalled.value, isFalse);
    });

    test('after the retries run out the room shows it is stalled; a manual retry recovers', () async {
      final c = await openAt10();
      for (var i = 0; i < 8; i++) {
        api.afterQueue.add(const BuddyOffline());
      }
      await c.applyIncoming(msgOf(12));
      for (var i = 0; i < 6; i++) {
        fireRetry();
        await settle();
      }
      expect(c.syncStalled.value, isTrue);
      expect(scheduled.where((s) => s.$2.isActive), isEmpty);
      api.afterQueue
        ..clear()
        ..add(BuddyOk(MessagesPage(items: [msgOf(11), msgOf(12)], lastSeq: 12)));
      await c.retrySync();
      expect(c.syncStalled.value, isFalse);
      expect(c.lastSeq, 12);
    });
  });

  group('F3 resume and signals', () {
    test('a resume signal on a silent socket fills the missing message without any event', () async {
      final c = await openAt10();
      api.afterQueue.add(BuddyOk(MessagesPage(items: [msgOf(11)], lastSeq: 11)));
      bus.fire(ChatSyncReason.resume);
      await settle();
      expect(c.messages.last.seq, 11);
    });

    test('a signal for another room is ignored', () async {
      await openAt10();
      bus.fire(ChatSyncReason.resume, roomId: 'other');
      await settle();
      expect(api.afterCalls, isEmpty);
    });

    test('a direct room re-reads on reconnect', () async {
      await openAt10();
      hub.controller.add(const DmReconnectedEvent());
      await settle();
      expect(api.afterCalls, [10]);
    });

    test('a resync hint fills the open room at once', () async {
      final c = await openAt10();
      api.afterQueue.add(BuddyOk(MessagesPage(items: [msgOf(11)], lastSeq: 11)));
      hub.controller.add(const DmResyncEvent(reason: 'overflow', retryAfterMs: 5000));
      await settle();
      expect(c.messages.last.seq, 11);
    });
  });

  group('F7 N2 reads', () {
    test('the read mark is sent again after a reconnect and after a resume signal', () async {
      await openAt10();
      expect(hub.reads, [('r1', 10)]);
      hub.controller.add(const DmReconnectedEvent());
      await settle();
      expect(hub.reads, [('r1', 10), ('r1', 10)]);
      bus.fire(ChatSyncReason.resume);
      await settle();
      expect(hub.reads.length, 3);
    });

    test('a plain markRead with nothing new does not send again', () async {
      final c = await openAt10();
      c.markRead();
      expect(hub.reads, hasLength(1));
    });

    test('each lastSeq advance sends the new position', () async {
      final c = await openAt10();
      await c.applyIncoming(msgOf(11));
      expect(hub.reads.last, ('r1', 11));
    });

    test('the read never goes past a hole', () async {
      final c = await openAt10();
      api.afterQueue.add(const BuddyOffline());
      await c.applyIncoming(msgOf(12));
      expect(hub.reads, [('r1', 10)]);
      expect(c.lastSeq, 10);
    });
  });

  group('G3 room half', () {
    test('a room change without a lock keeps the plus lock and re-reads the room once', () async {
      api.roomResult = BuddyOk(roomOf(lock: RoomLock.plus, canSend: false));
      final c = await open();
      final before = api.roomCalls;
      hub.controller.add(const DmRoomChangedEvent(roomId: 'r1', status: 'Active', lock: null));
      await settle();
      expect(c.lock, RoomLock.plus);
      expect(c.canSend, isFalse);
      expect(api.roomCalls, before + 1);
    });

    test('a room refresh hint re-reads the room head', () async {
      await open();
      final before = api.roomCalls;
      hub.controller.add(const DmRoomRefreshEvent(roomId: 'r1'));
      await settle();
      expect(api.roomCalls, before + 1);
    });

    test('my own read on another device is applied, so no read is sent for it again', () async {
      final c = await openAt10();
      hub.controller.add(const DmSelfReadEvent(roomId: 'r1', seq: 11, unread: 0));
      await settle();
      await c.applyIncoming(msgOf(11));
      expect(hub.reads, hasLength(1));
    });
  });

  group('S8 F10 server clock', () {
    test('expiry follows the server clock, not a slow phone clock', () async {
      api.messagesResult = BuddyOk(MessagesPage(items: [
        msgOf(1, expires: clock.add(const Duration(minutes: 5)).toIso8601String()),
        msgOf(2, expires: clock.add(const Duration(hours: 1)).toIso8601String()),
      ], lastSeq: 2));
      final sc = ServerClock(device: () => clock)..update(clock.add(const Duration(minutes: 10)));
      final c = await open(serverClock: sc);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.messages.map((m) => m.seq), [2]);
    });

    test('the server time carried by the page moves expiry, the real path', () async {
      api.messagesResult = BuddyOk(MessagesPage(items: [
        msgOf(1, expires: clock.add(const Duration(minutes: 5)).toIso8601String()),
        msgOf(2, expires: clock.add(const Duration(hours: 1)).toIso8601String()),
      ], lastSeq: 2, serverNow: clock.add(const Duration(minutes: 10))));
      final sc = ServerClock(device: () => clock);
      final c = await open(serverClock: sc);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(sc.isSynced, isTrue);
      expect(sc.offset, const Duration(minutes: 10));
      expect(c.messages.map((m) => m.seq), [2]);
    });

    test('a fill page carrying serverNow updates the offset too', () async {
      final sc = ServerClock(device: () => clock);
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 2), lastSeq: 2));
      final c = await open(serverClock: sc);
      expect(sc.isSynced, isFalse);
      api.afterQueue.add(BuddyOk(MessagesPage(items: [msgOf(3)], lastSeq: 3, serverNow: clock.add(const Duration(minutes: 3)))));
      await c.fillGap(freshStart: true);
      expect(sc.offset, const Duration(minutes: 3));
    });

    test('without an offset the device clock rules', () async {
      api.messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, expires: clock.add(const Duration(minutes: 5)).toIso8601String())], lastSeq: 1));
      final c = await open();
      expect(c.messages.map((m) => m.seq), [1]);
    });
  });

  group('S10 cache', () {
    Future<RoomCacheStore> cacheWith(List<int> seqs, int lastSeq) async {
      final store = RoomCacheStore(box: MemoryOutingBox(), currentUser: () => 'u1', clock: () => clock);
      await store.save('r1', [for (final s in seqs) messageJson(s)], lastSeq);
      return store;
    }

    test('offline open still shows the cached messages', () async {
      final store = await cacheWith([1, 2, 3], 3);
      api.messagesResult = const BuddyOffline();
      final c = await open(cache: store);
      expect(c.messages.map((m) => m.seq), [1, 2, 3]);
      expect(c.lastSeq, 3);
      expect(c.view.value, RoomView.ready);
      expect(c.offlineCached.value, isTrue);
    });

    test('the room read failing offline still opens the cached thread, and the socket coming back refreshes it', () async {
      final store = await cacheWith([1, 2, 3], 3);
      api.roomResult = const BuddyOffline();
      final c = await open(cache: store);
      expect(c.view.value, RoomView.ready);
      expect(c.offlineCached.value, isTrue);
      expect(c.messages.map((m) => m.seq), [1, 2, 3]);
      expect(c.canSend, isFalse);
      api.roomResult = BuddyOk(roomOf());
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 5), lastSeq: 5));
      bus.fire(ChatSyncReason.reconnect);
      await settle();
      expect(c.offlineCached.value, isFalse);
      expect(c.messages.map((m) => m.seq), [1, 2, 3, 4, 5]);
      expect(c.view.value, RoomView.ready);
    });

    test('offline with no cache still shows the offline card', () async {
      api.roomResult = const BuddyOffline();
      final c = await open(cache: RoomCacheStore(box: MemoryOutingBox(), currentUser: () => 'u1', clock: () => clock));
      expect(c.view.value, RoomView.offline);
      expect(c.offlineCached.value, isFalse);
    });

    test('a cached page shows before the server answers, then merges without a duplicate', () async {
      final store = await cacheWith([1, 2, 3], 3);
      api.pageGate = Completer<void>();
      final c = await open(cache: store);
      expect(c.messages.map((m) => m.seq), [1, 2, 3]);
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 5), lastSeq: 5));
      api.pageGate!.complete();
      await settle();
      expect(c.messages.map((m) => m.seq), [1, 2, 3, 4, 5]);
      expect(c.view.value, RoomView.ready);
    });

    test('a stale cache that does not touch the fresh page is dropped, no hole in the thread', () async {
      final store = await cacheWith([1, 2, 3], 3);
      api.pageGate = Completer<void>();
      final c = await open(cache: store);
      api.messagesResult = BuddyOk(MessagesPage(items: run(51, 100), lastSeq: 100));
      api.pageGate!.complete();
      await settle();
      expect(c.messages.first.seq, 51);
      expect(c.messages, hasLength(50));
    });

    test('the loaded thread is saved for the next open', () async {
      final store = RoomCacheStore(box: MemoryOutingBox(), currentUser: () => 'u1', clock: () => clock);
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 4), lastSeq: 4));
      await open(cache: store);
      final s = await store.load('r1');
      expect(s?.lastSeq, 4);
      expect(s?.messages.map((m) => m['seq']), [1, 2, 3, 4]);
    });
  });

  group('scale and privacy', () {
    test('the head check stays quiet while the room is active and polls once it is silent', () async {
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 3), lastSeq: 3));
      await open(headEvery: const Duration(milliseconds: 30));
      hub.controller.add(DmMessageEvent(roomId: 'r1', kind: 'D', roomStatus: 'Active', message: msgOf(4)));
      await settle();
      api.afterCalls.clear();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(api.afterCalls, isEmpty);
      clock = clock.add(const Duration(minutes: 1));
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(api.afterCalls, isNotEmpty);
    });

    test('a burst of messages is saved once, not once per message', () async {
      final store = _CountingCache(clock: () => clock);
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 3), lastSeq: 3));
      final c = await open(cache: store, saveDebounce: const Duration(milliseconds: 40));
      for (var i = 4; i <= 20; i++) {
        await c.applyIncoming(msgOf(i));
      }
      expect(store.saves, 0);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(store.saves, 1);
      expect((await store.load('r1'))?.lastSeq, 20);
    });

    test('closing the room writes the pending save', () async {
      final store = _CountingCache(clock: () => clock);
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 3), lastSeq: 3));
      final c = await open(cache: store, saveDebounce: const Duration(minutes: 5));
      await c.applyIncoming(msgOf(4));
      c.onClose();
      await settle();
      expect((await store.load('r1'))?.lastSeq, 4);
    });

    test('a page of messages does not touch the list once per message', () async {
      var notes = 0;
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 3), lastSeq: 3));
      final c = await open();
      c.messages.listen((_) => notes++);
      await c.applyIncoming(msgOf(4));
      expect(notes, 1);
    });

    test('deleting the room removes its cache and it is not written back', () async {
      final store = RoomCacheStore(box: MemoryOutingBox(), currentUser: () => 'u1', clock: () => clock);
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 3), lastSeq: 3));
      final c = await open(cache: store);
      expect(await store.load('r1'), isNotNull);
      await c.deleteRoom();
      await settle();
      await c.applyIncoming(msgOf(4));
      await settle();
      expect(await store.load('r1'), isNull);
    });

    test('leaving the outing removes its cached thread', () async {
      final store = RoomCacheStore(box: MemoryOutingBox(), currentUser: () => 'u1', clock: () => clock);
      api.messagesResult = BuddyOk(MessagesPage(items: run(1, 3), lastSeq: 3));
      final c = await open(cache: store);
      c.room.value = roomOf(lock: RoomLock.left, canSend: false);
      await settle();
      expect(await store.load('r1'), isNull);
    });
  });

  group('SeqWindow', () {
    test('a message above a hole is held, then released in order when the hole is filled', () {
      final w = SeqWindow(contiguous: 10);
      expect(w.apply(msgOf(12)), isEmpty);
      expect(w.hasHole, isTrue);
      expect(w.contiguousSeq, 10);
      expect(w.maxSeq, 12);
      expect(w.apply(msgOf(11)).map((m) => m.seq), [11, 12]);
      expect(w.contiguousSeq, 12);
      expect(w.hasHole, isFalse);
    });

    test('apply is idempotent', () {
      final w = SeqWindow(contiguous: 3);
      expect(w.apply(msgOf(3)), isEmpty);
      expect(w.apply(msgOf(4)), hasLength(1));
      expect(w.apply(msgOf(4)), isEmpty);
    });

    test('a page authoritative to its head skips invisible seqs and clears the held ones it covers', () {
      final w = SeqWindow(contiguous: 5);
      w.apply(msgOf(9));
      final out = w.applyPage([msgOf(6), msgOf(8)], upTo: 8);
      expect(out.map((m) => m.seq), [6, 8, 9]);
      expect(w.contiguousSeq, 9);
      expect(w.hasHole, isFalse);
    });

    test('a short page behind a held message leaves the hole open', () {
      final w = SeqWindow(contiguous: 10);
      w.apply(msgOf(12));
      expect(w.applyPage(const [], upTo: 10), isEmpty);
      expect(w.hasHole, isTrue);
      expect(w.contiguousSeq, 10);
    });
  });
}
