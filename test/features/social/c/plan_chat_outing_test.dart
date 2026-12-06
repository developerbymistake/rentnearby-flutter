import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/requests/outing_limit_prompt.dart';
import 'package:bakhli/features/social/c/chat/chat_mute.dart';
import 'package:bakhli/features/social/c/chat/chat_strings_outing.dart';
import 'package:bakhli/features/social/c/chat/dm_room_screen.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/room_controller.dart';
import 'package:bakhli/features/social/shared/widgets/safety_guidelines_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/keyboard_probe.dart';
import '../../../support/page_keyboard_probe.dart';
import '../../../support/real_phone.dart';
import '../../outings/requests/requests_test_kit.dart' hide tripId;
import 'chat_fakes.dart';
import 'social_c_test_kit.dart';

const String roomId = 'r1';
const String tripId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

ChatRoomModel planRoom({bool owner = false, bool readOnly = false, bool only = false, String lock = 'none', bool canSend = true, bool muted = false}) =>
    ChatRoomModel.fromJson(roomJson(
      roomId: roomId,
      kind: 'T',
      lock: lock,
      canSend: canSend,
      muted: muted,
      trip: tripJson(tripId: tripId, title: 'Nainital trip', isOwner: owner, ownerName: 'Dev', onlyOwnerSends: only, readOnly: readOnly),
    ));

