import 'dart:async';

import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/c/chat/chat_criteria.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/open_room_tracker.dart';
import 'package:bakhli/features/social/c/chat/rooms_controller.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/widgets/tab_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'chat_fakes.dart';
import 'plus_fakes.dart';

class _CountingApi extends FakeChatApi {
  int roomsCalls = 0;
  Completer<BuddyResult<RoomsPage>>? gate;
  Completer<BuddyResult<ChatRoomModel>>? roomGate;

  @override
  Future<BuddyResult<ChatRoomModel>> room(String roomId) {
    final g = roomGate;
    return g != null ? g.future : super.room(roomId);
  }

  @override
  Future<BuddyResult<RoomsPage>> rooms(String bucket, {String? cursor, ChatCriteria query = ChatCriteria.none}) {
    roomsCalls++;
    final g = gate;
    if (g != null) return g.future;
    return super.rooms(bucket, cursor: cursor, query: query);
  }
}

class _GatedMeApi extends SocialMeApi {
  _GatedMeApi(this.gate);

  final Completer<BuddyResult<SocialMe>> gate;

  @override
  Future<BuddyResult<SocialMe>> me() => gate.future;
}

class _Tray implements TrayCleaner {
  final cancelled = <String>[];

  @override
  void cancelRoom(String roomId) => cancelled.add(roomId);
}

