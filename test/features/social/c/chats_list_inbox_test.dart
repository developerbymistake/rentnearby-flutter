import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/shell_kind.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/chat_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_chat.dart';
import 'package:bakhli/features/buddy/shared/buddy_look.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/c/chat/chat_requests_screen.dart';
import 'package:bakhli/features/social/c/chat/chats_inbox_widgets.dart';
import 'package:bakhli/features/social/c/chat/chats_strings.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/rooms_controller.dart';
import 'package:bakhli/features/social/c/chat/chat_strings_outing.dart';
import 'package:bakhli/features/social/c/widgets/icon_title_header.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/models/conversation_model.dart';
import 'package:bakhli/screens/chats_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/keyboard_probe.dart';
import '../../../support/page_keyboard_probe.dart';
import '../../../support/real_phone.dart';
import 'chat_fakes.dart';
import 'social_c_test_kit.dart';

class _Auth extends AuthController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _FakeChat extends ChatController {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> loadConversations({bool forceRefresh = false}) async {
    conversations.value = [
      ConversationModel(
        id: 'c1',
        listingType: 'Stay',
        listingId: 'l1',
        listingTitle: 'Deodar Cottage',
        otherPartyId: 'o1',
        otherPartyName: 'Meera Joshi',
        isOwner: false,
        status: 'Active',
        lastMessageAt: DateTime.utc(2026, 11, 26, 8),
        lastMessagePreview: 'Yes, dates are free',
        unreadCount: 0,
      ),
    ];
  }
}

