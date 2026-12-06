import 'dart:async';

import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/social/c/chat/chat_criteria.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/open_room_tracker.dart';
import 'package:bakhli/features/social/c/chat/rooms_controller.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_list_cache.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'chat_fakes.dart';

class _Api extends FakeChatApi {
  int roomsCalls = 0;
  final gates = <String, Completer<BuddyResult<RoomsPage>>>{};

  @override
  Future<BuddyResult<RoomsPage>> rooms(String bucket, {String? cursor, ChatCriteria query = ChatCriteria.none}) {
    roomsCalls++;
    final g = gates.remove(bucket);
    if (g != null) return g.future;
    return super.rooms(bucket, cursor: cursor, query: query);
  }
}

class _Tray implements TrayCleaner {
  final cancelled = <String>[];

  @override
  void cancelRoom(String roomId) => cancelled.add(roomId);
}

void main() {
  late _Api api;
  late FakeTransport hub;

  setUp(() {
    api = _Api();
    hub = FakeTransport();
    OpenRoomTracker.clear();
  });
  tearDown(Get.reset);

  RoomsController make({Duration debounce = const Duration(milliseconds: 20), Duration gap = const Duration(milliseconds: 60), TrayCleaner? tray, ChatListCache? cache}) =>
      Get.put(RoomsController(api: api, transport: hub, myId: () => myId, reloadDebounce: debounce, followUpGap: gap, tray: tray, cache: cache));

  Future<void> loaded(RoomsController c, String bucket, List<ChatRoomModel> items, {ChatUnread unread = ChatUnread.zero}) async {
    api.pages[bucket] = BuddyOk(RoomsPage(items: items, unread: unread));
    await c.load(bucket);
  }

  Completer<BuddyResult<RoomsPage>> gate(String bucket) => api.gates[bucket] = Completer<BuddyResult<RoomsPage>>();

  ChatRoomModel trip({String id = 't1', int lastSeq = 0}) => roomOf(roomId: id, kind: 'T', lastSeq: lastSeq, trip: {'tripId': 'x', 'title': 'Manali'});

  DmMessageEvent ev(String id, int seq, {String kind = 'T'}) => DmMessageEvent(roomId: id, kind: kind, roomStatus: 'Active', message: msgOf(seq));

  RoomsPage page(List<ChatRoomModel> items) => RoomsPage(items: items);

  group('H1 a load in flight never resurrects a removed room', () {
    test('deleteRoom', () async {
      final c = make();
      await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1'), roomOf(roomId: 'p2')]);
      final g = gate(RoomBucket.people);
      final pending = c.load(RoomBucket.people);
      expect(await c.deleteRoom('p1'), isTrue);
      g.complete(BuddyOk(page([roomOf(roomId: 'p1'), roomOf(roomId: 'p2')])));
      await pending;
      expect(c.people.items.map((r) => r.roomId), ['p2']);
    });

    test('deleting a room the list does not hold yet', () async {
      final c = make();
      final g = gate(RoomBucket.people);
      final pending = c.load(RoomBucket.people);
      c.removeRoom('p1');
      g.complete(BuddyOk(page([roomOf(roomId: 'p1'), roomOf(roomId: 'p2')])));
      await pending;
      expect(c.people.items.map((r) => r.roomId), ['p2']);
    });

    test('a request accepted (DmRoomChanged) leaves the requests list', () async {
      final c = make();
      final q = roomOf(roomId: 'q1', status: 'Request', iStarted: false);
      await loaded(c, RoomBucket.requests, [q]);
      final g = gate(RoomBucket.requests);
      final pending = c.load(RoomBucket.requests);
      hub.controller.add(const DmRoomChangedEvent(roomId: 'q1', status: 'Active', lock: 'none'));
      await settle();
      g.complete(BuddyOk(page([q])));
      await pending;
      expect(c.requests.items, isEmpty);
    });

    test('a request accepted (refetch) leaves the requests list', () async {
      final c = make();
      final q = roomOf(roomId: 'q1', status: 'Request', iStarted: false);
      await loaded(c, RoomBucket.requests, [q]);
      final g = gate(RoomBucket.requests);
      final pending = c.load(RoomBucket.requests);
      api.roomResult = BuddyOk(roomOf(roomId: 'q1', status: 'Active', iStarted: false));
      hub.controller.add(const DmRoomRefreshEvent(roomId: 'q1'));
      await settle();
      g.complete(BuddyOk(page([q])));
      await pending;
      expect(c.requests.items, isEmpty);
    });

    test('a refetched row is not replaced by the older snapshot', () async {
      final c = make();
      await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1', preview: 'old')]);
      final g = gate(RoomBucket.people);
      final pending = c.load(RoomBucket.people);
      api.roomResult = BuddyOk(roomOf(roomId: 'p1', preview: 'fresh'));
      hub.controller.add(const DmRoomRefreshEvent(roomId: 'p1'));
      await settle();
      g.complete(BuddyOk(page([roomOf(roomId: 'p1', preview: 'old')])));
      await pending;
      expect(c.people.items.single.preview, 'fresh');
    });

    test('a lock change from an event is not undone by the older snapshot', () async {
      final c = make();
      await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1')]);
      final g = gate(RoomBucket.people);
      final pending = c.load(RoomBucket.people);
      hub.controller.add(const DmRoomChangedEvent(roomId: 'p1', status: 'Active', lock: 'plus'));
      await settle();
      g.complete(BuddyOk(page([roomOf(roomId: 'p1')])));
      await pending;
      expect(c.people.items.single.lock, 'plus');
    });
  });

  test('L1: a stale snapshot never moves the row backwards and is not saved', () async {
    final cache = ChatListCache(box: MemoryOutingBox(), currentUser: () => myId);
    final c = make(debounce: const Duration(seconds: 5), gap: const Duration(seconds: 5), cache: cache);
    await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1', lastSeq: 5)]);
    final g = gate(RoomBucket.people);
    final pending = c.load(RoomBucket.people);
    hub.controller.add(ev('p1', 6, kind: 'D'));
    await settle();
    g.complete(BuddyOk(RoomsPage(items: [roomOf(roomId: 'p1', lastSeq: 5)], raw: [roomJson(roomId: 'p1', lastSeq: 5)])));
    await pending;
    await settle();
    expect(c.people.items.single.lastSeq, 6);
    expect(c.people.items.single.unread, 1);
    expect(await cache.loadRooms(RoomBucket.people), isNull);
  });

  group('M1 follow-up loads are bounded', () {
    testWidgets('storm of 50 msgs/s for 60 s on three buckets, fake clock', (t) async {
      {
        final c = Get.put(RoomsController(api: api, transport: hub, myId: () => myId));
        api.pages[RoomBucket.people] = BuddyOk(RoomsPage(items: [roomOf(roomId: 'p1')]));
        api.pages[RoomBucket.trips] = BuddyOk(RoomsPage(items: [trip()]));
        api.pages[RoomBucket.requests] = BuddyOk(RoomsPage(items: [roomOf(roomId: 'q1', status: 'Request', iStarted: false)]));
        for (final b in [RoomBucket.people, RoomBucket.trips, RoomBucket.requests]) {
          c.load(b);
        }
        await t.pump();
        final before = api.roomsCalls;
        var seq = 1;
        for (var ms = 0; ms < 60000; ms += 20) {
          hub.controller.add(switch (seq % 3) {
            0 => ev('p1', seq, kind: 'D'),
            1 => ev('t1', seq),
            _ => DmMessageEvent(roomId: 'q1', kind: 'D', roomStatus: 'Request', message: msgOf(seq)),
          });
          seq++;
          await t.pump(const Duration(milliseconds: 20));
        }
        final loads = api.roomsCalls - before;
        expect(loads, greaterThan(0));
        // Per bucket: first load after the 1.5 s debounce, then at least 5 s apart: 1 + floor(58.5 / 5) = 12; the unbounded code made about 120.
        expect(loads, lessThanOrEqualTo(3 * 12));
        c.onClose();
      }
    });

    test('an event for an unknown room still loads once, then waits the gap', () async {
      final c = make(debounce: const Duration(milliseconds: 20), gap: const Duration(milliseconds: 200));
      await loaded(c, RoomBucket.people, []);
      final before = api.roomsCalls;
      hub.controller.add(ev('new', 1, kind: 'D'));
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(api.roomsCalls, before + 1);
      hub.controller.add(ev('new', 2, kind: 'D'));
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(api.roomsCalls, before + 1);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(api.roomsCalls, before + 2);
    });
  });

  group('M2 partial read from another device', () {
    test('a direct room takes its unread from the event, header drops by the same', () async {
      final c = make();
      await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1', unread: 3, lastSeq: 9)]);
      hub.controller.add(const DmUnreadEvent(ChatUnread(people: 3, trips: 0, requests: 0, total: 3)));
      await settle();
      final before = api.roomsCalls;
      hub.controller.add(const DmSelfReadEvent(roomId: 'p1', seq: 5, unread: 1));
      await settle();
      expect(c.people.items.single.unread, 1);
      expect(c.unread.value.people, 1);
      expect(c.unread.value.total, 1);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(api.roomsCalls, before);
    });

    test('a trip room takes its unread from the event too, no reload', () async {
      final c = make();
      await loaded(c, RoomBucket.trips, [roomOf(roomId: 't1', kind: 'T', unread: 3, lastSeq: 9, trip: {'tripId': 'x', 'title': 'M'})]);
      final before = api.roomsCalls;
      hub.controller.add(const DmSelfReadEvent(roomId: 't1', seq: 5, unread: 1));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(c.trips.items.single.unread, 1);
      expect(api.roomsCalls, before);
    });
  });

  group('E1 a read up to the local top with events lost', () {
    test('the event unread wins, header follows, tray stays, the list reloads', () async {
      final tray = _Tray();
      final c = make(tray: tray);
      await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1', unread: 3, lastSeq: 5)]);
      hub.controller.add(const DmUnreadEvent(ChatUnread(people: 3, trips: 0, requests: 0, total: 3)));
      await settle();
      final before = api.roomsCalls;
      hub.controller.add(const DmSelfReadEvent(roomId: 'p1', seq: 5, unread: 2));
      await settle();
      expect(c.people.items.single.unread, 2);
      expect(c.unread.value.people, 2);
      expect(tray.cancelled, isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(api.roomsCalls, before + 1);
    });

    test('a trip read whose event unread is 0 clears the row and the tray', () async {
      final tray = _Tray();
      final c = make(tray: tray);
      await loaded(c, RoomBucket.trips, [trip(lastSeq: 9)]);
      hub.controller.add(ev('t1', 10));
      await settle();
      hub.controller.add(const DmSelfReadEvent(roomId: 't1', seq: 5, unread: 0));
      await settle();
      expect(c.trips.items.single.unread, 0);
      expect(tray.cancelled, ['t1']);
    });
  });

  group('E2 debounce and gap', () {
    testWidgets('first load after the debounce, follow-up at the gap, another after quiet time', (t) async {
      final c = Get.put(RoomsController(api: api, transport: hub, myId: () => myId));
      api.pages[RoomBucket.people] = BuddyOk(RoomsPage(items: []));
      c.load(RoomBucket.people);
      await t.pump();
      var before = api.roomsCalls;
      hub.controller.add(ev('n1', 1, kind: 'D'));
      await t.pump(const Duration(milliseconds: 1600));
      expect(api.roomsCalls, before + 1);
      await t.pump(const Duration(seconds: 1));
      hub.controller.add(ev('n2', 1, kind: 'D'));
      for (var ms = 0; ms < 5300; ms += 100) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(api.roomsCalls, before + 2);
      await t.pump(const Duration(seconds: 30));
      before = api.roomsCalls;
      hub.controller.add(ev('n3', 1, kind: 'D'));
      await t.pump(const Duration(milliseconds: 1600));
      expect(api.roomsCalls, before + 1);
      c.onClose();
    });
  });

  test('E3: a snapshot with the same lastSeq brings its lock and keeps the local unread', () async {
    final c = make();
    await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1', unread: 2, lastSeq: 5), roomOf(roomId: 'p2', lastSeq: 1)]);
    final g = gate(RoomBucket.people);
    final pending = c.load(RoomBucket.people);
    hub.controller.add(ev('p2', 2, kind: 'D'));
    await settle();
    g.complete(BuddyOk(page([roomOf(roomId: 'p1', lastSeq: 5, lock: 'plus', preview: 'fresh'), roomOf(roomId: 'p2', lastSeq: 1)])));
    await pending;
    final p1 = c.people.items.firstWhere((r) => r.roomId == 'p1');
    expect(p1.lock, 'plus');
    expect(p1.preview, 'fresh');
    expect(p1.unread, 2);
  });

  group('E4 hydrate', () {
    test('a room removed before the cache paint does not come back', () async {
      final cache = ChatListCache(box: MemoryOutingBox(), currentUser: () => myId);
      await cache.saveRooms(RoomBucket.people, [roomJson(roomId: 'p1'), roomJson(roomId: 'p2')], null, ChatUnread.zero);
      final c = make(cache: cache);
      c.removeRoom('p1');
      await c.hydrate();
      expect(c.people.items.map((r) => r.roomId).contains('p1'), isFalse);
    });

    test('a list that already had local events is not painted from the cache', () async {
      final cache = ChatListCache(box: MemoryOutingBox(), currentUser: () => myId);
      await cache.saveRooms(RoomBucket.people, [roomJson(roomId: 'p1')], null, ChatUnread.zero);
      final c = make(cache: cache);
      c.removeRoom('zz');
      await c.hydrate();
      expect(c.people.items, isEmpty);
    });
  });

  group('E5 clear', () {
    test('events, tombstones and touched marks do not leak into the next session', () async {
      final cache = ChatListCache(box: MemoryOutingBox(), currentUser: () => myId);
      await cache.saveRooms(RoomBucket.people, [roomJson(roomId: 'p1'), roomJson(roomId: 'p2')], null, ChatUnread.zero);
      final c = make(cache: cache);
      await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1'), roomOf(roomId: 'p2')]);
      hub.controller.add(const DmRoomChangedEvent(roomId: 'p2', status: 'Active', lock: 'plus'));
      await settle();
      c.removeRoom('p1');
      expect(c.people.events, greaterThan(0));
      expect(c.people.removed, isNotEmpty);
      expect(c.people.touched, isNotEmpty);
      c.clear();
      expect(c.people.events, 0);
      expect(c.people.removed, isEmpty);
      expect(c.people.touched, isEmpty);
      await c.hydrate();
      expect(c.people.items.map((r) => r.roomId), ['p1', 'p2']);
    });

    test('a response of the old session is still dropped', () async {
      final c = make();
      final g = gate(RoomBucket.people);
      final pending = c.load(RoomBucket.people);
      c.clear();
      g.complete(BuddyOk(page([roomOf(roomId: 'p1')])));
      await pending;
      expect(c.people.items, isEmpty);
      expect(c.people.state.value, RoomsLoad.idle);
    });
  });

  test('L2: a partial read keeps the tray, a full read clears it', () async {
    final tray = _Tray();
    final c = make(tray: tray);
    await loaded(c, RoomBucket.trips, [trip(lastSeq: 2)]);
    hub.controller.add(ev('t1', 6));
    hub.controller.add(ev('t1', 7));
    await settle();
    hub.controller.add(const DmSelfReadEvent(roomId: 't1', seq: 5, unread: 2));
    await settle();
    expect(tray.cancelled, isEmpty);
    hub.controller.add(const DmSelfReadEvent(roomId: 't1', seq: 7, unread: 0));
    await settle();
    expect(tray.cancelled, ['t1']);
  });

  test('L3: cap eviction marks the row uncertain and asks the server once', () async {
    final old = RoomsController.trackCap;
    RoomsController.trackCap = 2;
    addTearDown(() => RoomsController.trackCap = old);
    final c = make(gap: const Duration(milliseconds: 500));
    await loaded(c, RoomBucket.trips, [trip()]);
    final before = api.roomsCalls;
    for (var s = 1; s <= 6; s++) {
      hub.controller.add(ev('t1', s));
    }
    await settle();
    expect(api.roomsCalls, before);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(api.roomsCalls, before + 1);
    hub.controller.add(ev('t1', 1));
    hub.controller.add(ev('t1', 2));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(api.roomsCalls, before + 1);
  });
}