void main() {
  late RequestsKit kit;

  setUp(() {
    kit = RequestsKit();
    kit.catchPrompts();
    ChatMute.forgetAll();
  });

  tearDown(() {
    OutingLimitPrompt.debugReset();
    Get.reset();
  });

  RoomController controller(FakeChatApi api) => RoomController(roomId: roomId, api: api, transport: FakeTransport(), myId: () => myId, outings: kit.reads);

  FakeChatApi chat(ChatRoomModel room, {List<ChatMessageModel> messages = const []}) => FakeChatApi()
    ..roomResult = BuddyOk(room)
    ..messagesResult = BuddyOk(MessagesPage(items: messages, lastSeq: messages.isEmpty ? 0 : messages.last.seq));

  setUp(forgetToasts);

  Future<void> openMenu(WidgetTester t) async {
    await t.tap(find.byKey(const ValueKey('dm_room_more')));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  final talk = [msgOf(1, sender: 'u-aman', senderName: 'Aman', text: 'Hi all! Who is coming on Saturday?'), msgOf(2, sender: myId, text: 'Me and two friends')];

  group('C1 plan chat menu', () {
    testWidgets('member: Safety tips, Members, Leave plan, Report plan, Mute notifications', (t) async {
      await pumpSocial(t, DmRoomScreen(controller: controller(chat(planRoom(), messages: talk))));
      await openMenu(t);
      for (final l in [OutingStrings.safetyTips, OutingStrings.members, OutingStrings.leaveItem(OutingKind.plan), OutingStrings.reportItem(OutingKind.plan), OutingStrings.muteNotifications]) {
        expect(find.text(l), findsOneWidget, reason: l);
      }
      expect(find.text(ChatStrings.whoCanSend), findsNothing);
      await disposeSocial(t);
    });

    testWidgets('owner: Who can send and Banned members; no Leave and no Report', (t) async {
      await pumpSocial(t, DmRoomScreen(controller: controller(chat(planRoom(owner: true), messages: talk))));
      await openMenu(t);
      expect(find.text(ChatStrings.whoCanSend), findsOneWidget);
      expect(find.text(OutingStrings.bannedMembers), findsOneWidget);
      expect(find.text(OutingStrings.leaveItem(OutingKind.plan)), findsNothing);
      expect(find.text(OutingStrings.reportItem(OutingKind.plan)), findsNothing);
      await disposeSocial(t);
    });

    testWidgets('Mute notifications: one PUT {muted:true}, toast, then the menu offers Unmute', (t) async {
      kit.t.when('PUT', OutingPaths.chatMute(roomId), (c) => envelope({...roomJson(roomId: roomId, kind: 'T'), 'muted': c.body!['muted']}));
      await pumpSocial(t, DmRoomScreen(controller: controller(chat(planRoom(), messages: talk))));
      await openMenu(t);
      await t.tap(find.text(OutingStrings.muteNotifications));
      await pumpToast(t);
      expect(kit.callsTo('PUT', OutingPaths.chatMute(roomId)).single.body, {'muted': true});
      expect(find.text(OutingStrings.notificationsMuted), findsOneWidget);
      await drainToasts(t);
      expect(find.text(OutingStrings.notificationsMuted), findsNothing, reason: 'the toast is gone and no longer covers the menu button');
      await openMenu(t);
      expect(find.text(ChatStrings.unmuteNotifications), findsOneWidget);
      await disposeSocial(t);
    });

    testWidgets('a failed mute rolls back', (t) async {
      kit.t.when('PUT', OutingPaths.chatMute(roomId), (c) => throw refusal(c.path, 500, 'Boom'));
      final c = controller(chat(planRoom(), messages: talk));
      await pumpSocial(t, DmRoomScreen(controller: c));
      await openMenu(t);
      await t.tap(find.text(OutingStrings.muteNotifications));
      await pumpToast(t);
      expect(c.muted, isFalse);
      expect(find.text(OutingStrings.failed), findsOneWidget);
      await drainToasts(t);
      await disposeSocial(t);
    });
  });

  group('C4 / C4b', () {
    testWidgets('C4: no messages yet shows "This plan chat is quiet" and the composer', (t) async {
      await pumpSocial(t, DmRoomScreen(controller: controller(chat(planRoom()))));
      expect(find.text(OutingStrings.chatQuiet(OutingKind.plan)), findsOneWidget);
      expect(find.text(OutingStrings.sayHello), findsOneWidget);
      expect(find.byKey(const ValueKey('dm_composer')), findsOneWidget);
      await disposeSocial(t);
    });

    testWidgets('owner-only mode: the one-line bar replaces the composer', (t) async {
      await pumpSocial(t, DmRoomScreen(controller: controller(chat(planRoom(only: true), messages: talk))));
      expect(find.byKey(const ValueKey('dm_owner_only')), findsOneWidget);
      expect(find.text(OutingStrings.onlyCanSend('Dev')), findsOneWidget);
      expect(find.byKey(const ValueKey('dm_composer')), findsNothing);
      await disposeSocial(t);
    });

    testWidgets('free member after his message: "You sent your free message" with Plus to send (groupChat gate)', (t) async {
      await pumpSocial(t, DmRoomScreen(controller: controller(chat(planRoom(lock: RoomLock.plus, canSend: false), messages: talk))));
      expect(find.byKey(const ValueKey('dm_lock_plus')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('dm_chat_more_plus')));
      await t.pump(const Duration(milliseconds: 300));
      expect(kit.prompted.single, isA<OutingPlusRequired>());
      expect((kit.prompted.single as OutingPlusRequired).data.feature, 'groupChat');
      await disposeSocial(t);
    });

    testWidgets('ended plan (read-only + completed page): "This plan has ended" and no composer (X5)', (t) async {
      kit.t.when('GET', OutingPaths.trip(tripId), (_) => envelope(sample('outing_page_completed_member.json')));
      await pumpSocial(t, DmRoomScreen(controller: controller(chat(planRoom(readOnly: true, lock: RoomLock.readOnly, canSend: false), messages: talk))));
      expect(find.byKey(const ValueKey('dm_bar_ended')), findsOneWidget);
      expect(find.text(OutingStrings.hasEnded(OutingKind.plan)), findsOneWidget);
      expect(find.byKey(const ValueKey('dm_composer')), findsNothing);
      await disposeSocial(t);
    });

    test('read-only cause from the page: ended, locked owner, locked member, hidden', () {
      OutingPage p(Map<String, Object?> patch, String base) => OutingPage.fromJson({...sample(base), ...patch});
      expect(RoomController.causeOf(p({'status': 'completed'}, 'outing_page_member.json')), ReadOnlyCause.ended);
      expect(RoomController.causeOf(p({'locked': true}, 'outing_page_owner.json')), ReadOnlyCause.lockedOwner);
      expect(RoomController.causeOf(p({'readOnly': true}, 'outing_page_member.json')), ReadOnlyCause.lockedMember);
    });

    testWidgets('a send refused as read-only turns the composer into the read-only bar', (t) async {
      kit.t.when('GET', OutingPaths.trip(tripId), (c) => throw refusal(c.path, 404, 'TripNotFound'));
      final api = chat(planRoom(), messages: talk)..sendResults.add(const BuddyRefused(type: 'OutingReadOnly', statusCode: 409));
      await pumpSocial(t, DmRoomScreen(controller: controller(api)));
      await t.enterText(find.byKey(const ValueKey('dm_composer')), 'Hello');
      await t.pump();
      await t.tap(find.byKey(const ValueKey('dm_send')));
      await t.pump(const Duration(milliseconds: 400));
      expect(t.widget<TextField>(find.byKey(const ValueKey('dm_composer'))).controller!.text, 'Hello', reason: 'the refused text stays above the bar');
      expect(find.byKey(const ValueKey('dm_bar_read_only')), findsOneWidget);
      await disposeSocial(t);
    });
  });

  testWidgets('NewChatLimit on the first message to a non-friend opens L11 through the seam (RC-14)', (t) async {
    final api = FakeChatApi()
      ..preflightResult = BuddyOk(ChatPreflight.fromJson({'peer': personJson(peerId, 'Kavya Sharma'), 'canMessage': true, 'lock': 'none'}))
      ..startResult = const BuddyRefused(type: 'NewChatLimit', statusCode: 429, data: {'limit': 3, 'used': 3, 'canUpgrade': true});
    final c = RoomController(userId: peerId, api: api, transport: FakeTransport(), myId: () => myId, outings: kit.reads);
    await pumpSocial(t, DmRoomScreen(userId: peerId, controller: c));
    await t.enterText(find.byKey(const ValueKey('dm_composer')), 'Hi Kavya');
    await t.pump();
    await t.tap(find.byKey(const ValueKey('dm_send')));
    await t.pump(const Duration(milliseconds: 400));
    expect(kit.prompted.whereType<OutingNewChatLimit>(), hasLength(1));
    await disposeSocial(t);
  });

  for (final (size, scale) in const [(Size(360, 800), 1.0), (pageProbeSize, pageProbeTextScale)]) {
    testWidgets('KB3: per keyboard frame the composer rides the keyboard and the header stays (${sizeLabel(size)} @$scale)', (t) async {
      await pumpPhone(t, DmRoomScreen(controller: controller(chat(planRoom(), messages: talk))), size: size, textScale: scale, toastHost: true);
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final header = find.byKey(const ValueKey('dm_room_header'));
      final field = find.byKey(const ValueKey('dm_composer'));
      final row = find.ancestor(of: field, matching: find.byType(Row)).first;
      expect(find.descendant(of: row, matching: find.byKey(const ValueKey('dm_send'))), findsOneWidget, reason: 'the probe is the composer row (field + send)');
      final h = screenHeight(t);
      final gapClosed = h - t.getRect(row).bottom;
      // The field sits inside the CTA row, so the probe's "caret above the CTA" check does not apply; the caret is checked below.
      await t.showKeyboard(field);
      await t.pump();
      final frames = await probePageKeyboardFrames(t, header: header, cta: row);
      final open = frames.reduce((a, b) => a.inset >= b.inset ? a : b);
      expect(h - open.inset - open.cta.bottom, lessThanOrEqualTo(gapClosed + 0.5), reason: 'the composer rides the keyboard: no new gap opens under it');
      expect(h - t.getRect(row).bottom, closeTo(gapClosed, 0.5), reason: 'the composer goes back to the bottom');
      await setKeyboardInset(t, open.inset);
      final rowOpen = t.getRect(row);
      final caret = caretRectOf(t, field);
      expect(caret.top, greaterThanOrEqualTo(rowOpen.top - 0.5), reason: 'the caret is inside the composer row');
      expect(caret.bottom, lessThanOrEqualTo(rowOpen.bottom + 0.5), reason: 'the caret is inside the composer row');
      expect(caret.bottom, lessThanOrEqualTo(h - open.inset + 0.5), reason: 'the caret is above the keyboard');
      expect(caret.top, greaterThanOrEqualTo(t.getRect(header).bottom - 0.5), reason: 'the caret is below the fixed header');
      await setKeyboardInset(t, 0);
      await disposeSocial(t);
    });
  }

  group('ST1', () {
    testSevenSizes('plan chat with messages', () => DmRoomScreen(controller: controller(chat(planRoom(), messages: talk))));
    testSevenSizes('plan chat owner-only bar', () => DmRoomScreen(controller: controller(chat(planRoom(only: true), messages: talk))));
    testSevenSizes('plan chat menu', () => DmRoomScreen(controller: controller(chat(planRoom(), messages: talk))), check: (t, size, scale) async {
      await openMenu(t);
      expect(t.takeException(), isNull);
    });
  });

  group('goldens', () {
    testWidgets('frame C1', (t) async {
      await pumpSocial(t, DmRoomScreen(controller: controller(chat(planRoom(), messages: talk))), width: 392);
      await openMenu(t);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden('C1')));
      await disposeSocial(t);
    });

    testWidgets('frame C4', (t) async {
      await pumpSocial(t, DmRoomScreen(controller: controller(chat(planRoom()))), width: 392);
      await expectLater(find.byType(DmRoomScreen), matchesGoldenFile(golden('C4')));
      await disposeSocial(t);
    });

    testWidgets('frame C4b (owner-only bar)', (t) async {
      await pumpSocial(t, DmRoomScreen(controller: controller(chat(planRoom(only: true), messages: talk))), width: 392);
      await expectLater(find.byType(DmRoomScreen), matchesGoldenFile(golden('C4b')));
      await disposeSocial(t);
    });

    testWidgets('frame C6 (the existing first-open safety sheet)', (t) async {
      await pumpSocial(t, SheetHost(open: (c) => SafetyGuidelinesSheet.ask(c, firstName: 'Dev', group: true, accept: () async => null)), width: 392);
      await openHost(t);
      await precacheArt(t);
      expect(find.byType(Image), findsWidgets, reason: 'the sheet art is on screen and decoded before the capture');
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden('C6')));
      await disposeSocial(t);
    });
  });
}
