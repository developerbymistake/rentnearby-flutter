import 'dart:async';

import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/social/c/chat/open_room_tracker.dart';
import 'package:bakhli/features/social/c/chat/room_controller.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_sync_bus.dart';
import 'package:bakhli/features/social/c/chat/sync/outbox_store.dart';
import 'package:bakhli/features/social/c/chat/sync/room_cache_store.dart';
import 'package:bakhli/features/social/c/chat/sync/room_send_queue.dart';
import 'package:bakhli/features/social/c/chat/sync/room_send_queues.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'chat_fakes.dart';

class _ThrowingHub extends FakeTransport {
  @override
  Future<Map<String, dynamic>?> send(String roomId, String clientMessageId, String text) async {
    hubIds.add(clientMessageId);
    throw StateError('hub down');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    OpenRoomTracker.clear();
    Get.reset();
  });

  test('RoomController sends through the room queue: hub throws, the row stays in the outbox, a retry sends once', () async {
    RoomCacheStore.instance = RoomCacheStore(box: MemoryOutingBox(), currentUser: () => null);
    final api = FakeChatApi();
    final hub = _ThrowingHub();
    final bus = ChatSyncBus();
    final outbox = OutboxStore(box: MemoryOutingBox(), currentUser: () => 'u1');
    final queues = RoomSendQueues(
      outbox: outbox,
      bus: bus,
      factory: (id) => RoomSendQueue(roomId: id, transport: hub, api: api, outbox: outbox, bus: bus),
    );
    final c = Get.put(RoomController(roomId: 'r1', api: api, transport: hub, myId: () => myId, newId: () => 'cid0', queues: queues, bus: bus));
    await settle();

    await c.send('Hello');
    expect((await outbox.all()).map((e) => e.cid), ['cid0']);
    expect(c.messages.single.failed, isTrue);
    expect(api.sentIds, ['cid0']);

    api.sendResults.add(BuddyOk(msgOf(1, sender: myId, text: 'Hello', cid: 'cid0')));
    bus.fire(ChatSyncReason.reconnect);
    await settle();

    expect(api.sentIds, ['cid0', 'cid0']);
    expect(await outbox.all(), isEmpty);
    expect(c.messages.map((m) => m.seq), [1]);
    expect(c.messages.any((m) => m.isLocal), isFalse);
    queues.dispose();
  });
}
