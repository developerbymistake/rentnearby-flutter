import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_sync_bus.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_telemetry.dart';
import 'package:bakhli/features/social/c/chat/sync/outbox_store.dart';
import 'package:bakhli/features/social/c/chat/sync/room_cache_store.dart';
import 'package:bakhli/features/social/c/chat/sync/server_clock.dart';

class _Sink implements ChatTelemetrySink {
  final List<List<Map<String, dynamic>>> sent = [];
  bool fail = false;

  @override
  Future<void> send(List<Map<String, dynamic>> events) async {
    if (fail) throw StateError('down');
    sent.add(events);
  }
}

void main() {
  test('bus fans out to two listeners', () async {
    final bus = ChatSyncBus();
    final a = <ChatSyncEvent>[], b = <ChatSyncEvent>[];
    bus.stream.listen(a.add);
    bus.stream.listen(b.add);
    bus.fire(ChatSyncReason.push, roomId: 'r1', heads: {'r1': 4});
    bus.fire(ChatSyncReason.resume);
    expect(a.length, 2);
    expect(b.length, 2);
    expect(a.first.roomId, 'r1');
    expect(a.first.heads, {'r1': 4});
    await bus.dispose();
    bus.fire(ChatSyncReason.manual);
  });

  group('telemetry', () {
    test('buffer cap drops oldest, unknown names ignored', () {
      final t = ChatTelemetry(sink: _Sink(), maxBuffer: 5);
      for (var i = 0; i < 9; i++) {
        t.timing(ChatTelemetryNames.ackMs, i);
      }
      t.count('not_allowed');
      expect(t.pending, 5);
    });

    test('batches, rate limits and carries no text', () async {
      var now = DateTime.utc(2026, 1, 1);
      final sink = _Sink();
      final t = ChatTelemetry(sink: sink, clock: () => now, batchSize: 3);
      for (var i = 0; i < 7; i++) {
        t.count(ChatTelemetryNames.gapFill, tags: {'reason': 'push'});
      }
      t.error(ChatTelemetryNames.parseFail, FormatException('secret hello'), roomId: 'r1');
      await t.flush();
      expect(sink.sent.single.length, 3);
      await t.flush();
      expect(sink.sent.length, 1);
      now = now.add(const Duration(seconds: 11));
      await t.flush();
      expect(sink.sent.length, 2);
      await t.onPause();
      expect(sink.sent.length, 3);
      final all = jsonEncode(sink.sent);
      expect(all.contains('secret'), isFalse);
      expect(all.contains('hello'), isFalse);
      expect(all.contains('FormatException'), isTrue);
    });

    test('reset drops buffered events and stops the timer', () async {
      final sink = _Sink();
      final t = ChatTelemetry(sink: sink);
      t.count(ChatTelemetryNames.gapFill);
      t.start();
      t.reset();
      expect(t.pending, 0);
      await t.flush(force: true);
      expect(sink.sent, isEmpty);
    });

    test('sink failure does not throw and drops the batch', () async {
      final sink = _Sink()..fail = true;
      final t = ChatTelemetry(sink: sink);
      t.count(ChatTelemetryNames.sendFailed);
      await t.flush();
      expect(t.pending, 0);
    });
  });

  group('server clock', () {
    test('offset math and fallback', () {
      final dev = DateTime.utc(2026, 1, 1, 10);
      final c = ServerClock(device: () => dev);
      expect(c.isSynced, isFalse);
      expect(c.now(), dev);
      c.update(DateTime.utc(2026, 1, 1, 10, 0, 30));
      expect(c.offset, const Duration(seconds: 30));
      expect(c.now(), DateTime.utc(2026, 1, 1, 10, 0, 30));
      c.updateFromIso('garbage');
      expect(c.offset, const Duration(seconds: 30));
      c.updateFromIso('2026-01-01T09:59:00Z');
      expect(c.offset, const Duration(minutes: -1));
    });
  });

  group('outbox', () {
    test('put, forRoom, remove and 24 h prune', () async {
      var now = DateTime.utc(2026, 1, 1, 8);
      final s = OutboxStore(box: MemoryOutingBox(), currentUser: () => 'u1', clock: () => now);
      OutboxEntry e(String cid, String room, DateTime at) =>
          OutboxEntry(cid: cid, roomId: room, text: 't$cid', createdAt: at);
      await s.put(e('a', 'r1', now));
      await s.put(e('b', 'r2', now));
      await s.put(e('c', 'r1', now.add(const Duration(minutes: 1))));
      expect((await s.forRoom('r1')).map((x) => x.cid), ['a', 'c']);
      await s.put((await s.forRoom('r1')).first.copyWith(attempts: 2, state: OutboxState.failed));
      final a = (await s.forRoom('r1')).first;
      expect(a.attempts, 2);
      expect(a.state, OutboxState.failed);
      await s.remove('b');
      expect((await s.all()).length, 2);
      now = now.add(const Duration(hours: 24, minutes: 1));
      await s.put(e('d', 'r1', now));
      expect(await s.prune(), 1);
      expect((await s.all()).map((x) => x.cid), ['c', 'd']);
      now = now.add(const Duration(minutes: 1, seconds: 1));
      expect(await s.prune(), 1);
      expect((await s.all()).map((x) => x.cid), ['d']);
    });

    test('24 h boundary: exactly 24 h is kept, one second more is dropped', () async {
      var now = DateTime.utc(2026, 1, 1, 8);
      final s = OutboxStore(box: MemoryOutingBox(), currentUser: () => 'u1', clock: () => now);
      await s.put(OutboxEntry(cid: 'a', roomId: 'r', text: 't', createdAt: now));
      now = now.add(const Duration(hours: 24));
      expect(await s.prune(), 0);
      now = now.add(const Duration(seconds: 1));
      expect(await s.prune(), 1);
      expect(await s.all(), isEmpty);
    });

    test('two users never see or prune each other', () async {
      final box = MemoryOutingBox();
      String? user = 'u1';
      final s = OutboxStore(box: box, currentUser: () => user);
      final at = DateTime.now();
      await s.put(OutboxEntry(cid: 'a', roomId: 'r', text: 'one', createdAt: at));
      user = 'u2';
      expect(await s.all(), isEmpty);
      await s.put(OutboxEntry(cid: 'a', roomId: 'r', text: 'two', createdAt: at));
      expect((await s.all()).single.text, 'two');
      await s.remove('a');
      user = 'u1';
      expect((await s.all()).single.text, 'one');
      await s.wipeFor('u1');
      expect(await s.all(), isEmpty);
      user = null;
      await s.put(OutboxEntry(cid: 'z', roomId: 'r', text: 'x', createdAt: at));
      expect(box.data, isEmpty);
    });

    test('corrupt entry is dropped', () async {
      final box = MemoryOutingBox()..data['u1:x'] = 'not json';
      final s = OutboxStore(box: box, currentUser: () => 'u1');
      expect(await s.all(), isEmpty);
      expect(box.data, isEmpty);
    });
  });

  group('room cache', () {
    List<Map<String, dynamic>> msgs(int n) => [for (var i = 1; i <= n; i++) {'seq': i}];

    test('keeps last 50 messages', () async {
      final c = RoomCacheStore(box: MemoryOutingBox(), currentUser: () => 'u1');
      await c.save('r', msgs(80), 80);
      final s = (await c.load('r'))!;
      expect(s.messages.length, 50);
      expect(s.messages.first['seq'], 31);
      expect(s.lastSeq, 80);
    });

    test('bound to 10 rooms, oldest evicted', () async {
      var now = DateTime.utc(2026, 1, 1);
      final c = RoomCacheStore(box: MemoryOutingBox(), currentUser: () => 'u1', clock: () => now);
      for (var i = 0; i < 12; i++) {
        await c.save('r$i', msgs(1), 1);
        now = now.add(const Duration(minutes: 1));
      }
      expect(c.roomCount, 10);
      expect(await c.load('r0'), isNull);
      expect(await c.load('r1'), isNull);
      expect(await c.load('r11'), isNotNull);
    });

    test('two users never see each other, clear is per user', () async {
      String? user = 'u1';
      final c = RoomCacheStore(box: MemoryOutingBox(), currentUser: () => user);
      await c.save('r', msgs(2), 2);
      user = 'u2';
      expect(await c.load('r'), isNull);
      expect(c.roomCount, 0);
      await c.save('r', msgs(3), 3);
      await c.clear();
      user = 'u1';
      expect((await c.load('r'))!.lastSeq, 2);
      user = null;
      expect(await c.load('r'), isNull);
    });

    test('expires after 24 h', () async {
      var now = DateTime.utc(2026, 1, 1);
      final c = RoomCacheStore(box: MemoryOutingBox(), currentUser: () => 'u1', clock: () => now);
      await c.save('r', msgs(2), 2);
      now = now.add(const Duration(hours: 23));
      expect(await c.load('r'), isNotNull);
      now = now.add(const Duration(hours: 2));
      expect(await c.load('r'), isNull);
      expect(c.roomCount, 0);
    });
  });
}
