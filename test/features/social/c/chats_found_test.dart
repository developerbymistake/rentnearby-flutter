import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:bakhli/controllers/chat_controller.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/c/chat/chat_criteria.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/open_room_tracker.dart';
import 'package:bakhli/features/social/c/chat/rooms_controller.dart';
import 'package:bakhli/services/api_service.dart';
import 'package:dio/dio.dart';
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

class _Chat extends ChatController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

/// GET /chat/conversations of a filtered list: two pages of one row.
class _Http implements HttpClientAdapter {
  final List<Map<String, dynamic>> queries = [];
  bool failing = false;
  Completer<void>? gate;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final query = Map.of(options.queryParameters);
    queries.add(query);
    final headers = {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    };
    if (query['q'] == 'old') await gate?.future;
    if (failing) return ResponseBody.fromString('{}', 500, headers: headers);
    final id = query['q'] == null ? 'u${query['cursor'] ?? 0}' : '${query['q']}';
    final next = query['q'] == null && query['cursor'] == null ? '1' : null;
    return ResponseBody.fromString(
      jsonEncode({
        'data': {
          'items': [
            {'id': id, 'listingType': 'Stay', 'listingId': 'l', 'listingTitle': 'Deodar', 'otherPartyId': 'o', 'otherPartyName': 'Meera', 'isOwner': true, 'status': 'Active', 'lastMessageAt': '2026-11-26T08:00:00Z', 'unreadCount': 1},
          ],
          'hasMore': next != null,
          'nextCursor': next,
        },
      }),
      200,
      headers: headers,
    );
  }

  @override
  void close({bool force = false}) {}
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

  group('stay conversations', () {
    late _Http http;
    ChatController chat() {
      Get.testMode = true;
      ApiService.init();
      http = _Http();
      ApiService.dio.httpClientAdapter = http;
      return Get.put<ChatController>(_Chat());
    }

    test('send the chip, follow the cursor and stop at the end; a failed page waits for a retry', () async {
      final c = chat()..setCriteria(_unread);
      await _drain();
      expect(http.queries.single['unread'], isTrue);
      expect(http.queries.single['chatsOnly'], isTrue);
      expect(http.queries.single['limit'], 20);
      http.failing = true;
      await c.loadMoreFound();
      expect(c.foundMoreFailed.value, isTrue);
      http.failing = false;
      await c.loadMoreFound();
      await c.loadMoreFound();
      expect(http.queries.map((q) => q['cursor']), [null, '1', '1']);
      expect(c.found.map((x) => x.id), ['u0', 'u1']);
      expect(c.foundHasMore.value, isFalse);
      expect(c.conversations, isEmpty);
    });

    test('an answer from before the search changed is discarded', () async {
      final c = chat();
      http.gate = Completer<void>();
      c.setCriteria(const ChatCriteria(q: 'old'));
      c.setCriteria(const ChatCriteria(q: 'new'));
      await _drain();
      http.gate!.complete();
      await _drain();
      expect(c.found.map((x) => x.id), ['new']);
    });
  });
}
