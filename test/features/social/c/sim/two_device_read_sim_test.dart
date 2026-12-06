import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/open_room_tracker.dart';
import 'package:bakhli/features/social/c/chat/rooms_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../chat_fakes.dart';
import 'chat_sim_harness.dart';

class _Tray implements TrayCleaner {
  final cancelled = <String>[];

  @override
  void cancelRoom(String roomId) => cancelled.add(roomId);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SimServer server;
  late SimHub deviceA;
  late SimHub deviceB;
  late FakeChatApi apiB;
  late _Tray tray;
  late RoomsController rooms;

  setUp(() async {
    OpenRoomTracker.clear();
    server = SimServer()..appendMany(5, peerId);
    deviceA = SimHub(server);
    deviceB = SimHub(server);
    apiB = FakeChatApi();
    tray = _Tray();
    apiB.pages[RoomBucket.people] = BuddyOk(RoomsPage(
      items: [roomOf(roomId: 'r1', unread: 5, lastSeq: 5)],
      unread: const ChatUnread(people: 5, trips: 0, requests: 0, total: 5),
    ));
    rooms = Get.put(RoomsController(api: apiB, transport: deviceB, myId: () => myId, tray: tray));
    await rooms.load(RoomBucket.people);
  });

  tearDown(Get.reset);

  test('device_a_read_clears_device_b_row_badge_and_tray', () async {
    expect(rooms.people.items.single.unread, 5);

    deviceA.read('r1', 5);
    await settle();

    expect(rooms.people.items.single.unread, 0);
    expect(rooms.people.items.single.lastReadSeq, 5);
    expect(rooms.unread.value.total, 0);
    expect(tray.cancelled, ['r1']);
  });

  test('stale_and_duplicate_self_read_never_bring_the_badge_back', () async {
    deviceA.read('r1', 5);
    await settle();

    deviceB.push(const DmSelfReadEvent(roomId: 'r1', seq: 3, unread: 2));
    deviceB.push(const DmSelfReadEvent(roomId: 'r1', seq: 5, unread: 0));
    await settle();

    expect(rooms.people.items.single.unread, 0);
    expect(rooms.people.items.single.lastReadSeq, 5);
    expect(rooms.unread.value.total, 0);
  });

  test('message_after_the_read_counts_once_even_if_the_event_repeats', () async {
    deviceA.read('r1', 5);
    await settle();

    final m = server.append(sender: peerId);
    deviceB.deliver([server.eventOf(m), server.eventOf(m)]);
    await settle();

    expect(rooms.people.items.single.unread, 1);
    expect(rooms.people.items.single.lastSeq, 6);
  });

  test('read_mark_never_moves_down_on_the_server', () {
    server.read(myId, 5);
    server.read(myId, 2);
    expect(server.reads[myId], 5);
    expect(server.unreadFor(myId), 0);
  });
}
