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
import 'package:bakhli/features/social/c/chat/sync/room_send_queues.dart';

import '../chat_fakes.dart';

class _Sink implements ChatTelemetrySink {
  @override
  Future<void> send(List<Map<String, dynamic>> events) async {}
}

class _Transport implements DmTransport {
  final List<String> log = [];

  @override
  Stream<DmEvent> get events => const Stream.empty();

  @override
  Future<Map<String, dynamic>?> send(String roomId, String cid, String text) async {
    log.add('$roomId:$cid');
    return null;
  }

  @override
  void read(String roomId, int seq) {}
}

class _Api extends SocialChatApi {
  final List<String> log = [];

  @override
  Future<BuddyResult<ChatMessageModel>> send(String roomId, {required String clientMessageId, required String text}) async {
    log.add('$roomId:$clientMessageId');
    return BuddyOk(ChatMessageModel.fromJson(messageJson(1, sender: myId, cid: clientMessageId)));
  }
}

Future<void> _until(bool Function() cond) async {
  for (var i = 0; i < 200 && !cond(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(cond(), isTrue, reason: 'condition not reached');
}

void main() {
  late _Transport hub;
  late _Api api;
  late OutboxStore outbox;
  late ChatSyncBus bus;
  late DateTime now;
  late int built;
  late RoomSendQueues reg;

  setUp(() {
    hub = _Transport();
    api = _Api();
    now = DateTime.utc(2026, 12, 6, 10);
    outbox = OutboxStore(box: MemoryOutingBox(), currentUser: () => 'u1', clock: () => now);
    bus = ChatSyncBus();
    built = 0;
    reg = RoomSendQueues(
      outbox: outbox,
      bus: bus,
      factory: (room) {
        built++;
        return RoomSendQueue(
          roomId: room,
          transport: hub,
          api: api,
          outbox: outbox,
          clock: () => now,
          telemetry: ChatTelemetry(sink: _Sink()),
          bus: bus,
        );
      },
    );
  });

  tearDown(() {
    reg.dispose();
    RoomSendQueues.reset();
    bus.dispose();
  });

  test('of(roomId) returns the same queue every time', () {
    final a = reg.of('r1');
    expect(identical(reg.of('r1'), a), isTrue);
    expect(identical(reg.of('r2'), a), isFalse);
    expect(built, 2);
  });

  test('app start flushes rooms nobody opened, each cid sent once', () async {
    await outbox.put(OutboxEntry(cid: 'a', roomId: 'r1', text: 'x', createdAt: now));
    await outbox.put(OutboxEntry(cid: 'b', roomId: 'r2', text: 'y', createdAt: now));
    reg.start();
    await _until(() => api.log.length == 2);
    expect(api.log.toSet(), {'r1:a', 'r2:b'});
    expect(reg.length, 2);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(await outbox.all(), isEmpty);
  });

  test('a room with a live controller queue is not given a second queue on reconnect', () async {
    final live = reg.of('r1');
    final acked = <String>[];
    live.onAcked = (cid, _) => acked.add(cid);
    await outbox.put(OutboxEntry(cid: 'a', roomId: 'r1', text: 'x', createdAt: now));
    await live.resume();
    await _until(() => acked.length == 1);
    await outbox.put(OutboxEntry(cid: 'b', roomId: 'r1', text: 'y', createdAt: now.add(const Duration(seconds: 1))));
    reg.start();
    bus.fire(ChatSyncReason.reconnect);
    await _until(() => acked.length == 2);
    expect(built, 1);
    expect(identical(reg.of('r1'), live), isTrue);
    expect(api.log.where((e) => e == 'r1:b').length, 1);
    expect(acked, ['a', 'b']);
  });

  test('reconnect creates a queue for a room that got an outbox entry later', () async {
    reg.start();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(reg.length, 0);
    await outbox.put(OutboxEntry(cid: 'c', roomId: 'r9', text: 'z', createdAt: now));
    bus.fire(ChatSyncReason.reconnect);
    await _until(() => api.log.contains('r9:c'));
    expect(reg.has('r9'), isTrue);
  });

  test('reset stops queues and a later event sends nothing', () async {
    RoomSendQueues.install(reg);
    reg.start();
    RoomSendQueues.reset();
    expect(RoomSendQueues.installed, isFalse);
    await outbox.put(OutboxEntry(cid: 'd', roomId: 'r1', text: 'z', createdAt: now));
    bus.fire(ChatSyncReason.reconnect);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(api.log, isEmpty);
  });
}