void main() {
  late _CountingApi api;
  late FakeTransport hub;

  setUp(() {
    api = _CountingApi();
    hub = FakeTransport();
    OpenRoomTracker.clear();
  });
  tearDown(Get.reset);

  RoomsController make({Duration debounce = const Duration(milliseconds: 40), TrayCleaner? tray}) =>
      Get.put(RoomsController(api: api, transport: hub, myId: () => myId, reloadDebounce: debounce, tray: tray));

  Future<void> loaded(RoomsController c, String bucket, List<ChatRoomModel> items, {ChatUnread unread = ChatUnread.zero}) async {
    api.pages[bucket] = BuddyOk(RoomsPage(items: items, unread: unread));
    await c.load(bucket);
  }

  test('a stale /social/me answer never overwrites a newer DmUnread', () async {
    final gate = Completer<BuddyResult<SocialMe>>();
    final me = Get.put(SocialMeController(api: _GatedMeApi(gate)));
    make();
    hub.controller.add(const DmUnreadEvent(ChatUnread(people: 4, trips: 0, requests: 0, total: 4)));
    await settle();
    gate.complete(BuddyOk(freeLimits().copyWith(chatUnread: const ChatUnread(people: 3, trips: 0, requests: 0, total: 3))));
    await settle();
    expect(me.me.value!.chatUnread.total, 4);
  });

  test('a late list answer never overwrites a newer DmUnread', () async {
    final c = make();
    api.gate = Completer<BuddyResult<RoomsPage>>();
    final pending = c.load(RoomBucket.people);
    hub.controller.add(const DmUnreadEvent(ChatUnread(people: 4, trips: 0, requests: 0, total: 4)));
    await settle();
    api.gate!.complete(BuddyOk(RoomsPage(items: [roomOf(roomId: 'p1')], unread: const ChatUnread(people: 3, trips: 0, requests: 0, total: 3))));
    await pending;
    expect(c.unread.value.total, 4);
    expect(c.people.items.single.roomId, 'p1');
  });

  test('a duplicate DmMessage seq counts once', () async {
    final c = make();
    await loaded(c, RoomBucket.trips, [roomOf(roomId: 't1', kind: 'T', trip: {'tripId': 'x', 'title': 'Manali'})]);
    final e = DmMessageEvent(roomId: 't1', kind: 'T', roomStatus: 'Active', message: msgOf(5, senderName: 'Rohan M.'));
    hub.controller.add(e);
    hub.controller.add(e);
    await settle();
    expect(c.trips.items.single.unread, 1);
    expect(c.unread.value.trips, 1);
    expect(c.unread.value.total, 1);
  });

  DmMessageEvent ev(String id, int seq, {String kind = 'T'}) => DmMessageEvent(roomId: id, kind: kind, roomStatus: 'Active', message: msgOf(seq));

  ChatRoomModel tripRoom({int lastSeq = 0}) => roomOf(roomId: 't1', kind: 'T', lastSeq: lastSeq, trip: {'tripId': 'x', 'title': 'Manali'});

  test('out-of-order older unread seq counts once, its duplicate and a covered seq never', () async {
    final c = make();
    await loaded(c, RoomBucket.trips, [tripRoom(lastSeq: 2)]);
    hub.controller.add(ev('t1', 5));
    hub.controller.add(ev('t1', 4));
    hub.controller.add(ev('t1', 4));
    hub.controller.add(ev('t1', 5));
    hub.controller.add(ev('t1', 2));
    await settle();
    final row = c.trips.items.single;
    expect(row.unread, 2);
    expect(row.lastSeq, 5);
    expect(c.unread.value.trips, 2);
    expect(c.unread.value.total, 2);
    expect(c.trips.items.fold<int>(0, (s, r) => s + r.unread), c.unread.value.total);
  });

  test('a seq at or below lastReadSeq never counts, also after a read', () async {
    final c = make();
    await loaded(c, RoomBucket.trips, [tripRoom(lastSeq: 2)]);
    hub.controller.add(ev('t1', 5));
    hub.controller.add(ev('t1', 3));
    await settle();
    expect(c.trips.items.single.unread, 2);
    c.applyRead('t1', 5);
    expect(c.trips.items.single.unread, 0);
    hub.controller.add(ev('t1', 4));
    hub.controller.add(ev('t1', 5));
    await settle();
    expect(c.trips.items.single.unread, 0);
    hub.controller.add(ev('t1', 6));
    await settle();
    expect(c.trips.items.single.unread, 1);
  });

  test('a reload resets the counted seqs to the server row', () async {
    final c = make();
    await loaded(c, RoomBucket.trips, [tripRoom(lastSeq: 2)]);
    hub.controller.add(ev('t1', 5));
    await settle();
    await loaded(c, RoomBucket.trips, [roomOf(roomId: 't1', kind: 'T', lastSeq: 5, unread: 3, trip: {'tripId': 'x', 'title': 'Manali'})]);
    hub.controller.add(ev('t1', 4));
    hub.controller.add(ev('t1', 6));
    await settle();
    expect(c.trips.items.single.unread, 4);
  });

  test('a direct room counts an out-of-order older seq once', () async {
    final c = make();
    await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1', lastSeq: 1)]);
    hub.controller.add(ev('p1', 4, kind: 'D'));
    hub.controller.add(ev('p1', 3, kind: 'D'));
    hub.controller.add(ev('p1', 3, kind: 'D'));
    await settle();
    expect(c.people.items.single.unread, 2);
  });

  test('a tiny cap moves the base up: no double count, replays of evicted seqs stay uncounted', () async {
    final old = RoomsController.trackCap;
    RoomsController.trackCap = 3;
    addTearDown(() => RoomsController.trackCap = old);
    final c = make();
    await loaded(c, RoomBucket.trips, [tripRoom()]);
    for (var s = 1; s <= 10; s++) {
      hub.controller.add(ev('t1', s));
      hub.controller.add(ev('t1', s));
    }
    await settle();
    expect(c.trackedCount(c.trips, 't1'), 3);
    expect(c.trips.items.single.unread, 10);
    expect(c.unread.value.trips, 10);
    for (final s in [1, 5, 7, 10]) {
      hub.controller.add(ev('t1', s));
    }
    await settle();
    expect(c.trips.items.single.unread, 10);
    expect(c.unread.value.trips, 10);
  });

  test('D1: a partial read from another device clears only the seqs it covers', () async {
    final c = make();
    await loaded(c, RoomBucket.trips, [tripRoom(lastSeq: 2)]);
    hub.controller.add(ev('t1', 6));
    hub.controller.add(ev('t1', 7));
    await settle();
    hub.controller.add(const DmSelfReadEvent(roomId: 't1', seq: 5, unread: 2));
    await settle();
    expect(c.trips.items.single.unread, 2);
    expect(c.unread.value.trips, 2);
    hub.controller.add(ev('t1', 6));
    await settle();
    expect(c.trips.items.single.unread, 2);
    c.applyRead('t1', 6);
    expect(c.trips.items.single.unread, 1);
    expect(c.unread.value.trips, 1);
    c.applyRead('t1', 7);
    expect(c.trips.items.single.unread, 0);
    expect(c.unread.value.trips, 0);
  });

  test('D1: a partial read below what the row can prove asks the server instead of guessing', () async {
    final c = make(debounce: const Duration(milliseconds: 30));
    await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1', unread: 3, lastSeq: 9)]);
    final before = api.roomsCalls;
    c.applyRead('p1', 5);
    expect(c.people.items.single.unread, 3);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(api.roomsCalls, before + 1);
  });

  test('D2: a trip room only in the found list bumps the header once', () async {
    final c = make();
    await loaded(c, RoomBucket.trips, []);
    api.pages[RoomBucket.trips] = BuddyOk(RoomsPage(items: [tripRoom(lastSeq: 2)]));
    c.setCriteria(const ChatCriteria(q: 'Manali'), {RoomBucket.trips});
    await settle();
    expect(c.foundTrips.items.single.roomId, 't1');
    hub.controller.add(ev('t1', 3));
    hub.controller.add(ev('t1', 3));
    await settle();
    expect(c.foundTrips.items.single.unread, 1);
    expect(c.unread.value.trips, 1);
    expect(c.unread.value.total, 1);
  });

  test('D2: a trip room in both lists bumps the header once', () async {
    final c = make();
    await loaded(c, RoomBucket.trips, [tripRoom(lastSeq: 2)]);
    c.setCriteria(const ChatCriteria(q: 'Manali'), {RoomBucket.trips});
    await settle();
    hub.controller.add(ev('t1', 3));
    await settle();
    expect(c.trips.items.single.unread, 1);
    expect(c.foundTrips.items.single.unread, 1);
    expect(c.unread.value.trips, 1);
    expect(c.unread.value.total, 1);
  });

  test('D3: an event during a reload is not lost, the row converges', () async {
    final c = make(debounce: const Duration(milliseconds: 30));
    await loaded(c, RoomBucket.trips, [tripRoom(lastSeq: 5)]);
    api.gate = Completer<BuddyResult<RoomsPage>>();
    final pending = c.load(RoomBucket.trips);
    hub.controller.add(ev('t1', 6));
    await settle();
    expect(c.trips.items.single.unread, 1);
    final gate = api.gate!;
    api.gate = null;
    api.pages[RoomBucket.trips] = BuddyOk(RoomsPage(items: [tripRoom(lastSeq: 6).copyWith(unread: 1)], unread: const ChatUnread(people: 0, trips: 1, requests: 0, total: 1)));
    gate.complete(BuddyOk(RoomsPage(items: [tripRoom(lastSeq: 5)])));
    await pending;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(c.trips.items.single.lastSeq, 6);
    expect(c.trips.items.single.unread, 1);
    expect(c.unread.value.trips, 1);
  });

  test('header equals the sum of rows for people, requests and a found-only row after messages and a read', () async {
    final c = make();
    await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1', lastSeq: 1)]);
    hub.controller.add(ev('p1', 2, kind: 'D'));
    hub.controller.add(ev('p1', 3, kind: 'D'));
    await settle();
    hub.controller.add(const DmUnreadEvent(ChatUnread(people: 2, trips: 0, requests: 0, total: 2)));
    await settle();
    expect(c.people.items.fold<int>(0, (s, r) => s + r.unread), c.unread.value.people);
    c.applyRead('p1', 2);
    expect(c.people.items.single.unread, 1);
    expect(c.unread.value.people, 1);
    c.applyRead('p1', 3);
    expect(c.unread.value.people, 0);
    expect(c.unread.value.total, 0);
  });

  test('a system line never bumps the row or the total', () async {
    final c = make();
    await loaded(c, RoomBucket.trips, [roomOf(roomId: 't1', kind: 'T', trip: {'tripId': 'x', 'title': 'Manali'})]);
    hub.controller.add(DmMessageEvent(roomId: 't1', kind: 'T', roomStatus: 'Active', message: msgOf(3, sender: myId, system: 'joined', text: 'You joined')));
    hub.controller.add(DmMessageEvent(roomId: 't1', kind: 'T', roomStatus: 'Active', message: msgOf(4, system: 'joined', text: 'Asha joined')));
    await settle();
    expect(c.trips.items.single.unread, 0);
    expect(c.trips.items.single.lastSeq, 4);
    expect(c.unread.value.total, 0);
  });

  test('read lowers the total and the bucket at once', () async {
    final c = make();
    await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1', unread: 3, lastSeq: 9)]);
    hub.controller.add(const DmUnreadEvent(ChatUnread(people: 3, trips: 1, requests: 0, total: 4)));
    await settle();
    c.applyRead('p1', 9);
    expect(c.people.items.single.unread, 0);
    expect(c.unread.value.people, 0);
    expect(c.unread.value.total, 1);
    c.applyRead('p1', 9);
    expect(c.unread.value.total, 1);
  });

  test('a read on another device lowers the row and clears the tray', () async {
    final tray = _Tray();
    final c = make(tray: tray);
    await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1', unread: 2, lastSeq: 6)]);
    hub.controller.add(const DmUnreadEvent(ChatUnread(people: 2, trips: 0, requests: 0, total: 2)));
    hub.controller.add(const DmSelfReadEvent(roomId: 'p1', seq: 6, unread: 0));
    await settle();
    expect(c.people.items.single.unread, 0);
    expect(c.unread.value.total, 0);
    expect(tray.cancelled, ['p1']);
  });

  test('a room change without a lock refetches that room and keeps the lock', () async {
    final c = make();
    await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1', lock: 'plus', canSend: false), roomOf(roomId: 'p2')]);
    api.roomResult = BuddyOk(roomOf(roomId: 'p1', lock: 'plus', canSend: false, preview: 'fresh'));
    hub.controller.add(const DmRoomChangedEvent(roomId: 'p1', status: 'Active', lock: null));
    expect(c.people.items.first.lock, 'plus');
    await settle();
    expect(api.roomCalls, 1);
    final row = c.people.items.firstWhere((r) => r.roomId == 'p1');
    expect(row.lock, 'plus');
    expect(row.canSend, isFalse);
    expect(row.preview, 'fresh');
    expect(api.roomsCalls, 1);
  });

  test('a refresh event refetches one row only', () async {
    final c = make();
    await loaded(c, RoomBucket.people, [roomOf(roomId: 'p1'), roomOf(roomId: 'p2')]);
    api.roomResult = BuddyOk(roomOf(roomId: 'p2', preview: 'changed'));
    hub.controller.add(const DmRoomRefreshEvent(roomId: 'p2'));
    await settle();
    expect(api.roomCalls, 1);
    expect(c.people.items.firstWhere((r) => r.roomId == 'p2').preview, 'changed');
    expect(c.people.items.firstWhere((r) => r.roomId == 'p1').preview, isNot('changed'));
  });

  test('30 messages of an unknown room cause one debounced list reload', () async {
    final c = make(debounce: const Duration(milliseconds: 60));
    await loaded(c, RoomBucket.people, []);
    final before = api.roomsCalls;
    for (var i = 1; i <= 30; i++) {
      hub.controller.add(DmMessageEvent(roomId: 'new', kind: 'D', roomStatus: 'Active', message: msgOf(i)));
    }
    await settle();
    expect(api.roomsCalls, before);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(api.roomsCalls, before + 1);
  });

  test('a reconnect refreshes every loaded list, an untouched one stays idle', () async {
    final c = make();
    await loaded(c, RoomBucket.people, []);
    await loaded(c, RoomBucket.trips, []);
    api.pages[RoomBucket.trips] = BuddyOk(RoomsPage(items: [roomOf(roomId: 't1', kind: 'T', trip: {'tripId': 'x', 'title': 'Manali'})], unread: ChatUnread.zero));
    final before = api.roomsCalls;
    hub.controller.add(const DmReconnectedEvent());
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(api.roomsCalls, before + 2);
    expect(c.trips.items.single.roomId, 't1');
    expect(c.requests.state.value, RoomsLoad.idle);
  });

  test('a resync delay replaces an earlier plain timer and is never shortened by events', () async {
    final c = make(debounce: const Duration(milliseconds: 40));
    await loaded(c, RoomBucket.people, []);
    final before = api.roomsCalls;
    hub.controller.add(DmMessageEvent(roomId: 'new', kind: 'D', roomStatus: 'Active', message: msgOf(1)));
    hub.controller.add(const DmResyncEvent(reason: 'overflow', retryAfterMs: 300));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    hub.controller.add(DmMessageEvent(roomId: 'new', kind: 'D', roomStatus: 'Active', message: msgOf(2)));
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(api.roomsCalls, before);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(api.roomsCalls, before + 1);
  });

  test('a room answer after clear() never schedules a reload', () async {
    final c = make(debounce: const Duration(milliseconds: 20));
    final gate = Completer<BuddyResult<ChatRoomModel>>();
    api.roomGate = gate;
    hub.controller.add(const DmRoomRefreshEvent(roomId: 'x'));
    await settle();
    c.clear();
    gate.complete(BuddyOk(roomOf(roomId: 'x')));
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(api.roomsCalls, 0);
  });

  testWidgets('the header badge reacts when the controller registers late', (t) async {
    await t.pumpWidget(const GetMaterialApp(home: Scaffold(body: Center(child: TabHeaderIcons()))));
    expect(find.text('2'), findsNothing);
    final c = make();
    await t.pump();
    c.unread.value = const ChatUnread(people: 2, trips: 0, requests: 0, total: 2);
    await t.pump();
    expect(find.text('2'), findsOneWidget);
  });
}
