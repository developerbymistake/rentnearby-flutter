import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_chat.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/social/c/chat/chat_strings_outing.dart';
import 'package:bakhli/features/social/c/chat/dm_room_screen.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/room_controller.dart';
import 'package:bakhli/features/social/c/chat/social_room_rows.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import 'chat_fakes.dart';
import 'social_c_test_kit.dart';

void main() {
  useBuddyRenderScale();
  tearDown(Get.reset);

  RoomController controller(FakeChatApi api) => RoomController(roomId: 'r1', api: api, transport: FakeTransport(), myId: () => myId);

  ChatMessageModel todayMsg(int seq, {String? system, String text = 'Hi', String sender = peerId}) {
    final j = messageJson(seq, system: system, text: text, sender: sender, senderName: 'Rohan M.')..['createdAt'] = DateTime.now().toUtc().toIso8601String();
    return ChatMessageModel.fromJson(j);
  }

  FakeChatApi group(List<ChatMessageModel> items, {String kind = 'plan'}) => FakeChatApi()
    ..roomResult = BuddyOk(roomOf(kind: 'T', trip: tripJson(title: 'Manali', outingKind: kind)))
    ..messagesResult = BuddyOk(MessagesPage(items: items, lastSeq: items.isEmpty ? 0 : items.last.seq));

  testWidgets('one merged pill, join note before the quiet state, slim safety line', (t) async {
    await pumpSocial(t, DmRoomScreen(controller: controller(group([todayMsg(1, system: 'joined', text: 'Ishwar joined the trip')]))));
    expect(find.text(ChatStrings.todayDisappear), findsOneWidget);
    expect(find.text(ChatStrings.today), findsNothing);
    expect(find.text(ChatStrings.disappear), findsNothing);
    final pill = t.getTopLeft(find.text(ChatStrings.todayDisappear)).dy;
    final join = t.getTopLeft(find.text('Ishwar joined the trip')).dy;
    final quiet = t.getTopLeft(find.text(OutingStrings.chatQuiet(OutingKind.plan))).dy;
    expect(pill, lessThan(join));
    expect(join, lessThan(quiet));
    expect(find.byType(ChatQuietNote3D), findsOneWidget);
    expect(find.byType(ChatStateCard3D), findsNothing);
    expect(find.text(ChatStrings.groupSafetyLine), findsOneWidget);
    expect(t.takeException(), isNull);
    await disposeSocial(t);
  });

  testWidgets('the quiet state goes once a person writes', (t) async {
    await pumpSocial(t, DmRoomScreen(controller: controller(group([todayMsg(1, text: 'Hello all')]))));
    expect(find.byType(ChatQuietNote3D), findsNothing);
    await disposeSocial(t);
  });

  testWidgets('an old first message keeps the plain disappear pill and its own day pill', (t) async {
    final api = group([msgOf(1, text: 'Old hello', sender: 'u-rohan', senderName: 'Rohan M.')]);
    await pumpSocial(t, DmRoomScreen(controller: controller(api)));
    expect(find.text(ChatStrings.disappear), findsOneWidget);
    expect(find.text(ChatStrings.todayDisappear), findsNothing);
    await disposeSocial(t);
  });

  testWidgets('a short message keeps its time on the same line', (t) async {
    await pumpSocial(t, DmRoomScreen(controller: controller(FakeChatApi()..roomResult = BuddyOk(roomOf())..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, text: 'Hi')], lastSeq: 1)))));
    final time = find.descendant(of: find.byType(ChatBubble3D), matching: find.textContaining(RegExp(r'\d:\d\d')));
    expect(time, findsOneWidget);
    final hi = t.getRect(find.descendant(of: find.byType(ChatBubble3D), matching: bubbleText('Hi')));
    expect(t.getCenter(time).dy, closeTo(hi.center.dy, DS.s(6)));
    expect(t.getTopLeft(time).dx, greaterThan(hi.left));
    expect(t.getRect(time).right, lessThanOrEqualTo(hi.right + 0.5));
    await disposeSocial(t);
  });

  testWidgets('a long message wraps and the time sits below at the bottom right', (t) async {
    final long = List.filled(30, 'word').join(' ');
    await pumpSocial(t, DmRoomScreen(controller: controller(FakeChatApi()..roomResult = BuddyOk(roomOf())..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, text: long)], lastSeq: 1)))));
    final body = t.getRect(find.descendant(of: find.byType(ChatBubble3D), matching: bubbleText(long)));
    final time = find.descendant(of: find.byType(ChatBubble3D), matching: find.textContaining(RegExp(r'\d:\d\d')));
    expect(t.getRect(time).bottom, closeTo(body.bottom, DS.s(2)));
    expect(t.getRect(time).right, closeTo(body.right, DS.s(16)));
    await disposeSocial(t);
  });

  testWidgets('composer: the send button is centred in the capsule when the hint is one line', (t) async {
    await pumpSocial(t, DmRoomScreen(controller: controller(group([todayMsg(1, text: 'Hello all')]))));
    final capsule = t.getRect(find.byKey(const ValueKey('dm_capsule')));
    final send = t.getRect(find.byKey(const ValueKey('dm_send')));
    expect(send.center.dy, closeTo(capsule.center.dy, 0.6));
    await disposeSocial(t);
  });

  testWidgets('composer: a soft-wrapped single paragraph puts the send button at the bottom', (t) async {
    await pumpSocial(t, DmRoomScreen(controller: controller(group([todayMsg(1, text: 'Hello all')]))), scale: 1.6);
    await t.enterText(find.byKey(const ValueKey('dm_composer')), List.filled(40, 'word').join(' '));
    await t.pump();
    final capsule = t.getRect(find.byKey(const ValueKey('dm_capsule')));
    final send = t.getRect(find.byKey(const ValueKey('dm_send')));
    expect(send.center.dy, greaterThan(capsule.center.dy));
    await disposeSocial(t);
  });

  testWidgets('a message with a time at 1.6 text scale: the time stays inside the bubble body', (t) async {
    final long = List.filled(14, 'word').join(' ');
    await pumpSocial(t, DmRoomScreen(controller: controller(FakeChatApi()..roomResult = BuddyOk(roomOf())..messagesResult = BuddyOk(MessagesPage(items: [msgOf(1, text: long)], lastSeq: 1)))), width: 320, scale: 1.6);
    final body = t.getRect(find.descendant(of: find.byType(ChatBubble3D), matching: bubbleText(long)));
    final time = t.getRect(find.descendant(of: find.byType(ChatBubble3D), matching: find.textContaining(RegExp(r'\d:\d\d'))));
    expect(time.bottom, lessThanOrEqualTo(body.bottom + 0.5));
    expect(time.right, lessThanOrEqualTo(body.right + 0.5));
    expect(t.takeException(), isNull);
    await disposeSocial(t);
  });

  testWidgets('composer: the send button goes to the bottom once the text grows to several lines', (t) async {
    await pumpSocial(t, DmRoomScreen(controller: controller(group([todayMsg(1, text: 'Hello all')]))));
    await t.enterText(find.byKey(const ValueKey('dm_composer')), 'one\ntwo\nthree');
    await t.pump();
    final capsule = t.getRect(find.byKey(const ValueKey('dm_capsule')));
    final send = t.getRect(find.byKey(const ValueKey('dm_send')));
    expect(send.center.dy, greaterThan(capsule.center.dy));
    await disposeSocial(t);
  });

  testWidgets('group header art: plan shows the Plans art, event shows the Events art', (t) async {
    await pumpSocial(t, DmRoomScreen(controller: controller(group([todayMsg(1)]))));
    expect(find.descendant(of: find.byKey(const ValueKey('dm_trip_art')), matching: find.byWidgetPredicate((w) => w is Image && (w.image as AssetImage).assetName == HubArt.travelingCouple)), findsOneWidget);
    await disposeSocial(t);
    await pumpSocial(t, DmRoomScreen(controller: controller(group([todayMsg(1)], kind: 'event'))));
    expect(find.descendant(of: find.byKey(const ValueKey('dm_trip_art')), matching: find.byWidgetPredicate((w) => w is Image && (w.image as AssetImage).assetName == ListingArt.ferrisWheel)), findsOneWidget);
    await disposeSocial(t);
  });

  test('the chats list row of a group uses the same plan or event art', () {
    expect(SocialTripRoomRow.lookOf(RoomTrip.fromJson(tripJson())).$1, HubArt.travelingCouple);
    expect(SocialTripRoomRow.lookOf(RoomTrip.fromJson(tripJson(outingKind: 'event'))).$1, ListingArt.ferrisWheel);
  });
}
