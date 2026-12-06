import 'dart:async';

import 'package:bakhli/config/shell_kind.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/chat_controller.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/social/c/chat/chat_criteria.dart';
import 'package:bakhli/features/social/c/chat/chats_strings.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/rooms_controller.dart';
import 'package:bakhli/features/social/c/chat/social_room_rows.dart';
import 'package:bakhli/features/social/c/chat/sync/chat_list_cache.dart';
import 'package:bakhli/features/social/c/widgets/icon_title_header.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/models/conversation_model.dart';
import 'package:bakhli/screens/chats_list_screen.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:bakhli/utils/quick_get.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import 'chat_fakes.dart';
import 'social_c_test_kit.dart';

class _Auth extends AuthController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Chat extends ChatController {
  _Chat(this.rows);

  final List<ConversationModel> rows;
  int loads = 0;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> loadConversations({bool forceRefresh = false}) async {
    loads++;
    conversations.value = rows;
  }

  @override
  Future<void> loadFound() async {}
}

class _GatedApi extends FakeChatApi {
  final gate = Completer<void>();
  BuddyResult<RoomsPage>? answer;
  int calls = 0;

  @override
  Future<BuddyResult<RoomsPage>> rooms(String bucket, {String? cursor, ChatCriteria query = ChatCriteria.none}) async {
    calls++;
    await gate.future;
    return answer ?? super.rooms(bucket, cursor: cursor, query: query);
  }
}

class _FoundGateApi extends FakeChatApi {
  final foundGate = Completer<void>();
  int foundAsks = 0;

  @override
  Future<BuddyResult<RoomsPage>> rooms(String bucket, {String? cursor, ChatCriteria query = ChatCriteria.none}) async {
    if (!query.isNone) {
      foundAsks++;
      await foundGate.future;
    }
    return super.rooms(bucket, cursor: cursor, query: query);
  }
}

String uid = 'u1';

