import 'dart:async';

import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/c/chat/chat_criteria.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/open_room_tracker.dart';
import 'package:bakhli/features/social/c/chat/rooms_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'chat_fakes.dart';

const _unread = ChatCriteria(unread: true);
const _people = {RoomBucket.people};

/// The server's filtered pages: the cursor is the page number; a gate holds the answer of one search back.
class _Api extends FakeChatApi {
  final List<List<ChatRoomModel>> found = [];
  final Map<String, Completer<void>> gates = {};
  final List<String?> cursors = [];
  bool failing = false;

  @override
  Future<BuddyResult<RoomsPage>> rooms(String bucket, {String? cursor, ChatCriteria query = ChatCriteria.none}) async {
    if (query.isNone) return const BuddyOk(RoomsPage(items: []));
    cursors.add(cursor);
    if (query.q.isNotEmpty) {
      await gates[query.q]?.future;
      return BuddyOk(RoomsPage(items: [roomOf(roomId: query.q)]));
    }
    if (failing) return const BuddyOffline();
    final i = int.parse(cursor ?? '0');
    return BuddyOk(RoomsPage(items: found[i], nextCursor: i + 1 < found.length ? '${i + 1}' : null));
  }
}

Future<void> _drain() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Api api;
  late FakeTransport hub;

  setUp(() {
    api = _Api();
    hub = FakeTransport();
    OpenRoomTracker.clear();
  });
  tearDown(Get.reset);

  RoomsController make() => Get.put(RoomsController(api: api, transport: hub, myId: () => myId));

  test('rooms: an answer from before the search changed is discarded', () async {
    api.gates['old'] = Completer<void>();
    final c = make();
    c.setCriteria(const ChatCriteria(q: 'old'), _people);
    c.setCriteria(const ChatCriteria(q: 'new'), _people);
    await _drain();
    api.gates['old']!.complete();
    await _drain();
    expect(c.foundPeople.items.map((r) => r.roomId), ['new']);
  });

  test('rooms: the next found page follows the cursor and stops at the end; a failed page waits for a retry', () async {
    api.found.addAll([
      [roomOf(roomId: 'a', unread: 1)],
      [roomOf(roomId: 'b', unread: 1)],
    ]);
    final c = make();
    c.setCriteria(_unread, _people);
    await _drain();
    api.failing = true;
    await c.loadMoreFound(RoomBucket.people);
    expect(c.foundPeople.moreFailed.value, isTrue);
    expect(c.foundPeople.hasMore, isTrue);
    api.failing = false;
    await c.loadMoreFound(RoomBucket.people);
    await c.loadMoreFound(RoomBucket.people);
    expect(api.cursors, [null, '1', '1']);
    expect(c.foundPeople.items.map((r) => r.roomId), ['a', 'b']);
    expect(c.foundPeople.hasMore, isFalse);
    expect(c.people.items, isEmpty, reason: 'the plain list is not the filtered one');
  });

  test('rooms: a live message under the Unread chip asks the server again', () async {
    api.found.add([]);
    final c = make();
    c.setCriteria(_unread, _people);
    await _drain();
    api.found[0] = [roomOf(roomId: 'p9', unread: 1)];
    hub.controller.add(DmMessageEvent(roomId: 'p9', kind: 'D', roomStatus: 'Active', message: msgOf(2)));
    await _drain();
    expect(c.foundPeople.items.map((r) => r.roomId), ['p9']);
  });

  test('rooms: a read room leaves the Unread answer', () async {
    api.found.add([roomOf(roomId: 'a', unread: 2, lastSeq: 3)]);
    final c = make();
    c.setCriteria(_unread, _people);
    await _drain();
    c.applyRead('a', 3);
    expect(c.foundPeople.items, isEmpty);
  });
}
