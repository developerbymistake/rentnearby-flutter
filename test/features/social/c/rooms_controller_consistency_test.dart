import 'dart:async';

import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/c/chat/chat_criteria.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/open_room_tracker.dart';
import 'package:bakhli/features/social/c/chat/rooms_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'chat_fakes.dart';

class _Api extends FakeChatApi {
  final gates = <String, Completer<BuddyResult<RoomsPage>>>{};

  @override
  Future<BuddyResult<RoomsPage>> rooms(String bucket, {String? cursor, ChatCriteria query = ChatCriteria.none}) {
    final g = gates.remove(bucket);
    if (g != null) return g.future;
    return super.rooms(bucket, cursor: cursor, query: query);
  }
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

  RoomsController make() => Get.put(RoomsController(api: api, transport: hub, myId: () => myId, reloadDebounce: const Duration(seconds: 30), followUpGap: const Duration(seconds: 30)));

  Future<void> loaded(RoomsController c, String bucket, List<ChatRoomModel> items, {ChatUnread unread = ChatUnread.zero, String? cursor}) async {
    api.pages[bucket] = BuddyOk(RoomsPage(items: items, unread: unread, nextCursor: cursor));
    await c.load(bucket);
  }

  Completer<BuddyResult<RoomsPage>> gate(String bucket) => api.gates[bucket] = Completer<BuddyResult<RoomsPage>>();

  ChatRoomModel tripRow({String id = 't1', int lastSeq = 0, int unread = 0, String title = 'Manali', bool muted = false, String lock = 'none', String status = 'Active'}) =>
      ChatRoomModel.fromJson(roomJson(roomId: id, kind: 'T', lastSeq: lastSeq, unread: unread, muted: muted, lock: lock, status: status, trip: {'tripId': 'x', 'title': title}));

  ChatRoomModel direct({String id = 'p1', int lastSeq = 0, int unread = 0, bool muted = false, String lock = 'none', String? preview}) =>
      ChatRoomModel.fromJson(roomJson(roomId: id, lastSeq: lastSeq, unread: unread, muted: muted, lock: lock, preview: preview));

  ChatRoomModel request({String id = 'q1', int lastSeq = 0, int unread = 0}) =>
      ChatRoomModel.fromJson(roomJson(roomId: id, status: 'Request', iStarted: false, lastSeq: lastSeq, unread: unread));

  DmMessageEvent msg(String id, int seq, {String kind = 'D', String status = 'Active'}) => DmMessageEvent(roomId: id, kind: kind, roomStatus: status, message: msgOf(seq));

  int sum(RoomsList l) => l.items.fold(0, (a, r) => a + r.unread);

  void expectHeaderIsRows(RoomsController c) {
    expect(c.unread.value.people, sum(c.people), reason: 'people');
    expect(c.unread.value.trips, sum(c.trips), reason: 'trips');
    expect(c.unread.value.requests, sum(c.requests), reason: 'requests');
    expect(c.unread.value.total, sum(c.people) + sum(c.trips) + sum(c.requests), reason: 'total');
  }

  group('A1 a touched room takes the snapshot static fields', () {
    test('same lastSeq: snapshot title and mute win, the lock event made after the load began stays', () async {
      final c = make();
      await loaded(c, RoomBucket.trips, [tripRow(unread: 2, lastSeq: 5)]);
      final g = gate(RoomBucket.trips);
      final pending = c.load(RoomBucket.trips);
      hub.controller.add(const DmRoomChangedEvent(roomId: 't1', status: 'Active', lock: 'plus'));
      await settle();
      g.complete(BuddyOk(RoomsPage(items: [tripRow(lastSeq: 5, title: 'Manali 2', muted: true)])));
      await pending;
      final r = c.trips.items.single;
      expect(r.title, 'Manali 2');
      expect(r.muted, isTrue);
      expect(r.lock, 'plus');
      expect(r.unread, 2);
    });

    test('local lastSeq newer: snapshot static fields, local counters and preview', () async {
      final c = make();
      await loaded(c, RoomBucket.people, [direct(lastSeq: 5, preview: 'old')]);
      final g = gate(RoomBucket.people);
      final pending = c.load(RoomBucket.people);
      hub.controller.add(msg('p1', 6));
      hub.controller.add(const DmRoomChangedEvent(roomId: 'p1', status: 'Active', lock: 'plus'));
      await settle();
      g.complete(BuddyOk(RoomsPage(items: [direct(lastSeq: 5, muted: true, lock: 'none', preview: 'old')])));
      await pending;
      final r = c.people.items.single;
      expect(r.muted, isTrue);
      expect(r.lock, 'plus');
      expect(r.lastSeq, 6);
      expect(r.unread, 1);
      expect(r.preview, 'Hi');
    });

    test('a field no local event touched after the load began comes from the snapshot, also on a newer local row', () async {
      final c = make();
      await loaded(c, RoomBucket.people, [direct(lastSeq: 5)]);
      final g = gate(RoomBucket.people);
      final pending = c.load(RoomBucket.people);
      hub.controller.add(msg('p1', 6));
      await settle();
      g.complete(BuddyOk(RoomsPage(items: [direct(lastSeq: 5, muted: true, lock: 'plus')])));
      await pending;
      expect(c.people.items.single.muted, isTrue);
      expect(c.people.items.single.lock, 'plus');
      expect(c.people.items.single.lastSeq, 6);
    });

    test('a lock change from before the load began is not held against the snapshot, and the follow-up load clears the marks', () async {
      final c = make();
      await loaded(c, RoomBucket.people, [direct()]);
      hub.controller.add(const DmRoomChangedEvent(roomId: 'p1', status: 'Active', lock: 'plus'));
      await settle();
      expect(c.people.touchedFields, isNotEmpty);
      await loaded(c, RoomBucket.people, [direct(lock: 'none', muted: true)]);
      expect(c.people.items.single.lock, 'none');
      expect(c.people.items.single.muted, isTrue);
      expect(c.people.touchedFields, isEmpty);
    });

    test('a refetched row (server row) made during the load stays whole', () async {
      final c = make();
      await loaded(c, RoomBucket.people, [direct(lastSeq: 5)]);
      api.roomResult = BuddyOk(direct(lastSeq: 5, lock: 'plus', muted: true));
      final g = gate(RoomBucket.people);
      final pending = c.load(RoomBucket.people);
      hub.controller.add(const DmRoomRefreshEvent(roomId: 'p1'));
      await settle();
      g.complete(BuddyOk(RoomsPage(items: [direct(lastSeq: 5)])));
      await pending;
      expect(c.people.items.single.lock, 'plus');
      expect(c.people.items.single.muted, isTrue);
    });
  });

