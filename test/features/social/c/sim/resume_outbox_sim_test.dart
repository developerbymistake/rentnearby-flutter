import 'dart:async';

import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/social/c/chat/open_room_tracker.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_sync_bus.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_telemetry.dart';
import 'package:bakhli/features/social/c/chat/sync/outbox_store.dart';
import 'package:bakhli/features/social/c/chat/sync/room_send_queue.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../chat_fakes.dart';
import 'chat_sim_harness.dart';

class _Sink implements ChatTelemetrySink {
  @override
  Future<void> send(List<Map<String, dynamic>> events) async {}
}

Future<void> _until(bool Function() cond) async {
  for (var i = 0; i < 300 && !cond(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(cond(), isTrue, reason: 'condition not reached');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    OpenRoomTracker.clear();
    Get.reset();
  });

  for (final fault in [SendFault.loseAck, SendFault.loseRequest]) {
    test('killed_mid_send_${fault.name}_restart_stores_each_cid_once_in_order', () async {
      final server = SimServer();
      final box = MemoryOutingBox();
      var now = DateTime.utc(2026, 12, 6, 10);
      OutboxStore store() => OutboxStore(box: box, currentUser: () => 'u1', clock: () => now);
      final bus = ChatSyncBus();
      final acked = <String>[];

      RoomSendQueue queue(SimHub hub) => RoomSendQueue(
            roomId: server.roomId,
            transport: hub,
            api: SimApi(server)..online = false,
            outbox: store(),
            clock: () => now,
            telemetry: ChatTelemetry(sink: _Sink()),
            bus: bus,
            sendBudget: const Duration(hours: 1),
            backoff: const [Duration(hours: 1)],
            onAcked: (cid, _) => acked.add(cid),
          );

      final first = queue(SimHub(server)..sendFault = fault);
      await first.enqueue('A', 'one');
      now = now.add(const Duration(seconds: 1));
      await first.enqueue('B', 'two');
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(acked, isEmpty);
      first.dispose();

      now = now.add(const Duration(seconds: 5));
      final second = queue(SimHub(server));
      await second.resume();
      await _until(() => acked.length == 2);

      expect(acked, ['A', 'B']);
      expect(server.stored('A'), 1);
      expect(server.stored('B'), 1);
      expect(server.log.map((m) => m.clientMessageId), ['A', 'B']);
      expect(await store().forRoom(server.roomId), isEmpty);
      second.dispose();
    });
  }

  test('killed_controller_after_lost_ack_restart_shows_the_message_once', () async {
    final server = SimServer()..appendMany(3, peerId);
    final d1 = SimDevice(server: server);
    final c1 = await d1.openRoom(prefix: 'k');
    d1.hub.sendFault = SendFault.loseAck;
    unawaited(c1.send('lost ack'));
    await settle();
    expect(server.stored('k0'), 1);
    Get.reset();

    final d2 = SimDevice(server: server);
    final c2 = await d2.openRoom(prefix: 'n');
    expectExactly(c2, 1, 4);
    expect(c2.messages.where((m) => m.clientMessageId == 'k0'), hasLength(1));
  });
}
