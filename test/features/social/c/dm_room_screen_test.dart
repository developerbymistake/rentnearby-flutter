import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_chat.dart';
import 'package:bakhli/features/buddy/shared/buddy_look.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/a/widgets/social_chips_a.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/dm_room_screen.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/room_controller.dart';
import 'package:bakhli/features/social/c/chat/who_can_send_sheet.dart';
import 'package:bakhli/features/social/c/chat/chat_strings_outing.dart';
import 'package:bakhli/features/social/c/widgets/chat_room_header.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import 'chat_fakes.dart';
import 'plus_fakes.dart';
import 'social_c_test_kit.dart';

void main() {
  useBuddyRenderScale();
  setUp(() => HubLink.instance.stateRx.value = HubLinkState.connected);
  tearDown(Get.reset);

  RoomController controller(FakeChatApi api) => RoomController(roomId: 'r1', api: api, transport: FakeTransport(), myId: () => myId);

  for (final w in socialWidths) {
    for (final s in socialScales) {
      final at = '${w.toInt()} x$s';

      testWidgets('I-9 a Free sender after his one message sees the Plus lock and Chat more with Plus ($at)', (t) async {
        final api = FakeChatApi()
          ..roomResult = BuddyOk(roomOf(status: 'Active', iStarted: true, lock: 'plus', canSend: false, lastSeq: 1, freeText: freeTextJson()))
          ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, sender: myId, text: 'Hi Kavya, are you going in mid Dec too?')], lastSeq: 1));
        await pumpSocial(t, DmRoomScreen(controller: controller(api)), width: w, scale: s);
        expect(find.text(ChatStrings.freeMessageUsedTitle), findsOneWidget);
        expect(find.text(ChatStrings.freeMessageUsedLine), findsOneWidget);
        expect(find.text(ChatStrings.freeMessageTodayLine), findsOneWidget, reason: 'NC3 daily free text line');
        expect(t.getTopLeft(find.text(ChatStrings.freeMessageTodayLine)).dy, lessThan(t.getTopLeft(find.text(ChatStrings.freeMessageUsedLine)).dy));
        expect(find.byKey(const ValueKey('dm_lock_plus')), findsOneWidget);
        expect(find.byKey(const ValueKey('dm_chat_more_plus')), findsOneWidget);
        expect(find.byKey(const ValueKey('dm_composer')), findsNothing);
        // The pinned money note belongs to a request room only (dm_room_screen _pinnedSafety); this room is Active.
        expect(find.byKey(const ValueKey('dm_pinned_safety')), findsNothing);
        expect(find.text(ChatStrings.safety), findsNothing);
        expect(t.widget<GradientPillButton>(find.byKey(const ValueKey('dm_chat_more_plus'))).tone, same(ListingTone.cF));
        expect(find.text(ChatStrings.disappear), findsOneWidget);
        expect(t.takeException(), isNull);
        await disposeSocial(t);
      });

      testWidgets('X2-02 Free starter, request room, new IST day: the waiting bar, no midnight line ($at)', (t) async {
        final api = FakeChatApi()
          ..roomResult = BuddyOk(roomOf(status: 'Request', iStarted: true, lock: 'plus', canSend: false, lastSeq: 1, freeText: freeTextJson(used: 0)))
          ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, sender: myId, text: 'Hi Kavya, are you going in mid Dec too?')], lastSeq: 1));
        await pumpSocial(t, DmRoomScreen(controller: controller(api)), width: w, scale: s);
        expect(find.byKey(const ValueKey('dm_lock_awaiting')), findsOneWidget);
        expect(find.text(ChatStrings.awaitingTitle), findsOneWidget);
        expect(find.text(ChatStrings.awaitingLine('Kavya')), findsOneWidget);
        expect(find.text(ChatStrings.freeMessageTodayLine), findsNothing, reason: 'only the reply unlocks a request, never midnight');
        expect(find.byKey(const ValueKey('dm_lock_note')), findsNothing);
        expect(find.byKey(const ValueKey('dm_lock_plus')), findsNothing);
        expect(find.byKey(const ValueKey('dm_composer')), findsNothing);
        expect(find.text(ChatStrings.safety), findsOneWidget, reason: 'the request room keeps its pinned money note above the bar');
        expect(find.descendant(of: find.byType(ListView), matching: find.text(ChatStrings.safety)), findsNothing);
        expect(t.takeException(), isNull);
        await disposeSocial(t);
      });

      testWidgets('X2-02 the request wait keeps the waiting bar even when the day text is also used ($at)', (t) async {
        final api = FakeChatApi()
          ..roomResult = BuddyOk(roomOf(status: 'Request', iStarted: true, lock: 'plus', canSend: false, lastSeq: 1, freeText: freeTextJson()));
        await pumpSocial(t, DmRoomScreen(controller: controller(api)), width: w, scale: s);
        expect(find.byKey(const ValueKey('dm_lock_awaiting')), findsOneWidget);
        expect(find.text(ChatStrings.freeMessageTodayLine), findsNothing);
        await disposeSocial(t);
      });

      testWidgets('receiver of a request sees the plain composer, no Reply for free; Delete, Report, Block live in the three-dot menu ($at)', (t) async {
        final api = FakeChatApi()
          ..roomResult = BuddyOk(roomOf(status: 'Request', iStarted: false))
          ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, text: 'Hi, I saw your Rishikesh plan.')], lastSeq: 1));
        await pumpSocial(t, DmRoomScreen(controller: controller(api)), width: w, scale: s);
        expect(find.text(ChatStrings.writeMessage), findsOneWidget);
        expect(find.textContaining('Reply for free'), findsNothing);
        for (final k in ['dm_receiver_delete', 'dm_receiver_report', 'dm_receiver_block']) {
          expect(find.byKey(ValueKey(k)), findsNothing);
        }
        expect(find.text(ChatStrings.safety), findsOneWidget);
        expect(find.text(ChatStrings.receiverInfo('Kavya')), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('dm_room_more')));
        await t.pump(const Duration(milliseconds: 300));
        final labels = [ChatStrings.viewProfile, ChatStrings.delete, ChatStrings.reportName('Kavya S.'), ChatStrings.blockName('Kavya S.')];
        final ys = [for (final l in labels) t.getTopLeft(find.text(l)).dy];
        for (var i = 1; i < ys.length; i++) {
          expect(ys[i], greaterThan(ys[i - 1]), reason: labels[i]);
        }
        await t.tapAt(const Offset(4, 790));
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text(ChatStrings.freeMessageUsedTitle), findsNothing);
        expect(t.takeException(), isNull);
        await disposeSocial(t);
      });

      testWidgets('trip room shows names on bubbles and the join line ($at)', (t) async {
        final trip = roomOf(kind: 'T', trip: {'tripId': 't1', 'title': 'Manali', 'memberCount': 4, 'photoUrls': []});
        final api = FakeChatApi()
          ..roomResult = BuddyOk(trip)
          ..messagesResult = BuddyOk(MessagesPage(items: [
            msgOf(1, system: 'joined', text: 'Meera joined the trip'),
            msgOf(2, sender: 'u-rohan', senderName: 'Rohan M.', text: 'Booked the cab for 6 AM from Delhi.'),
          ], lastSeq: 2));
        await pumpSocial(t, DmRoomScreen(controller: controller(api)), width: w, scale: s);
        expect(find.text('Manali'), findsOneWidget);
        expect(find.text(ChatStrings.members(4)), findsOneWidget);
        expect(find.text('Meera joined the trip'), findsOneWidget);
        expect(find.descendant(of: find.byType(ChatBubble3D), matching: find.text('Rohan M.')), findsOneWidget);
        expect(t.getTopLeft(find.text('Rohan M.')).dx, closeTo(t.getTopLeft(bubbleText('Booked the cab for 6 AM from Delhi.')).dx, 0.5));
        expect(t.widget<ChatSystemNote>(find.ancestor(of: find.text('Meera joined the trip'), matching: find.byType(ChatSystemNote))).colors, BuddyLook.note[NoteToneColor.teal]);
        expect(find.byKey(const ValueKey('dm_trip_art')), findsOneWidget);
        expect(bubbleText('Booked the cab for 6 AM from Delhi.'), findsOneWidget);
        expect(find.byKey(const ValueKey('dm_trip_safety')), findsOneWidget);
        expect(find.byKey(const ValueKey('dm_pinned_safety')), findsNothing);
        expect(find.byKey(const ValueKey('dm_composer')), findsOneWidget);
        expect(t.takeException(), isNull);
        await disposeSocial(t);
      });

      testWidgets('my masked message shows the safety note ($at)', (t) async {
        final api = FakeChatApi()
          ..roomResult = BuddyOk(roomOf())
          ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, sender: myId, masked: true, text: 'Call me on •••• hidden')], lastSeq: 1));
        await pumpSocial(t, DmRoomScreen(controller: controller(api)), width: w, scale: s);
        expect(find.textContaining('Call me on'), findsOneWidget);
        expect(find.descendant(of: find.byType(ChatBubble3D), matching: find.text(ChatStrings.maskToken)), findsOneWidget);
        expect(find.text(ChatStrings.masked), findsOneWidget);
        expect(t.takeException(), isNull);
        await disposeSocial(t);
      });
    }
  }

  testWidgets('trip bubbles and the direct header show short names', (t) async {
    final trip = roomOf(kind: 'T', trip: {'tripId': 't1', 'title': 'Manali', 'memberCount': 4, 'photoUrls': []});
    final api = FakeChatApi()
      ..roomResult = BuddyOk(trip)
      ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, sender: 'u-meera', senderName: 'Meera Joshi', text: 'Hi all!')], lastSeq: 1));
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    expect(find.descendant(of: find.byType(ChatBubble3D), matching: find.text('Meera J.')), findsOneWidget);
    expect(find.text('Meera Joshi'), findsNothing);
    await disposeSocial(t);

    final direct = FakeChatApi()
      ..roomResult = BuddyOk(roomOf())
      ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, text: 'Hi')], lastSeq: 1));
    await pumpSocial(t, DmRoomScreen(controller: controller(direct)));
    expect(find.descendant(of: find.byType(ChatRoomHeader), matching: find.text('Kavya S.')), findsOneWidget);
    expect(find.text('Kavya Sharma'), findsNothing);
    await disposeSocial(t);
  });

  testWidgets('header avatar and name, and a group sender name, are tappable', (t) async {
    final trip = roomOf(kind: 'T', trip: {'tripId': 't1', 'title': 'Manali', 'memberCount': 4, 'photoUrls': []});
    final api = FakeChatApi()
      ..roomResult = BuddyOk(trip)
      ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, sender: 'u-meera', senderName: 'Meera Joshi', text: 'Hi all!')], lastSeq: 1));
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    expect(find.byKey(ChatRoomHeader.titleKey), findsOneWidget);
    expect(t.widget<ChatBubble3D>(find.byType(ChatBubble3D)).onSenderTap, isNotNull);
    await disposeSocial(t);

    final direct = FakeChatApi()
      ..roomResult = BuddyOk(roomOf())
      ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, text: 'Hi')], lastSeq: 1));
    await pumpSocial(t, DmRoomScreen(controller: controller(direct)));
    expect(find.byKey(ChatRoomHeader.titleKey), findsOneWidget);
    expect(t.widget<ChatBubble3D>(find.byType(ChatBubble3D)).onSenderTap, isNull);
    await disposeSocial(t);
  });

  void expectCompactRow(WidgetTester t, Finder avatar) {
    final header = find.byKey(const ValueKey('dm_room_header'));
    expect(header, findsOneWidget);
    expect(find.byType(ChatHeader3D), findsNothing);
    expect(find.descendant(of: header, matching: find.byType(Art3D)), findsNothing);
    expect(find.descendant(of: header, matching: find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == ListingArt.speechBalloon)), findsNothing);
    final back = find.descendant(of: header, matching: find.byIcon(Icons.chevron_left_rounded));
    final more = find.byKey(const ValueKey('dm_room_more'));
    final cy = t.getCenter(back).dy;
    expect(t.getCenter(avatar).dy, closeTo(cy, 1));
    expect(t.getCenter(more).dy, closeTo(cy, 1));
    expect(t.getCenter(back).dx, lessThan(t.getCenter(avatar).dx));
    expect(t.getCenter(avatar).dx, lessThan(t.getCenter(more).dx));
    expect(t.getSize(header).height, lessThan(DS.s(90)));
  }

  testWidgets('direct chat header is one compact row with no chat art', (t) async {
    final api = FakeChatApi()
      ..roomResult = BuddyOk(roomOf())
      ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, text: 'Hi')], lastSeq: 1));
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    expectCompactRow(t, find.byKey(const ValueKey('chat_room_header_avatar')));
    expect(find.descendant(of: find.byKey(const ValueKey('dm_room_header')), matching: find.text('Kavya S.')), findsOneWidget);
    expect(t.takeException(), isNull);
    await disposeSocial(t);
  });

  testWidgets('direct chat header has no gender badge next to the name', (t) async {
    final api = FakeChatApi()
      ..roomResult = BuddyOk(roomOf(peerGender: 'Female'))
      ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, text: 'Hi')], lastSeq: 1));
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    expect(find.descendant(of: find.byKey(const ValueKey('dm_room_header')), matching: find.byType(GenderGlyph)), findsNothing);
    expect(find.descendant(of: find.byKey(const ValueKey('dm_room_header')), matching: find.text('Kavya S.')), findsOneWidget);
    expect(t.takeException(), isNull);
    await disposeSocial(t);
  });

  testWidgets('receiver menu Delete asks to confirm before deleting the request', (t) async {
    final api = FakeChatApi()
      ..roomResult = BuddyOk(roomOf(status: 'Request', iStarted: false))
      ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, text: 'Hi')], lastSeq: 1));
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    await t.tap(find.byKey(const ValueKey('dm_room_more')));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text(ChatStrings.delete));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text(ChatStrings.deleteRequestTitle), findsOneWidget);
    expect(find.text(ChatStrings.deleteRequestBody), findsOneWidget);
    expect(api.deleted, isEmpty);
    expect(t.takeException(), isNull);
    await disposeSocial(t);
  });

  testWidgets('a normal direct chat menu stays View profile, Report, Block', (t) async {
    final api = FakeChatApi()
      ..roomResult = BuddyOk(roomOf())
      ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, text: 'Hi')], lastSeq: 1));
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    await t.tap(find.byKey(const ValueKey('dm_room_more')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(ChatStrings.viewProfile), findsOneWidget);
    expect(find.text(ChatStrings.reportName('Kavya S.')), findsOneWidget);
    expect(find.text(ChatStrings.blockName('Kavya S.')), findsOneWidget);
    expect(find.text(ChatStrings.delete), findsNothing);
    expect(t.takeException(), isNull);
    await disposeSocial(t);
  });

  testWidgets('trip chat header is one compact row with no decorative art', (t) async {
    final api = FakeChatApi()
      ..roomResult = BuddyOk(roomOf(kind: 'T', trip: {'tripId': 't1', 'title': 'Manali', 'memberCount': 4, 'photoUrls': []}))
      ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, text: 'Hi')], lastSeq: 1));
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    expectCompactRow(t, find.byKey(const ValueKey('dm_trip_art')));
    expect(t.getSize(find.byKey(const ValueKey('dm_trip_art'))).width, closeTo(DS.s(ChatRoomHeader.avatar), 0.5));
    expect(find.descendant(of: find.byKey(const ValueKey('dm_room_header')), matching: find.text(ChatStrings.members(4))), findsOneWidget);
    expect(t.takeException(), isNull);
    await disposeSocial(t);
  });

  testWidgets('a left trip member sees no composer', (t) async {
    final api = FakeChatApi()..roomResult = BuddyOk(roomOf(kind: 'T', lock: 'left', canSend: false, trip: {'tripId': 't1', 'title': 'Manali'}));
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    expect(find.text(ChatStrings.leftOuting(OutingKind.plan)), findsOneWidget);
    expect(find.byKey(const ValueKey('dm_composer')), findsNothing);
    await disposeSocial(t);
  });

  testWidgets('a missing room shows the gone state', (t) async {
    final api = FakeChatApi()..roomResult = const BuddyRefused(type: 'RoomNotFound', statusCode: 404);
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    expect(find.byKey(const ValueKey('dm_composer')), findsNothing);
    expect(t.takeException(), isNull);
    await disposeSocial(t);
  });

  testWidgets('a left trip member gets the pinned notice panel', (t) async {
    final api = FakeChatApi()..roomResult = BuddyOk(roomOf(kind: 'T', lock: 'left', canSend: false, trip: {'tripId': 't1', 'title': 'Manali'}));
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    expect(find.byKey(const ValueKey('dm_notice')), findsOneWidget);
    expect(find.byType(ChatNoticePanel3D), findsOneWidget);
    expect(t.takeException(), isNull);
    await disposeSocial(t);
  });

  testWidgets('group ticks: one tick until every other member read, then two', (t) async {
    final hub = FakeTransport();
    final api = FakeChatApi()
      ..roomResult = BuddyOk(roomOf(kind: 'T', trip: tripJson()))
      ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, sender: myId), msgOf(2, sender: myId)], lastSeq: 2, peerLastReadSeq: 1));
    await pumpSocial(t, DmRoomScreen(controller: RoomController(roomId: 'r1', api: api, transport: hub, myId: () => myId)));
    expect(find.byIcon(Icons.done_all_rounded), findsOneWidget);
    expect(find.byIcon(Icons.done_rounded), findsOneWidget);
    hub.controller.add(const DmReadEvent(roomId: 'r1', userId: peerId, seq: 2));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byIcon(Icons.done_all_rounded), findsNWidgets(2));
    expect(find.byIcon(Icons.done_rounded), findsNothing);
    await disposeSocial(t);
  });

  for (final w in socialWidths) {
    for (final s in socialScales) {
      testWidgets('the send button sits inside the composer capsule, long text grows it (${w.toInt()} x$s)', (t) async {
        final api = FakeChatApi()..roomResult = BuddyOk(roomOf());
        await pumpSocial(t, DmRoomScreen(controller: controller(api)), width: w, scale: s);
        final capsule = find.byKey(const ValueKey('dm_capsule'));
        final before = t.getRect(capsule);
        expect(before.height, greaterThanOrEqualTo(DS.s(64) - 0.5));
        final send = t.getRect(find.byKey(const ValueKey('dm_send')));
        expect(before.contains(send.topLeft) && before.contains(send.bottomRight - const Offset(0.1, 0.1)), isTrue);
        await t.enterText(find.byKey(const ValueKey('dm_composer')), 'See you at the lake at six in the morning. ' * 10);
        await t.pump();
        expect(t.getSize(capsule).height, greaterThan(before.height));
        expect(find.byKey(const ValueKey('dm_counter')), findsOneWidget);
        expect(t.takeException(), isNull);
        await disposeSocial(t);
      });
    }
  }

  testWidgets('the send button is faded and has no glow while the text is empty', (t) async {
    final api = FakeChatApi()..roomResult = BuddyOk(roomOf());
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    Opacity sendOpacity() => t.widget<Opacity>(find.descendant(of: find.byKey(const ValueKey('dm_send')), matching: find.byType(Opacity)).first);
    expect(sendOpacity().opacity, Alpha.v45);
    await t.enterText(find.byKey(const ValueKey('dm_composer')), 'Hello');
    await t.pump();
    expect(sendOpacity().opacity, Alpha.full);
    await disposeSocial(t);
  });

  testWidgets('D9 a guidelines sheet that throws does not leave Send stuck busy', (t) async {
    final api = FakeChatApi()..roomResult = BuddyOk(roomOf());
    final c = _AskingController(api);
    await pumpSocial(t, DmRoomScreen(controller: c));
    await t.enterText(find.byKey(const ValueKey('dm_composer')), 'Hello');
    await t.pump();
    final errors = <Object>[];
    await runZonedGuarded(() async {
      for (var i = 0; i < 2; i++) {
        await t.tap(find.byKey(const ValueKey('dm_send')));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
    }, (e, _) => errors.add(e));
    expect(c.asks, 2);
    expect(errors, isNotEmpty);
    await disposeSocial(t);
  });

  testWidgets('a locked room opens the composer once Plus turns on', (t) async {
    final me = Get.put<SocialMeController>(FakeSocialMeController(freeLimits()));
    final api = FakeChatApi()..roomResult = BuddyOk(roomOf(status: 'Request', iStarted: true, lock: 'limit', canSend: false));
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    expect(find.byKey(const ValueKey('dm_lock_limit')), findsOneWidget);
    expect(find.text(ChatStrings.freeMessageTodayLine), findsNothing, reason: 'the daily line belongs to the Plus lock only');
    expect(find.byKey(const ValueKey('dm_composer')), findsNothing);
    api.roomResult = BuddyOk(roomOf(status: 'Request', iStarted: true));
    me.me.value = plusLimits();
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('dm_lock_limit')), findsNothing);
    expect(t.widget<TextField>(find.byKey(const ValueKey('dm_composer'))).enabled, isNot(false));
    await disposeSocial(t);
  });

  testWidgets('payment off: the new-chat limit bar says no Free and shows no Plus button (V3-SUB-07)', (t) async {
    Get.put<SocialMeController>(FakeSocialMeController(freeLimits(canUpgrade: false)));
    final api = FakeChatApi()
      ..preflightResult = BuddyOk(ChatPreflight.fromJson({
        'peer': personJson(peerId, 'Kavya Sharma'),
        'canMessage': true,
        'lock': 'limit',
        'newChats': {'limit': 10, 'used': 10},
      }));
    await pumpSocial(t, DmRoomScreen(userId: peerId, controller: RoomController(userId: peerId, api: api, transport: FakeTransport(), myId: () => myId)));
    expect(find.byKey(const ValueKey('dm_lock_limit')), findsOneWidget);
    expect(find.text('First message to 10 new people a day.'), findsOneWidget);
    expect(find.textContaining('Free'), findsNothing);
    expect(find.byKey(const ValueKey('dm_chat_more_plus')), findsNothing);
    await disposeSocial(t);
  });

  for (final plus in [false, true]) {
    testWidgets('the new-chat limit bar names no plan for a Plus user; a Free user keeps the Free line (L11, plus: $plus)', (t) async {
      Get.put<SocialMeController>(FakeSocialMeController(plus ? plusLimits() : freeLimits()));
      final limit = plus ? 10 : 3;
      final api = FakeChatApi()
        ..preflightResult = BuddyOk(ChatPreflight.fromJson({
          'peer': personJson(peerId, 'Kavya Sharma'),
          'canMessage': true,
          'lock': 'limit',
          'newChats': {'limit': limit, 'used': limit},
        }));
      await pumpSocial(t, DmRoomScreen(userId: peerId, controller: RoomController(userId: peerId, api: api, transport: FakeTransport(), myId: () => myId)));
      expect(find.byKey(const ValueKey('dm_lock_limit')), findsOneWidget);
      expect(find.text(ChatStrings.limitLine(limit, free: !plus)), findsOneWidget);
      if (plus) {
        expect(find.textContaining('Free:'), findsNothing);
        expect(find.text('First message to 10 new people a day.'), findsOneWidget);
      } else {
        expect(find.text('Free: first message to 3 new people a day.'), findsOneWidget);
      }
      await disposeSocial(t);
    });
  }

  testWidgets('scrolling to the top loads older messages', (t) async {
    final api = FakeChatApi()
      ..roomResult = BuddyOk(roomOf())
      ..messagesResult = BuddyOk(MessagesPage(items: [for (var i = 51; i <= 100; i++) msgOf(i, text: 'Message $i')], lastSeq: 100))
      ..beforeResult = BuddyOk(MessagesPage(items: [for (var i = 41; i <= 50; i++) msgOf(i, text: 'Message $i')], lastSeq: 100));
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    final list = find.byType(ListView).first;
    ScrollPosition pos() => t.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first).position;
    await t.drag(list, const Offset(0, 20000));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(api.beforeCalls, [51]);
    await t.pump(const Duration(seconds: 1));
    expect(pos().pixels, greaterThan(300));
    final settled = pos().pixels;
    await t.pump(const Duration(milliseconds: 300));
    expect(pos().pixels, settled);
    expect(t.takeException(), isNull);
    await disposeSocial(t);
  });

  group('I-38c / I-39 trip chat', () {
    ChatRoomModel tripRoom({bool isOwner = false, bool only = false, String lock = 'none', bool canSend = true}) =>
        roomOf(kind: 'T', lock: lock, canSend: canSend, trip: tripJson(isOwner: isOwner, onlyOwnerSends: only, ownerName: 'Rahul'));

    Future<void> pumps(WidgetTester t) async {
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> openMenu(WidgetTester t) async {
      await t.tap(find.byKey(const ValueKey('dm_room_more')));
      await pumps(t);
    }

    for (final owner in [true, false]) {
      testWidgets('the safety note is pinned at the top of the trip chat (owner: $owner)', (t) async {
        final api = FakeChatApi()
          ..roomResult = BuddyOk(tripRoom(isOwner: owner))
          ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, sender: 'u-rohan', senderName: 'Rohan M.', text: 'See you at 6')], lastSeq: 1));
        await pumpSocial(t, DmRoomScreen(controller: controller(api)));
        final note = find.byKey(const ValueKey('dm_trip_safety'));
        expect(note, findsOneWidget);
        expect(find.descendant(of: note, matching: find.text(ChatStrings.groupSafetyLine)), findsOneWidget);
        expect(find.descendant(of: find.byType(ListView), matching: note), findsNothing);
        final headerBottom = t.getBottomLeft(find.byKey(const ValueKey('dm_room_header'))).dy;
        expect(t.getTopLeft(note).dy, greaterThanOrEqualTo(headerBottom - 0.5));
        expect(t.getTopLeft(note).dy, lessThan(t.getTopLeft(bubbleText('See you at 6')).dy));
        expect(find.byKey(const ValueKey('dm_pinned_safety')), findsNothing);
        expect(t.takeException(), isNull);
        await disposeSocial(t);
      });
    }

    testWidgets('a 1-to-1 chat keeps its bottom safety note and has no trip note', (t) async {
      final api = FakeChatApi()
        ..roomResult = BuddyOk(roomOf(status: 'Request', iStarted: true))
        ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, sender: myId, text: 'Hi')], lastSeq: 1));
      await pumpSocial(t, DmRoomScreen(controller: controller(api)));
      expect(find.byKey(const ValueKey('dm_trip_safety')), findsNothing);
      expect(find.byKey(const ValueKey('dm_pinned_safety')), findsOneWidget);
      expect(find.text(ChatStrings.safety), findsOneWidget);
      await disposeSocial(t);
    });

    testWidgets('the owner menu has Who can send messages after Members', (t) async {
      final api = FakeChatApi()..roomResult = BuddyOk(tripRoom(isOwner: true));
      await pumpSocial(t, DmRoomScreen(controller: controller(api)));
      await openMenu(t);
      expect(find.text(OutingStrings.members), findsOneWidget);
      expect(find.text(ChatStrings.whoCanSend), findsOneWidget);
      expect(t.getTopLeft(find.text(ChatStrings.whoCanSend)).dy, greaterThan(t.getTopLeft(find.text(OutingStrings.members)).dy));
      expect(find.text(OutingStrings.bannedMembers), findsOneWidget);
      expect(find.text(OutingStrings.leaveItem(OutingKind.plan)), findsNothing, reason: 'the owner deletes, never leaves');
      await disposeSocial(t);
    });

    testWidgets('a member menu has no Who can send messages; Members and Leave stay', (t) async {
      final api = FakeChatApi()..roomResult = BuddyOk(tripRoom());
      await pumpSocial(t, DmRoomScreen(controller: controller(api)));
      await openMenu(t);
      expect(find.text(ChatStrings.whoCanSend), findsNothing);
      expect(find.text(OutingStrings.members), findsOneWidget);
      expect(find.text(OutingStrings.leaveItem(OutingKind.plan)), findsOneWidget);
      await disposeSocial(t);
    });

    testWidgets('picking Only me in the sheet calls the api', (t) async {
      final api = FakeChatApi()
        ..roomResult = BuddyOk(tripRoom(isOwner: true))
        ..sendModeResult = BuddyOk(tripRoom(isOwner: true, only: true));
      await pumpSocial(t, DmRoomScreen(controller: controller(api)));
      await openMenu(t);
      await t.tap(find.text(ChatStrings.whoCanSend));
      await pumps(t);
      expect(find.byKey(WhoCanSendSheet.everyoneKey), findsOneWidget);
      await t.tap(find.byKey(WhoCanSendSheet.onlyMeKey));
      await pumps(t);
      expect(api.sendModes, [true]);
      expect(find.byKey(const ValueKey('dm_composer')), findsOneWidget);
      expect(t.takeException(), isNull);
      await disposeSocial(t);
    });

    testWidgets('picking the current value sends nothing', (t) async {
      final api = FakeChatApi()..roomResult = BuddyOk(tripRoom(isOwner: true));
      await pumpSocial(t, DmRoomScreen(controller: controller(api)));
      await openMenu(t);
      await t.tap(find.text(ChatStrings.whoCanSend));
      await pumps(t);
      await t.tap(find.byKey(WhoCanSendSheet.everyoneKey));
      await pumps(t);
      expect(api.sendModes, isEmpty);
      await disposeSocial(t);
    });

    for (final w in socialWidths) {
      for (final s in socialScales) {
        testWidgets('a member with Only me on sees the owner-only line instead of the message box (${w.toInt()} x$s)', (t) async {
          final api = FakeChatApi()..roomResult = BuddyOk(tripRoom(only: true, lock: 'ownerOnly', canSend: false));
          await pumpSocial(t, DmRoomScreen(controller: controller(api)), width: w, scale: s);
          expect(find.byKey(const ValueKey('dm_owner_only')), findsOneWidget);
          expect(find.text(ChatStrings.onlyOwnerSends('Rahul')), findsOneWidget);
          expect(find.text('Only Rahul can send messages'), findsOneWidget);
          expect(find.byKey(const ValueKey('dm_composer')), findsNothing);
          expect(find.byKey(const ValueKey('dm_notice')), findsNothing);
          expect(t.takeException(), isNull);
          await disposeSocial(t);
        });
      }
    }

    test('the owner-only line never shows an empty name', () {
      expect(ChatStrings.onlyOwnerSends(''), 'Only the owner can send messages');
      expect(ChatStrings.onlyOwnerSends('Rahul'), 'Only Rahul can send messages');
    });

    testWidgets('the owner-only line beats the Plus bar', (t) async {
      final api = FakeChatApi()..roomResult = BuddyOk(tripRoom(only: true, lock: 'plus', canSend: false));
      await pumpSocial(t, DmRoomScreen(controller: controller(api)));
      expect(find.byKey(const ValueKey('dm_owner_only')), findsOneWidget);
      expect(find.byKey(const ValueKey('dm_lock_plus')), findsNothing);
      await disposeSocial(t);
    });

    testWidgets('the owner keeps the message box with Only me on', (t) async {
      final api = FakeChatApi()..roomResult = BuddyOk(tripRoom(isOwner: true, only: true));
      await pumpSocial(t, DmRoomScreen(controller: controller(api)));
      expect(find.byKey(const ValueKey('dm_owner_only')), findsNothing);
      expect(t.widget<TextField>(find.byKey(const ValueKey('dm_composer'))).enabled, isNot(false));
      await disposeSocial(t);
    });

    testWidgets('the sendmode line renders as a system note', (t) async {
      final api = FakeChatApi()
        ..roomResult = BuddyOk(tripRoom())
        ..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, system: 'sendmode', text: 'Rahul changed who can send messages')], lastSeq: 1));
      await pumpSocial(t, DmRoomScreen(controller: controller(api)));
      expect(find.ancestor(of: find.text('Rahul changed who can send messages'), matching: find.byType(ChatSystemNote)), findsOneWidget);
      expect(find.byType(ChatBubble3D), findsNothing);
      await disposeSocial(t);
    });
  });
  group('thread scroll, composer focus, lock copy', () {
    Future<void> pumps(WidgetTester t) async {
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    double offset(WidgetTester t) => t.widget<ListView>(find.byType(ListView).first).controller!.position.pixels;

    Future<RoomController> longThread(WidgetTester t) async {
      final api = FakeChatApi()
        ..roomResult = BuddyOk(roomOf())
        ..messagesResult = BuddyOk(MessagesPage(items: [for (var i = 1; i <= 30; i++) msgOf(i, text: 'Message $i')], lastSeq: 30));
      final c = controller(api);
      await pumpSocial(t, DmRoomScreen(controller: c));
      return c;
    }

    testWidgets('S9 an incoming message while scrolled up keeps the rows on screen where they are and shows New messages, mine goes to the bottom', (t) async {
      final c = await longThread(t);
      expect(offset(t), 0);
      await t.drag(find.byType(ListView).first, const Offset(0, 600));
      await pumps(t);
      final up = offset(t);
      expect(up, greaterThan(300));
      final read = t.widget<ChatBubble3D>(find.byType(ChatBubble3D).first).text;
      final before = t.getTopLeft(bubbleText(read)).dy;
      expect(find.byKey(const ValueKey('dm_new_messages')), findsNothing);
      await c.applyIncoming(msgOf(31, text: 'Message 31'));
      await pumps(t);
      expect(t.getTopLeft(bubbleText(read)).dy, closeTo(before, 0.5));
      expect(offset(t), greaterThan(up));
      expect(find.byKey(const ValueKey('dm_new_messages')), findsOneWidget);
      await c.applyIncoming(msgOf(32, sender: myId, text: 'Message 32'));
      await pumps(t);
      expect(offset(t), closeTo(0, 0.5));
      expect(find.byKey(const ValueKey('dm_new_messages')), findsNothing);
      await disposeSocial(t);
    });

    testWidgets('S9 an incoming message near the bottom keeps the thread at the newest message', (t) async {
      final c = await longThread(t);
      await t.drag(find.byType(ListView).first, const Offset(0, 60));
      await pumps(t);
      await c.applyIncoming(msgOf(31, text: 'Message 31'));
      await pumps(t);
      expect(offset(t), closeTo(0, 0.5));
      expect(bubbleText('Message 31'), findsOneWidget);
      await disposeSocial(t);
    });

    testWidgets('S9 the thread is a lazy reversed list', (t) async {
      await longThread(t);
      final list = t.widget<ListView>(find.byType(ListView).first);
      expect(list.reverse, isTrue);
      expect(find.byType(ChatBubble3D).evaluate().length, lessThan(30));
      await disposeSocial(t);
    });

    testWidgets('S16 the composer keeps text and focus when the room locks while typing', (t) async {
      final api = FakeChatApi()..roomResult = BuddyOk(roomOf());
      final hub = FakeTransport();
      final c = RoomController(roomId: 'r1', api: api, transport: hub, myId: () => myId);
      await pumpSocial(t, DmRoomScreen(controller: c));
      await t.tap(find.byKey(const ValueKey('dm_composer')));
      await t.enterText(find.byKey(const ValueKey('dm_composer')), 'See you at six');
      await pumps(t);
      api.roomResult = BuddyOk(roomOf(lock: RoomLock.limit, canSend: false));
      hub.controller.add(const DmRoomChangedEvent(roomId: 'r1', status: 'Active', lock: RoomLock.limit));
      await pumps(t);
      expect(find.byKey(const ValueKey('dm_lock_limit')), findsOneWidget);
      final field = t.widget<TextField>(find.byKey(const ValueKey('dm_composer')));
      expect(field.enabled, isNot(false));
      expect(field.controller!.text, 'See you at six');
      expect(field.focusNode!.hasFocus, isTrue);
      await disposeSocial(t);
    });

    for (final (reason, expected) in [
      ('removed', ChatStrings.removedFromOuting(OutingKind.plan)),
      ('closed', ChatStrings.closedOuting(OutingKind.plan)),
      ('left', ChatStrings.leftOuting(OutingKind.plan)),
      (null, ChatStrings.leftOuting(OutingKind.plan)),
    ]) {
      testWidgets('G9 a left lock with reason $reason shows its own copy', (t) async {
        final json = {...roomJson(kind: 'T', lock: 'left', canSend: false, trip: {'tripId': 't1', 'title': 'Manali'}), 'lockReason': ?reason};
        final api = FakeChatApi()..roomResult = BuddyOk(ChatRoomModel.fromJson(json));
        await pumpSocial(t, DmRoomScreen(controller: controller(api)));
        expect(find.text(expected), findsOneWidget);
        expect(find.byKey(const ValueKey('dm_composer')), findsNothing);
        await disposeSocial(t);
      });
    }

    test('G9 closed copy is short and plain', () {
      expect(ChatStrings.closedOuting(OutingKind.plan), 'This plan was closed.');
    });
  });
}

class _AskingController extends RoomController {
  _AskingController(FakeChatApi api) : super(roomId: 'r1', api: api, transport: FakeTransport(), myId: () => myId);

  int asks = 0;

  @override
  bool get needsGuidelines => true;

  @override
  Future<bool> askGuidelines() async {
    asks++;
    throw StateError('sheet failed');
  }
}
