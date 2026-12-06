import 'dart:math';

import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/open_room_tracker.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_sync_bus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../chat_fakes.dart';
import 'chat_sim_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    OpenRoomTracker.clear();
    Get.reset();
  });

  group('scenarios', () {
    test('ack_over_hole_keeps_peer_message', () async {
      final server = SimServer()..appendMany(10, peerId);
      final d = SimDevice(server: server);
      final c = await d.openRoom();
      expectExactly(c, 1, 10);

      server.append(sender: peerId);
      expect(await c.send('hello'), isTrue);
      await settle();

      expectExactly(c, 1, 12);
      expect(c.messages.last.text, 'hello');
      expect(server.stored('c0'), 1);
    });

    test('ack_and_echo_event_show_one_bubble', () async {
      final server = SimServer()..appendMany(3, peerId);
      final d = SimDevice(server: server)..hub.dup = 1;
      final c = await d.openRoom();

      await c.send('once');
      await settle();

      expectExactly(c, 1, 4);
      expect(c.messages.where((m) => m.clientMessageId == 'c0'), hasLength(1));
    });

    test('events_lost_in_an_outage_are_filled_on_reconnect', () async {
      final server = SimServer()..appendMany(5, peerId);
      final d = SimDevice(server: server);
      final c = await d.openRoom();

      d.hub.cut();
      d.api.online = false;
      server.appendMany(7, 'u-other');
      d.hub.deliver([for (final m in server.log.skip(5)) server.eventOf(m)]);
      await settle();
      expectExactly(c, 1, 5);

      await d.heal();
      expectExactly(c, 1, 12);
    });

    test('resync_event_fills_a_silent_gap', () async {
      final server = SimServer()..appendMany(4, peerId);
      final d = SimDevice(server: server);
      final c = await d.openRoom();

      server.appendMany(3, peerId);
      d.hub.push(const DmResyncEvent(reason: 'server'));
      await settle();

      expectExactly(c, 1, 7);
    });

    test('event_above_a_hole_is_held_until_the_hole_is_read', () async {
      final server = SimServer()..appendMany(2, peerId);
      final d = SimDevice(server: server);
      final c = await d.openRoom();
      d.api.online = false;

      final lost = server.append(sender: peerId);
      final next = server.append(sender: peerId);
      d.hub.push(server.eventOf(next));
      await settle();
      expect(shownSeqs(c), [1, 2]);
      expect(lost.seq, 3);

      await d.heal();
      expectExactly(c, 1, 4);
    });
  });

  group('property', () {
    for (var seed = 0; seed < 200; seed++) {
      test('seed_$seed', () async {
        final rnd = Random(seed);
        final server = SimServer();
        final d = SimDevice(server: server, hub: SimHub(server, rnd: rnd));
        server.appendMany(rnd.nextInt(10), peerId);
        final c = await d.openRoom();
        d.hub
          ..drop = 0.3
          ..dup = 0.2
          ..shuffle = true;

        const total = 50;
        var outage = 0;
        var step = 0;
        while (server.head < total) {
          step++;
          if (outage == 0 && rnd.nextDouble() < 0.1) {
            outage = 1 + rnd.nextInt(3);
            d.hub.cut();
            d.api.online = false;
          }
          d.hub.hold = rnd.nextDouble() < 0.2;
          final n = min(1 + rnd.nextInt(5), total - server.head);
          final batch = server.appendMany(n, rnd.nextBool() ? peerId : 'u-other');
          d.hub.deliver([for (final m in batch) server.eventOf(m)]);
          if (outage == 0 && server.head < total && c.canSend && rnd.nextDouble() < 0.25) {
            await c.send('mine $step');
          }
          await settle();
          if (!d.hub.hold && rnd.nextDouble() < 0.5) d.hub.release();
          if (rnd.nextDouble() < 0.15) d.bus.fire(ChatSyncReason.resume);
          if (outage > 0 && --outage == 0) {
            d.api.online = true;
            d.hub.restore(announce: rnd.nextDouble() < 0.7);
          }
          await settle();
          expectOneUnbrokenRun(c);
        }

        await d.heal();
        expectExactly(c, 1, server.head);
        for (final m in server.log.where((m) => m.clientMessageId != null)) {
          expect(server.stored(m.clientMessageId!), 1);
        }
      });
    }
  });
}