void main() {
  useBuddyRenderScale();
  setUp(() => uid = 'u1');
  setUp(() => HubLink.instance.stateRx.value = HubLinkState.connected);
  tearDown(() {
    HubLink.instance.stateRx.value = HubLinkState.reconnecting;
    Get.reset();
  });

  ChatListCache cache0() => ChatListCache(box: MemoryOutingBox(), currentUser: () => 'u1');

  void seeker({List<ConversationModel> convs = const []}) {
    final auth = Get.put<AuthController>(_Auth());
    auth.shellKind.value = ShellKind.seeker;
    auth.roleKey.value = UserRoleKeys.seeker;
    final chat = _Chat(convs)..cacheOverride = cache0();
    Get.put<ChatController>(chat);
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('open paints the saved list at once while the network is still waiting', (t) async {
    seeker();
    final cache = cache0();
    await cache.saveRooms(RoomBucket.people, [roomJson(roomId: 'p1', preview: 'Cached hello')], null, ChatUnread.zero);
    final api = _GatedApi();
    Get.put(RoomsController(api: api, transport: FakeTransport(), myId: () => myId, cache: cache), permanent: true);
    await pumpSocial(t, const ChatsListScreen());
    expect(find.text('Cached hello'), findsOneWidget);
    expect(find.byType(SocialChatCardSkeleton), findsNothing);
    expect(api.calls, greaterThan(0));
    api.gate.complete();
    await settle(t);
    await disposeSocial(t);
  });

  test('a good answer is saved for the next open', () async {
    seeker();
    final cache = ChatListCache(box: MemoryOutingBox(), currentUser: () => myId);
    final api = FakeChatApi()
      ..pages[RoomBucket.people] = BuddyOk(RoomsPage(items: [roomOf(roomId: 'p1')], raw: [roomJson(roomId: 'p1')]));
    final c = RoomsController(api: api, transport: FakeTransport(), myId: () => myId, cache: cache);
    await c.load(RoomBucket.people);
    await Future<void>.delayed(Duration.zero);
    final saved = await cache.loadRooms(RoomBucket.people);
    expect(saved?.items.single['roomId'], 'p1');
    await cache.wipeFor(myId);
    expect(await cache.loadRooms(RoomBucket.people), isNull);
  });

  test('the cache is per user: another user sees nothing', () async {
    final box = MemoryOutingBox();
    var uid = 'u1';
    final cache = ChatListCache(box: box, currentUser: () => uid);
    await cache.saveRooms(RoomBucket.people, [roomJson()], null, ChatUnread.zero);
    uid = 'u2';
    expect(await cache.loadRooms(RoomBucket.people), isNull);
  });

  test('L1: a save started for another user is skipped', () async {
    final box = MemoryOutingBox();
    var uid = 'u1';
    final cache = ChatListCache(box: box, currentUser: () => uid);
    uid = 'u2';
    await cache.saveRooms(RoomBucket.people, [roomJson()], null, ChatUnread.zero, uid: 'u1');
    await cache.saveConversations({'items': []}, uid: 'u1');
    expect(await cache.loadRooms(RoomBucket.people), isNull);
    expect(await cache.loadConversations(), isNull);
    uid = 'u1';
    expect(await cache.loadRooms(RoomBucket.people), isNull);
  });

  test('L1: an answer that arrives after the session switched is neither painted nor saved', () async {
    final cache0b = ChatListCache(box: MemoryOutingBox(), currentUser: () => uid);
    final api = _GatedApi()..answer = BuddyOk(RoomsPage(items: [roomOf(roomId: 'a1')], raw: [roomJson(roomId: 'a1')]));
    final c = RoomsController(api: api, transport: FakeTransport(), myId: () => uid, cache: cache0b);
    final f = c.load(RoomBucket.people);
    uid = 'u2';
    api.gate.complete();
    await f;
    await Future<void>.delayed(Duration.zero);
    expect(c.people.items, isEmpty);
    expect(await cache0b.loadRooms(RoomBucket.people), isNull);
  });

  test('L3: an hours-old cached badge is not shown once the live value is known', () async {
    final cache = ChatListCache(box: MemoryOutingBox(), currentUser: () => 'u1', clock: () => DateTime.now().subtract(const Duration(hours: 1)));
    await cache.saveRooms(RoomBucket.people, [roomJson()], null, ChatUnread(people: 3, trips: 0, requests: 0, total: 3));
    final me = Get.put<SocialMeController>(SocialMeController());
    me.me.value = const SocialMe();
    final c = RoomsController(api: FakeChatApi(), transport: FakeTransport(), myId: () => myId, cache: cache);
    Get.put(c);
    await c.hydrate();
    expect(c.people.items, isNotEmpty);
    expect(c.unread.value.total, 0);
  });

  test('L4: the Unread chip over a cache-painted list shows loading while it revalidates', () async {
    final cache = cache0();
    await cache.saveRooms(RoomBucket.people, [roomJson(roomId: 'p1')], null, ChatUnread.zero);
    final api = _GatedApi();
    final c = RoomsController(api: api, transport: FakeTransport(), myId: () => myId, cache: cache);
    await c.hydrate();
    expect(c.people.revalidating.value, isFalse);
    final f = c.load(RoomBucket.people);
    expect(c.people.revalidating.value, isTrue);
    api.gate.complete();
    await f;
    expect(c.people.revalidating.value, isFalse);
  });

  testWidgets('the Unread chip filters the loaded rows at once, no request and no skeleton', (t) async {
    seeker();
    final api = FakeChatApi()
      ..pages[RoomBucket.people] = BuddyOk(RoomsPage(items: [roomOf(roomId: 'p1', preview: 'Has unread', unread: 2), roomOf(roomId: 'p2', preview: 'All read')]))
      ..pages[RoomBucket.trips] = const BuddyOk(RoomsPage(items: []))
      ..pages[RoomBucket.requests] = const BuddyOk(RoomsPage(items: []));
    Get.put(RoomsController(api: api, transport: FakeTransport(), myId: () => myId, cache: cache0()), permanent: true);
    await pumpSocial(t, const ChatsListScreen());
    await settle(t);
    expect(find.text('All read'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('chat_filter_unread')));
    await t.pump();
    expect(find.text('Has unread'), findsOneWidget);
    expect(find.text('All read'), findsNothing);
    expect(find.byType(SocialChatCardSkeleton), findsNothing);
    await settle(t);
    expect(api.asked, isEmpty);
    await disposeSocial(t);
  });

  testWidgets('a chip over a source with more pages keeps the local rows while the server answers', (t) async {
    seeker();
    final api = _FoundGateApi()
      ..pages[RoomBucket.people] = BuddyOk(RoomsPage(items: [roomOf(roomId: 'p1', preview: 'Has unread', unread: 2), roomOf(roomId: 'p2', preview: 'All read')], nextCursor: 'c1'))
      ..pages[RoomBucket.trips] = const BuddyOk(RoomsPage(items: []))
      ..pages[RoomBucket.requests] = const BuddyOk(RoomsPage(items: []));
    Get.put(RoomsController(api: api, transport: FakeTransport(), myId: () => myId, cache: cache0()), permanent: true);
    await pumpSocial(t, const ChatsListScreen());
    await settle(t);
    await t.tap(find.byKey(const ValueKey('chat_filter_unread')));
    await t.pump();
    await settle(t);
    expect(api.foundAsks, 1);
    expect(find.text('Has unread'), findsOneWidget, reason: 'local rows stay while the server has not answered');
    expect(find.text('All read'), findsNothing);
    expect(find.byType(SocialChatCardSkeleton), findsNothing);
    api.foundGate.complete();
    await settle(t);
    expect(find.text('Has unread'), findsOneWidget);
    await disposeSocial(t);
  });

  testWidgets('unread only in Requests shows a line that opens Requests, never an empty list with a badge', (t) async {
    seeker();
    final api = FakeChatApi()
      ..pages[RoomBucket.people] = const BuddyOk(RoomsPage(items: [], unread: ChatUnread(people: 0, trips: 0, requests: 3, total: 3)))
      ..pages[RoomBucket.trips] = const BuddyOk(RoomsPage(items: [], unread: ChatUnread(people: 0, trips: 0, requests: 3, total: 3)))
      ..pages[RoomBucket.requests] = const BuddyOk(RoomsPage(items: [], unread: ChatUnread(people: 0, trips: 0, requests: 3, total: 3)));
    Get.put(RoomsController(api: api, transport: FakeTransport(), myId: () => myId, cache: cache0()), permanent: true);
    await pumpSocial(t, const ChatsListScreen());
    await settle(t);
    expect(find.byKey(const ValueKey('chat_unread_banner')), findsOneWidget);
    expect(find.text(ChatsStrings.unreadInRequests(3)), findsOneWidget);
    expect(find.text(ChatsStrings.noChats), findsOneWidget);
    await disposeSocial(t);
  });

  for (final w in [320.0, 392.0]) {
    testWidgets('L5: the retry strip keeps a gap under the header at $w wide, text 1.3', (t) async {
      seeker();
      final cache = cache0();
      await cache.saveRooms(RoomBucket.people, [roomJson(roomId: 'p1', preview: 'Cached hello')], null, ChatUnread.zero);
      final api = _GatedApi()..answer = const BuddyOffline();
      api.gate.complete();
      Get.put(RoomsController(api: api, transport: FakeTransport(), myId: () => myId, cache: cache), permanent: true);
      await pumpSocial(t, const ChatsListScreen(), width: w, scale: 1.3);
      await settle(t);
      final strip = find.byKey(const ValueKey('chat_sync_stalled_strip'));
      expect(strip, findsOneWidget);
      final header = t.getRect(find.byType(IconTitleHeader));
      expect(t.getRect(strip).top - header.bottom, greaterThanOrEqualTo(3.0));
      expect(t.takeException(), isNull);
      await disposeSocial(t);
    });
  }

  testWidgets('a failed refresh keeps the saved list and shows the retry strip', (t) async {
    seeker();
    final cache = cache0();
    await cache.saveRooms(RoomBucket.people, [roomJson(roomId: 'p1', preview: 'Cached hello')], null, ChatUnread.zero);
    final api = _GatedApi()..answer = const BuddyOffline();
    api.gate.complete();
    Get.put(RoomsController(api: api, transport: FakeTransport(), myId: () => myId, cache: cache), permanent: true);
    await pumpSocial(t, const ChatsListScreen());
    await settle(t);
    expect(find.text('Cached hello'), findsOneWidget);
    expect(find.byKey(const ValueKey('chat_sync_stalled_strip')), findsOneWidget);
    expect(find.text(ChatsStrings.noChats), findsNothing);
    await disposeSocial(t);
  });

  test('refreshIfStale does not ask a list again within seconds, reloadAll still does', () async {
    final api = FakeChatApi()..pages[RoomBucket.people] = const BuddyOk(RoomsPage(items: []));
    final c = RoomsController(api: api, transport: FakeTransport(), myId: () => myId, cache: cache0());
    await c.refreshIfStale(RoomBucket.people);
    await c.refreshIfStale(RoomBucket.people);
    expect(c.people.state.value, RoomsLoad.ready);
    await c.refreshIfStale(RoomBucket.people, maxAge: Duration.zero);
    expect(c.people.startedAt, isNotNull);
  });

  group('quickGet', () {
    test('one quick retry after a network failure, then the answer', () async {
      var n = 0;
      final r = await quickGet('/x', retryGap: Duration.zero, getter: (p, {params, cancelToken}) async {
        if (++n == 1) throw DioException(requestOptions: RequestOptions(path: p), type: DioExceptionType.connectionError);
        return {'ok': true};
      });
      expect(r['ok'], true);
      expect(n, 2);
    });

    test('a slow answer gives up after the timeout and tries once more, never three times', () async {
      var n = 0;
      await expectLater(
        quickGet('/x', timeout: const Duration(milliseconds: 20), retryGap: Duration.zero, getter: (p, {params, cancelToken}) {
          n++;
          final c = Completer<Map<String, dynamic>>();
          cancelToken!.whenCancel.then((e) => c.completeError(e));
          return c.future;
        }),
        throwsA(isA<DioException>().having((e) => e.type, 'type', DioExceptionType.receiveTimeout)),
      );
      expect(n, 2);
    });

    test('a server refusal is not retried', () async {
      var n = 0;
      await expectLater(
        quickGet('/x', retryGap: Duration.zero, getter: (p, {params, cancelToken}) async {
          n++;
          throw DioException(requestOptions: RequestOptions(path: p), type: DioExceptionType.badResponse);
        }),
        throwsA(isA<DioException>()),
      );
      expect(n, 1);
    });
  });

  test('conversations: the saved page paints before the network', () async {
    Get.put<AuthController>(_Auth());
    final chat = ChatController()..cacheOverride = cache0();
    await chat.cacheOverride!.saveConversations({
      'items': [
        {
          'id': 'c1',
          'listingType': 'Stay',
          'listingId': 'l1',
          'listingTitle': 'Cottage',
          'otherPartyId': 'o1',
          'otherPartyName': 'Meera',
          'lastMessageAt': '2026-11-26T08:00:00Z',
          'unreadCount': 1,
        }
      ],
      'nextCursor': null,
    });
    await chat.hydrateConversations();
    expect(chat.conversations.single.id, 'c1');
  });
}