void main() {
  useBuddyRenderScale();
  tearDown(Get.reset);

  void seeker(ShellKind shell, String role) {
    final auth = Get.put<AuthController>(_Auth());
    auth.shellKind.value = shell;
    auth.roleKey.value = role;
    Get.put<ChatController>(_FakeChat());
  }

  RoomsController rooms({List<ChatRoomModel>? trips, List<ChatRoomModel>? requests, ChatUnread unread = ChatUnread.zero}) {
    final api = FakeChatApi()
      ..pages[RoomBucket.people] = BuddyOk(RoomsPage(items: [roomOf(roomId: 'p1', preview: 'See you at 7 near ISBT', unread: 2)], unread: unread))
      ..pages[RoomBucket.trips] = BuddyOk(RoomsPage(
          items: trips ?? [roomOf(roomId: 't1', kind: 'T', preview: 'Rohan: Booked the cab', trip: {'tripId': 'x', 'title': 'Manali', 'memberCount': 4})], unread: unread))
      ..pages[RoomBucket.requests] = BuddyOk(RoomsPage(
          items: requests ?? [roomOf(roomId: 'q1', status: 'Request', iStarted: false, unread: 5, preview: 'Are you also going to Auli? I am free on 2 Dec and also on the 3rd and the 4th')],
          unread: unread));
    return Get.put(RoomsController(api: api, transport: FakeTransport(), myId: () => myId), permanent: true);
  }

  Future<void> tapChip(WidgetTester t, ChatFilter f) async {
    await t.tap(find.byKey(ValueKey('chat_filter_${f.name}')));
    await t.pump(const Duration(milliseconds: 400));
  }

  for (final w in socialWidths) {
    for (final s in socialScales) {
      testWidgets('I-6 seeker Chats is one list of people, groups and stays with All, Unread, Groups chips (${w.toInt()} x$s)', (t) async {
        seeker(ShellKind.seeker, UserRoleKeys.seeker);
        rooms();
        await pumpSocial(t, const ChatsListScreen(), width: w, scale: s);
        expect(find.byKey(const ValueKey('social_rooms_tabs')), findsNothing);
        expect(find.text('Inbox'), findsNothing);
        expect(find.text('Trip - Group'), findsNothing);
        expect(find.byKey(const ValueKey('chat_filter_chips')), findsOneWidget);
        for (final label in [ChatsStrings.all, ChatsStrings.unread, ChatsStrings.groups]) {
          expect(find.text(label), findsOneWidget);
        }
        expect(find.text('See you at 7 near ISBT'), findsOneWidget);
        expect(find.byKey(const ValueKey('social_trip_room_t1')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const ValueKey('social_trip_room_t1')), matching: find.text(ChatsStrings.groupTag)), findsOneWidget);
        expect(find.text('Yes, dates are free'), findsOneWidget);
        expect(find.byKey(const ValueKey('social_request_q1')), findsNothing);
        expect(t.takeException(), isNull);
        await disposeSocial(t);
      });
    }
  }

  testWidgets('keyboard per frame on search (320x568 @1.3): header, search and the first rows never move', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    rooms();
    await pumpPhone(t, const ChatsListScreen(), size: pageProbeSize, textScale: pageProbeTextScale, toastHost: true);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.byTooltip('Search'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final field = find.byType(TextField).first;
    await t.showKeyboard(field);
    await t.pump();
    final header = t.getRect(find.byType(IconTitleHeader));
    final search = t.getRect(field);
    final row = t.getRect(find.byKey(const ValueKey('social_room_p1')));
    void still(double kb) {
      expect(t.getRect(find.byType(IconTitleHeader)), header, reason: 'header still at inset $kb');
      expect(t.getRect(field), search, reason: 'search still at inset $kb');
      expect(t.getRect(find.byKey(const ValueKey('social_room_p1'))), row, reason: 'the first row does not jump at inset $kb');
    }

    await animateKeyboardInset(t, to: (568 * pageKeyboardShare).roundToDouble(), onFrame: still);
    await animateKeyboardInset(t, from: (568 * pageKeyboardShare).roundToDouble(), to: 0, onFrame: still);
    expect(t.takeException(), isNull);
    await disposeSocial(t);
  });

  testWidgets('the list is newest first across people, groups and stays', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    rooms(trips: [
      ChatRoomModel.fromJson({...roomJson(roomId: 't1', kind: 'T', preview: 'Rohan: Booked the cab', trip: {'tripId': 'x', 'title': 'Manali', 'memberCount': 4}), 'lastMessageAt': '2026-11-26T10:00:00Z'}),
    ]);
    await pumpSocial(t, const ChatsListScreen());
    final trip = t.getTopLeft(find.byKey(const ValueKey('social_trip_room_t1'))).dy;
    final person = t.getTopLeft(find.byKey(const ValueKey('social_room_p1'))).dy;
    final stay = t.getTopLeft(find.text('Yes, dates are free')).dy;
    expect(trip, lessThan(person));
    expect(person, lessThan(stay));
    await disposeSocial(t);
  });

  for (final w in socialWidths) {
    for (final s in socialScales) {
      testWidgets('Chats header: back and title, then search, requests and more on the right, no title icon (${w.toInt()} x$s)', (t) async {
        seeker(ShellKind.seeker, UserRoleKeys.seeker);
        rooms();
        await pumpSocial(t, const ChatsListScreen(), width: w, scale: s);
        expect(find.byType(IconTitleHeader), findsOneWidget);
        expect(find.byType(ModuleTitleBar), findsNothing);
        expect(find.text('Messages'), findsNothing);
        expect(find.byKey(const ValueKey('icon_title_art')), findsNothing);
        final back = t.getRect(find.byTooltip('Back'));
        final title = t.getRect(find.text(ChatsStrings.title));
        final search = t.getRect(find.byTooltip('Search'));
        final requests = t.getRect(find.byKey(const ValueKey('chat_requests_button')));
        final more = t.getRect(find.byTooltip(ChatsStrings.more));
        expect(title.center.dy, closeTo(back.center.dy, 1));
        expect(title.left, greaterThan(back.right));
        expect(search.left, greaterThanOrEqualTo(title.right));
        expect(requests.left, greaterThan(search.right));
        expect(more.left, greaterThan(requests.right));
        expect(requests.height, closeTo(search.height, 0.5));
        expect(more.center.dy, closeTo(back.center.dy, 1));
        expect(t.takeException(), isNull);
        await disposeSocial(t);
      });
    }
  }

  testWidgets('Groups chip shows only trip groups, without the GROUP tag', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    rooms();
    await pumpSocial(t, const ChatsListScreen());
    await tapChip(t, ChatFilter.groups);
    expect(find.byKey(const ValueKey('social_trip_room_t1')), findsOneWidget);
    expect(find.byKey(const ValueKey('social_trip_room_tag')), findsNothing);
    expect(find.byKey(const ValueKey('social_room_p1')), findsNothing);
    expect(find.text('Yes, dates are free'), findsNothing);
    await tapChip(t, ChatFilter.all);
    expect(find.byKey(const ValueKey('social_room_p1')), findsOneWidget);
    await disposeSocial(t);
  });

  testWidgets('Groups chip with no group shows the trip chats empty card', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    rooms(trips: const []);
    await pumpSocial(t, const ChatsListScreen());
    await tapChip(t, ChatFilter.groups);
    expect(find.text(ChatStrings.noTripChats), findsOneWidget);
    await disposeSocial(t);
  });

  testWidgets('Unread chip carries the unread count and keeps only unread chats', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    rooms(unread: const ChatUnread(people: 2, trips: 1, requests: 5, total: 8));
    await pumpSocial(t, const ChatsListScreen());
    expect(find.descendant(of: find.byKey(const ValueKey('chat_filter_unread')), matching: find.text('3')), findsOneWidget);
    await tapChip(t, ChatFilter.unread);
    expect(find.byKey(const ValueKey('social_room_p1')), findsOneWidget);
    expect(find.byKey(const ValueKey('social_trip_room_t1')), findsNothing);
    expect(find.text('Yes, dates are free'), findsNothing);
    await disposeSocial(t);
  });

  testWidgets('Unread chip with nothing unread shows its empty card', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    final api = FakeChatApi();
    Get.put(RoomsController(api: api, transport: FakeTransport(), myId: () => myId), permanent: true);
    await pumpSocial(t, const ChatsListScreen());
    await tapChip(t, ChatFilter.unread);
    expect(find.text(ChatsStrings.noUnread), findsOneWidget);
    await disposeSocial(t);
  });

  testWidgets('search finds trip groups by name, only the joined ones', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    rooms(trips: [
      roomOf(roomId: 't1', kind: 'T', preview: 'Rohan: Booked the cab', trip: {'tripId': 'x', 'title': 'Manali', 'memberCount': 4}),
      roomOf(roomId: 't9', kind: 'T', lock: RoomLock.left, preview: 'Old plan', trip: {'tripId': 'y', 'title': 'Manali old', 'memberCount': 2}),
    ]);
    await pumpSocial(t, const ChatsListScreen());
    await t.tap(find.byTooltip('Search'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byTooltip('Close search'), findsOneWidget);
    expect(find.byKey(const ValueKey('chat_filter_chips')), findsOneWidget);
    await t.enterText(find.byType(TextField), 'mana');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('social_trip_room_t1')), findsOneWidget);
    expect(find.byKey(const ValueKey('social_trip_room_t9')), findsNothing);
    expect(find.byKey(const ValueKey('social_room_p1')), findsNothing);
    expect(find.text('Yes, dates are free'), findsNothing);
    await t.enterText(find.byType(TextField), 'kavya');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('social_room_p1')), findsOneWidget);
    expect(find.byKey(const ValueKey('social_trip_room_t1')), findsNothing);
    await disposeSocial(t);
  });

  testWidgets('Requests button shows the pink count and opens the Chat requests page', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    rooms();
    await pumpSocial(t, const ChatsListScreen(), pages: [
      GetPage(name: AppRoutes.chatRequests, page: () => const ChatRequestsScreen()),
    ]);
    final badge = find.byKey(const ValueKey('chat_requests_count'));
    expect(find.descendant(of: badge, matching: find.text('1')), findsOneWidget);
    expect((t.widget<Container>(find.descendant(of: badge, matching: find.byType(Container)).first).decoration! as BoxDecoration).color, BuddyLook.countBadge);
    await t.tap(find.byKey(const ValueKey('chat_requests_button')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(ChatRequestsScreen), findsOneWidget);
    expect(find.text(ChatsStrings.requestsTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('social_request_q1')), findsOneWidget);
    await disposeSocial(t);
  });

  testWidgets('the three-dot menu offers Blocked people', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    rooms();
    await pumpSocial(t, const ChatsListScreen());
    await t.tap(find.byTooltip(ChatsStrings.more));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(ChatsStrings.blockedPeople), findsOneWidget);
    await disposeSocial(t);
  });

  testWidgets('people rows show short names', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    rooms();
    await pumpSocial(t, const ChatsListScreen());
    expect(find.descendant(of: find.byKey(const ValueKey('social_room_p1')), matching: find.text('Kavya S.')), findsOneWidget);
    expect(find.text('Kavya Sharma'), findsNothing);
    await disposeSocial(t);
  });

  testWidgets('owner shell keeps the listing-only list: title Chats, no chips, no requests or menu button', (t) async {
    seeker(ShellKind.stayOwner, UserRoleKeys.stayOwner);
    rooms();
    await pumpSocial(t, const ChatsListScreen());
    expect(find.text(ChatsStrings.title), findsOneWidget);
    expect(find.byKey(const ValueKey('chat_filter_chips')), findsNothing);
    expect(find.byKey(const ValueKey('chat_requests_button')), findsNothing);
    expect(find.byTooltip(ChatsStrings.more), findsNothing);
    expect(find.byTooltip('Search'), findsOneWidget);
    expect(find.text('Yes, dates are free'), findsOneWidget);
    expect(find.text('See you at 7 near ISBT'), findsNothing);
    await disposeSocial(t);
  });

  testWidgets('people cards carry no sticker and use the person colour', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    rooms();
    await pumpSocial(t, const ChatsListScreen());
    final card = t.widget<ChatThreadCard>(find.byKey(const ValueKey('social_room_p1')));
    expect(card.sticker, isNull);
    expect(card.compactTop, isTrue);
    expect(card.avatarGradient, BuddyLook.avatarGradient(peerId));
    await disposeSocial(t);
  });

  testWidgets('trip row members line starts with the title when there are no faces', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    rooms();
    await pumpSocial(t, const ChatsListScreen());
    await tapChip(t, ChatFilter.groups);
    expect(t.getTopLeft(find.text(ChatStrings.members(4))).dx, t.getTopLeft(find.text('Manali').last).dx);
    await disposeSocial(t);
  });

  testWidgets('trip row shows member initials when there are no photos', (t) async {
    seeker(ShellKind.seeker, UserRoleKeys.seeker);
    rooms(trips: [roomOf(roomId: 't2', kind: 'T', trip: {'tripId': 'y', 'title': 'Auli', 'memberCount': 4, 'memberInitials': ['R', 'M', 'A']})]);
    await pumpSocial(t, const ChatsListScreen());
    final row = find.byKey(const ValueKey('social_trip_room_t2'));
    for (final i in ['R', 'M', 'A']) {
      expect(find.descendant(of: row, matching: find.text(i)), findsOneWidget);
    }
    final card = t
        .widgetList<Container>(find.descendant(of: row, matching: find.byType(Container)))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((d) => d.boxShadow != null);
    expect(card.borderRadius, DS.br(CardRadius.card));
    await disposeSocial(t);
  });

  group('Chat requests page', () {
    testWidgets('rows look like chat rows: name, one-line preview, time and pink count, no action buttons', (t) async {
      final c = rooms();
      await pumpSocial(t, ChatRequestsScreen(rooms: c));
      expect(find.text(ChatsStrings.requestsTitle), findsOneWidget);
      expect(find.text(ChatStrings.requestCount(1)), findsOneWidget);
      expect(ChatStrings.requestCount(2), '2 chat requests');
      final row = find.byKey(const ValueKey('social_request_q1'));
      expect(find.descendant(of: row, matching: find.text('Kavya S.')), findsOneWidget);
      final preview = t.widget<Text>(find.descendant(of: row, matching: find.textContaining('Are you also going to Auli?')));
      expect(preview.maxLines, 1);
      expect(find.descendant(of: row, matching: find.text('5')), findsOneWidget);
      for (final gone in ['Reply', 'Report · Block', 'Block']) {
        expect(find.descendant(of: row, matching: find.text(gone)), findsNothing);
      }
      expect(find.descendant(of: row, matching: find.text(ChatStrings.delete)), findsNothing);
      expect(find.textContaining('On Free'), findsNothing);
      expect(t.takeException(), isNull);
      await disposeSocial(t);
    });

    testWidgets('an empty page shows only the no-requests title, no plan sentence', (t) async {
      final c = rooms(requests: const []);
      await pumpSocial(t, ChatRequestsScreen(rooms: c));
      expect(find.text(ChatStrings.noRequests), findsOneWidget);
      expect(find.textContaining('On Free'), findsNothing);
      expect(find.byKey(const ValueKey('chat_requests_count_line')), findsNothing);
      await disposeSocial(t);
    });
  });
}