  group('A2 the header is the sum of the rows of a fully loaded bucket', () {
    Future<RoomsController> three() async {
      final c = make();
      await loaded(c, RoomBucket.people, [direct(id: 'p1', lastSeq: 1), direct(id: 'p2', lastSeq: 1, unread: 1)], unread: const ChatUnread(people: 1, trips: 0, requests: 0, total: 1));
      await loaded(c, RoomBucket.trips, [tripRow(lastSeq: 1)]);
      await loaded(c, RoomBucket.requests, [request(lastSeq: 1)]);
      return c;
    }

    test('in-order message, no wait for the server DmUnread, in every bucket', () async {
      final c = await three();
      hub.controller.add(msg('p1', 2));
      hub.controller.add(msg('t1', 2, kind: 'T'));
      hub.controller.add(msg('q1', 2, status: 'Request'));
      await settle();
      expect(c.unread.value.people, 2);
      expect(c.unread.value.trips, 1);
      expect(c.unread.value.requests, 1);
      expectHeaderIsRows(c);
    });

    test('out-of-order message below the top counts once and the header follows', () async {
      final c = await three();
      hub.controller.add(msg('p1', 5));
      hub.controller.add(msg('p1', 3));
      hub.controller.add(msg('p1', 3));
      await settle();
      expect(c.people.items.firstWhere((r) => r.roomId == 'p1').unread, 2);
      expectHeaderIsRows(c);
    });

    test('partial read, full read', () async {
      final c = await three();
      for (final s in [2, 3, 4]) {
        hub.controller.add(msg('p1', s));
      }
      await settle();
      expectHeaderIsRows(c);
      c.applyRead('p1', 3);
      expectHeaderIsRows(c);
      expect(c.unread.value.people, 2);
      c.applyRead('p1', 4);
      c.applyRead('p2', 1);
      expectHeaderIsRows(c);
      expect(c.unread.value.total, 0);
    });

    test('delete room', () async {
      final c = await three();
      hub.controller.add(msg('p1', 2));
      await settle();
      expect(await c.deleteRoom('p2'), isTrue);
      expectHeaderIsRows(c);
      expect(c.unread.value.people, 1);
      expect(await c.deleteRoom('p1'), isTrue);
      expect(c.unread.value.total, 0);
    });

    test('snapshot merge with an event during the load', () async {
      final c = await three();
      final g = gate(RoomBucket.people);
      final pending = c.load(RoomBucket.people);
      hub.controller.add(msg('p1', 2));
      await settle();
      g.complete(BuddyOk(RoomsPage(items: [direct(id: 'p1', lastSeq: 1), direct(id: 'p2', lastSeq: 1, unread: 1)], unread: const ChatUnread(people: 1, trips: 0, requests: 0, total: 1))));
      await pending;
      expect(c.people.items.firstWhere((r) => r.roomId == 'p1').unread, 1);
      expectHeaderIsRows(c);
    });

    test('a bucket with more pages keeps the server value plus the local delta', () async {
      final c = make();
      await loaded(c, RoomBucket.people, [direct(id: 'p1', lastSeq: 1)], unread: const ChatUnread(people: 7, trips: 0, requests: 0, total: 7), cursor: 'next');
      hub.controller.add(msg('p1', 2));
      await settle();
      expect(c.unread.value.people, 8);
      expect(c.unread.value.total, 8);
      c.applyRead('p1', 2);
      expect(c.unread.value.people, 7);
      hub.controller.add(msg('p1', 3));
      await settle();
      expect(await c.deleteRoom('p1'), isTrue);
      expect(c.unread.value.people, 7);
    });

    test('a stale DmUnread does not overwrite the rows of a fully loaded bucket and one reload settles it', () async {
      final c = await three();
      hub.controller.add(msg('p1', 2));
      await settle();
      c.applyRead('p1', 2);
      c.applyRead('p2', 1);
      expect(c.unread.value.people, 0);
      hub.controller.add(const DmUnreadEvent(ChatUnread(people: 2, trips: 0, requests: 0, total: 2)));
      await settle();
      expect(c.unread.value.people, 0);
      expect(c.unread.value.total, 0);
    });

    test('a DmUnread for a bucket that is not fully loaded is taken as it is', () async {
      final c = make();
      await loaded(c, RoomBucket.people, [direct(id: 'p1', lastSeq: 1)], cursor: 'next');
      hub.controller.add(const DmUnreadEvent(ChatUnread(people: 9, trips: 0, requests: 0, total: 9)));
      await settle();
      expect(c.unread.value.people, 9);
    });
  });
}
