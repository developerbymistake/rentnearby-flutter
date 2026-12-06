import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/c/chat/dm_room_screen.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/room_controller.dart';
import 'package:bakhli/features/social/c/chat/chat_strings_outing.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/social/c/chat/sync/room_cache_store.dart';
import 'package:bakhli/features/outings/requests/outing_limit_prompt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import 'chat_fakes.dart';
import 'plus_fakes.dart';
import 'social_c_test_kit.dart';

const _trip = {'tripId': 't1', 'title': 'Manali', 'memberCount': 4, 'photoUrls': <String>[]};

SocialMe _limits({required bool groupChat}) => groupChatMe(groupChat: groupChat);

FakeChatApi _tripApi({String lock = 'none', bool canSend = true}) => FakeChatApi()
  ..roomResult = BuddyOk(roomOf(kind: 'T', lock: lock, canSend: canSend, trip: _trip))
  ..messagesResult = BuddyOk(MessagesPage(items: [
    msgOf(1, system: 'joined', text: 'Meera joined the trip'),
    msgOf(2, sender: 'u-rohan', senderName: 'Rohan M.', text: 'Booked the cab for 6 AM.'),
  ], lastSeq: 2));

void main() {
  useBuddyRenderScale();
  setUp(() => RoomCacheStore.instance = RoomCacheStore(box: MemoryOutingBox(), currentUser: () => null));
  tearDown(Get.reset);

  RoomController controller(FakeChatApi api, [FakeTransport? hub]) => RoomController(roomId: 'r1', api: api, transport: hub ?? FakeTransport(), myId: () => myId);

  group('controller', () {
    test('I-9 Free member (no group chat entitlement) can send his first message in the trip room', () async {
      Get.put<SocialMeController>(FakeSocialMeController(_limits(groupChat: false)), permanent: true);
      final c = Get.put(controller(_tripApi()));
      await settle();
      expect(c.isTrip, isTrue);
      expect(c.plusLockShown, isFalse);
      expect(c.canSend, isTrue);
    });

    test('I-9 after his one message the server lock plus locks the trip room', () async {
      Get.put<SocialMeController>(FakeSocialMeController(_limits(groupChat: false)), permanent: true);
      final api = _tripApi();
      final hub = FakeTransport()..hubReplies.add({'ok': true, 'message': messageJson(3, sender: myId, cid: 'c1')});
      final c = Get.put(RoomController(roomId: 'r1', api: api, transport: hub, myId: () => myId, newId: () => 'c1'));
      await settle();
      api.roomResult = BuddyOk(roomOf(kind: 'T', lock: RoomLock.plus, canSend: false, trip: _trip));
      await c.send('Hello group');
      await settle();
      expect(c.plusLockShown, isTrue);
      expect(c.canSend, isFalse);
    });

    test('UC35/37 Plus member sends freely', () async {
      Get.put<SocialMeController>(FakeSocialMeController(_limits(groupChat: true)), permanent: true);
      final c = Get.put(controller(_tripApi()));
      await settle();
      expect(c.plusLockShown, isFalse);
      expect(c.canSend, isTrue);
    });

    test('UC34/36 a PlusRequired refusal (hub) stores nothing, gives the text back and locks the room', () async {
      Get.put<SocialMeController>(FakeSocialMeController(_limits(groupChat: true)), permanent: true);
      final hub = FakeTransport()..hubReplies.add({'ok': false, 'type': 'PlusRequired', 'message': 'This is a Bakhli Plus feature.'});
      final c = Get.put(controller(_tripApi(), hub));
      await settle();
      await c.send('Hello group');
      await settle();
      expect(c.messages.any((m) => m.isLocal), isFalse);
      expect(c.messages.map((m) => m.seq), [1, 2], reason: 'history kept');
      expect(c.bounced.value, 'Hello group');
      expect(c.plusLocked.value, isTrue);
      expect(c.canSend, isFalse);
    });

    test('UC34 a PlusRequired refusal over REST behaves the same', () async {
      Get.put<SocialMeController>(FakeSocialMeController(_limits(groupChat: true)), permanent: true);
      final api = _tripApi()..sendResults.add(const BuddyRefused(type: 'PlusRequired', statusCode: 403));
      final c = Get.put(controller(api));
      await settle();
      await c.send('Hello group');
      await settle();
      expect(c.messages.any((m) => m.isLocal), isFalse);
      expect(c.plusLocked.value, isTrue);
    });

    test('re-subscribing restores sending: refreshLock clears the local lock', () async {
      Get.put<SocialMeController>(FakeSocialMeController(_limits(groupChat: true)), permanent: true);
      final api = _tripApi()..sendResults.add(const BuddyRefused(type: 'PlusRequired', statusCode: 403));
      final c = Get.put(controller(api));
      await settle();
      await c.send('Hello group');
      await settle();
      expect(c.canSend, isFalse);
      await c.refreshLock();
      expect(c.plusLocked.value, isFalse);
      expect(c.canSend, isTrue);
    });

    test('a server lock plus on the room locks it', () async {
      final c = Get.put(controller(_tripApi(lock: RoomLock.plus, canSend: false)));
      await settle();
      expect(c.plusLockShown, isTrue);
    });
  });

  group('screen', () {
    testWidgets('I-9 Free member opens the trip room before his message: history and the composer show', (t) async {
      Get.put<SocialMeController>(FakeSocialMeController(_limits(groupChat: false)), permanent: true);
      await pumpSocial(t, DmRoomScreen(controller: controller(_tripApi())));
      expect(find.text('Meera joined the trip'), findsOneWidget);
      expect(bubbleText('Booked the cab for 6 AM.'), findsOneWidget);
      expect(find.byKey(const ValueKey('dm_composer')), findsOneWidget);
      expect(find.byKey(const ValueKey('dm_lock_plus')), findsNothing);
      expect(t.takeException(), isNull);
      await disposeSocial(t);
    });

    testWidgets('I-9 trip room locked by the server: the Plus panel replaces the composer', (t) async {
      Get.put<SocialMeController>(FakeSocialMeController(_limits(groupChat: false)), permanent: true);
      await pumpSocial(t, DmRoomScreen(controller: controller(_tripApi(lock: RoomLock.plus, canSend: false))));
      expect(find.byKey(const ValueKey('dm_composer')), findsNothing);
      expect(find.byKey(const ValueKey('dm_lock_plus')), findsOneWidget);
      expect(find.text(ChatStrings.freeMessageUsedTitle), findsOneWidget);
      expect(find.text(ChatStrings.chatMorePlus), findsOneWidget);
      expect(t.takeException(), isNull);
      await disposeSocial(t);
    });

    testWidgets('UC35 Plus member sees the composer', (t) async {
      Get.put<SocialMeController>(FakeSocialMeController(_limits(groupChat: true)), permanent: true);
      await pumpSocial(t, DmRoomScreen(controller: controller(_tripApi())));
      expect(find.byKey(const ValueKey('dm_composer')), findsOneWidget);
      expect(find.byKey(const ValueKey('dm_lock_plus')), findsNothing);
      await disposeSocial(t);
    });

    testWidgets('UC36 Plus lapses mid-chat: the PlusRequired send opens the Plus gate and the bar replaces the composer', (t) async {
      Get.put<SocialMeController>(FakeSocialMeController(_limits(groupChat: true)), permanent: true);
      final prompted = <Object>[];
      OutingLimitPrompt.handler = (_, f, {kind}) async => prompted.add(f);
      addTearDown(OutingLimitPrompt.debugReset);
      final api = _tripApi()..sendResults.add(const BuddyRefused(type: 'PlusRequired', statusCode: 403));
      await pumpSocial(t, DmRoomScreen(controller: controller(api)));
      await t.enterText(find.byKey(const ValueKey('dm_composer')), 'Hello group');
      await t.pump();
      await t.tap(find.byKey(const ValueKey('dm_send')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(prompted.single, isA<OutingPlusRequired>());
      expect(find.text(ChatStrings.freeMessageUsedTitle), findsWidgets);
      expect(bubbleText('Hello group'), findsNothing, reason: 'nothing stored in the chat');
      expect(find.byKey(const ValueKey('dm_lock_plus')), findsOneWidget);
      expect(t.widget<TextField>(find.byKey(const ValueKey('dm_composer'))).controller!.text, 'Hello group', reason: 'the typed text is kept above the bar');
      expect(t.takeException(), isNull);
      await disposeSocial(t);
    });

    testWidgets('a removed member keeps the left notice, not the Plus panel', (t) async {
      Get.put<SocialMeController>(FakeSocialMeController(_limits(groupChat: false)), permanent: true);
      await pumpSocial(t, DmRoomScreen(controller: controller(_tripApi(lock: 'left', canSend: false))));
      expect(find.byKey(const ValueKey('dm_notice')), findsOneWidget);
      expect(find.byKey(const ValueKey('dm_lock_plus')), findsNothing);
      await disposeSocial(t);
    });
  });
}
