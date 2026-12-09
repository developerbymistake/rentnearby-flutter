import 'package:bakhli/config/shell_kind.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/c/chat/chats_strings.dart';
import 'package:bakhli/features/social/c/chat/dm_hub_bridge.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/official/official_chat_controller.dart';
import 'package:bakhli/features/social/c/chat/official/official_chat_models.dart';
import 'package:bakhli/features/social/c/chat/official/official_chat_row.dart';
import 'package:bakhli/features/social/c/chat/official/official_chat_screen.dart';
import 'package:bakhli/features/social/c/chat/official/official_chat_strings.dart';
import 'package:bakhli/features/social/c/chat/rooms_controller.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/screens/chats_list_screen.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:bakhli/widgets/verified_tick.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import 'chat_fakes.dart';
import 'official_chat_fakes.dart';
import 'social_c_test_kit.dart';

class _Me extends SocialMeApi {
  const _Me();

  @override
  Future<BuddyResult<SocialMe>> me() async => BuddyOk(
    SocialMe.fromJson(const {
      'counts': {
        'chatUnread': {
          'people': 0,
          'trips': 0,
          'requests': 0,
          'official': 2,
          'total': 2,
        },
      },
    }),
  );
}

class _Auth extends AuthController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

void main() {
  useBuddyRenderScale();
  setUp(() => HubLink.instance.stateRx.value = HubLinkState.connected);
  tearDown(() {
    HubLink.instance.stateRx.value = HubLinkState.reconnecting;
    Get.reset();
  });

  void seeker() {
    final auth = Get.put<AuthController>(_Auth());
    auth.shellKind.value = ShellKind.seeker;
    auth.roleKey.value = UserRoleKeys.seeker;
  }

  ({
    RoomsController rooms,
    OfficialChatController official,
    FakeOfficialApi api,
    FakeTransport transport,
  })
  setup({
    FakeOfficialApi? api,
    ChatUnread unread = const ChatUnread(
      people: 0,
      trips: 0,
      requests: 0,
      total: 1,
      official: 1,
    ),
  }) {
    final chatApi = FakeChatApi()
      ..pages[RoomBucket.people] = BuddyOk(
        RoomsPage(items: const [], unread: unread),
      )
      ..pages[RoomBucket.trips] = BuddyOk(
        RoomsPage(items: const [], unread: unread),
      )
      ..pages[RoomBucket.requests] = BuddyOk(
        RoomsPage(items: const [], unread: unread),
      );
    final transport = FakeTransport();
    final rooms = Get.put(
      RoomsController(api: chatApi, transport: transport, myId: () => myId),
      permanent: true,
    );
    rooms.unread.value = unread;
    final fake = api ?? FakeOfficialApi();
    final official = Get.put(
      OfficialChatController(api: fake, transport: transport),
      permanent: true,
    );
    return (rooms: rooms, official: official, api: fake, transport: transport);
  }

  group('wire', () {
    test('ChatUnread reads official and defaults to 0', () {
      expect(
        ChatUnread.fromJson({
          'people': 1,
          'trips': 2,
          'requests': 0,
          'official': 3,
          'total': 6,
        }).official,
        3,
      );
      expect(ChatUnread.fromJson({'people': 1, 'total': 1}).official, 0);
    });

    test(
      'OfficialPage and message parse the contract fields; the preview is the first line',
      () {
        final p = OfficialPage.fromJson({
          'items': [
            {
              'seq': 2,
              'body': '\n  Hello team\nsecond',
              'linkUrl': 'https://x.in/a',
              'createdAt': '2026-12-09T10:00:00Z',
              'isWelcome': false,
            },
            {'seq': 0, 'body': 'bad'},
          ],
          'hasMore': true,
          'lastReadSeq': 1,
          'muted': true,
          'maxSeq': 2,
        });
        expect(p.items.length, 1);
        expect(p.items.single.firstLine, 'Hello team');
        expect(p.items.single.linkUrl, 'https://x.in/a');
        expect(
          [p.hasMore, p.lastReadSeq, p.muted, p.maxSeq],
          [true, 1, true, 2],
        );
      },
    );

    test('the hub event OfficialChat becomes DmOfficialChatEvent', () async {
      final handlers = <String, void Function(List<Object?>?)>{};
      final port = _Port(handlers);
      final bridge = DmHubBridge.forTest();
      final events = <DmEvent>[];
      bridge.events.listen(events.add);
      bridge.attachPort(port);
      handlers['OfficialChat']!([
        {'seq': 7},
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(events.whereType<DmOfficialChatEvent>().single.seq, 7);
    });
  });

  group('controller', () {
    test('load fills messages, mute and the read marker', () async {
      final api =
          FakeOfficialApi(
              items: [
                officialMsg(1, welcome: true),
                officialMsg(2, body: 'Second'),
              ],
            )
            ..muted = true
            ..lastRead = 1;
      final s = setup(api: api);
      await s.official.load();
      expect(s.official.state.value, RoomsLoad.ready);
      expect(s.official.messages.map((m) => m.seq), [1, 2]);
      expect(s.official.latest!.body, 'Second');
      expect(s.official.muted.value, isTrue);
    });

    test('a failed first load is failed or offline, never ready', () async {
      final api = FakeOfficialApi()..pageResult = BuddyOffline<OfficialPage>();
      final s = setup(api: api);
      await s.official.load();
      expect(s.official.state.value, RoomsLoad.offline);
      api.pageResult = BuddyFailed<OfficialPage>(message: 'x');
      await s.official.load();
      expect(s.official.state.value, RoomsLoad.failed);
    });

    test(
      'markRead sends the newest seq once, clears the badge at once and takes the server totals',
      () async {
        final s = setup();
        s.api.readResult = const BuddyOk(
          ChatUnread(people: 0, trips: 0, requests: 0, total: 0),
        );
        await s.official.load();
        expect(s.rooms.unread.value.official, 1);
        final f = s.official.markRead();
        expect(s.rooms.unread.value.official, 0);
        expect(s.rooms.unread.value.total, 0);
        await f;
        await s.official.markRead();
        expect(s.api.reads, [1]);
      },
    );

    test(
      'a failed read puts the marker back so the next open retries',
      () async {
        final s = setup();
        s.api.readResult = BuddyFailed<ChatUnread>(message: 'x');
        await s.official.load();
        await s.official.markRead();
        await s.official.markRead();
        expect(s.api.reads, [1, 1]);
      },
    );

    test('the OfficialChat event fetches only the newer messages', () async {
      final s = setup();
      await s.official.load();
      s.api.items = [...s.api.items, officialMsg(2, body: 'News')];
      s.transport.controller.add(const DmOfficialChatEvent(2));
      await settle();
      expect(s.api.afterCalls, [1]);
      expect(s.official.messages.map((m) => m.seq), [1, 2]);
    });

    test(
      'the OfficialChat event refreshes the unread badge even when the chat was never opened',
      () async {
        Get.put(SocialMeController(api: const _Me()), permanent: true);
        final s = setup(unread: ChatUnread.zero);
        expect(s.official.state.value, isNot(RoomsLoad.ready));
        s.transport.controller.add(const DmOfficialChatEvent(2));
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(s.rooms.unread.value.official, 2);
      },
    );

    test('an open screen reads the new message by itself', () async {
      final s = setup();
      await s.official.load();
      s.official.screenOpened();
      s.api.items = [...s.api.items, officialMsg(2, body: 'News')];
      await s.official.refreshNew();
      await settle();
      expect(s.api.reads, contains(2));
    });

    test(
      'a reload that lands during refreshNew does not duplicate rows',
      () async {
        final s = setup();
        await s.official.load();
        s.api.items = [...s.api.items, officialMsg(2, body: 'News')];
        final fetch = s.official.refreshNew();
        final reload = s.official.load();
        await Future.wait([fetch, reload]);
        expect(s.official.messages.map((m) => m.seq), [1, 2]);
      },
    );

    test('older pages are put in front once', () async {
      final api = FakeOfficialApi(
        items: [officialMsg(1), officialMsg(2), officialMsg(3)],
      )..hasMore = true;
      final s = setup(api: api);
      await s.official.load();
      s.official.messages.removeRange(0, 2);
      await s.official.loadOlder();
      expect(s.official.messages.map((m) => m.seq), [1, 2, 3]);
      expect(api.beforeCalls, [3]);
    });

    test('mute is optimistic and goes back when the server refuses', () async {
      final s = setup();
      expect(await s.official.setMuted(true), isTrue);
      expect(s.official.muted.value, isTrue);
      s.api.muteOk = false;
      expect(await s.official.setMuted(false), isFalse);
      expect(s.official.muted.value, isTrue);
    });

    test('a session end empties the chat', () async {
      final s = setup();
      await s.official.load();
      s.transport.controller.add(const DmSessionEndedEvent('x'));
      await settle();
      expect(s.official.messages, isEmpty);
      expect(s.official.state.value, RoomsLoad.idle);
    });

    test('server unread keeps official through local bucket changes', () async {
      final s = setup(
        unread: const ChatUnread(
          people: 2,
          trips: 0,
          requests: 0,
          total: 3,
          official: 1,
        ),
      );
      s.rooms.applyOfficialRead(
        const ChatUnread(people: 2, trips: 0, requests: 0, total: 2),
      );
      expect(s.rooms.unread.value.official, 0);
      expect(s.rooms.unread.value.total, 2);
    });
  });

  group('Chats list', () {
    testWidgets(
      'a new traveller sees the pinned Bakhli row and no empty line; the chip counts it',
      (t) async {
        seeker();
        final s = setup();
        await s.official.load();
        await pumpSocial(t, const ChatsListScreen());
        await t.pump(const Duration(milliseconds: 600));
        expect(find.byKey(OfficialChatRow.rowKey), findsOneWidget);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is Text &&
                w.textSpan?.toPlainText().startsWith(
                      OfficialChatStrings.name,
                    ) ==
                    true,
          ),
          findsOneWidget,
        );
        expect(find.text('Welcome to Bakhli!'), findsOneWidget);
        expect(find.byKey(VerifiedTick.tickKey), findsOneWidget);
        expect(find.text(ChatsStrings.noChats), findsNothing);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('chat_filter_unread')),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );
        await disposeSocial(t);
      },
    );

    testWidgets(
      'Friends and Groups do not list it; Unread lists it only while it is unread',
      (t) async {
        seeker();
        final s = setup();
        await s.official.load();
        await pumpSocial(t, const ChatsListScreen());
        await t.pump(const Duration(milliseconds: 600));
        await t.tap(find.byKey(const ValueKey('chat_filter_friends')));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.byKey(OfficialChatRow.rowKey), findsNothing);
        await t.tap(find.byKey(const ValueKey('chat_filter_groups')));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.byKey(OfficialChatRow.rowKey), findsNothing);
        await t.tap(find.byKey(const ValueKey('chat_filter_unread')));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.byKey(OfficialChatRow.rowKey), findsOneWidget);
        s.rooms.applyOfficialRead();
        await t.pump(const Duration(milliseconds: 400));
        expect(find.byKey(OfficialChatRow.rowKey), findsNothing);
        await disposeSocial(t);
      },
    );

    testWidgets(
      'the pinned row shows before the first message is known, with a placeholder line',
      (t) async {
        seeker();
        setup(
          unread: ChatUnread.zero,
          api: FakeOfficialApi(items: []),
        );
        await pumpSocial(t, const ChatsListScreen());
        await t.pump(const Duration(milliseconds: 600));
        expect(find.byKey(OfficialChatRow.rowKey), findsOneWidget);
        expect(find.text(OfficialChatStrings.subtitle), findsOneWidget);
        expect(find.text(ChatsStrings.noChats), findsNothing);
        await disposeSocial(t);
      },
    );
  });

  group('conversation', () {
    testWidgets(
      'one welcome message, no composer, no bottom box, mute is the only menu item',
      (t) async {
        seeker();
        final s = setup();
        await pumpSocial(t, const OfficialChatScreen());
        await t.pump(const Duration(milliseconds: 400));
        expect(find.textContaining('Welcome to Bakhli!'), findsOneWidget);
        expect(find.text(OfficialChatStrings.subtitle), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        expect(find.textContaining('disappear'), findsNothing);
        expect(find.byKey(VerifiedTick.tickKey), findsOneWidget);
        expect(s.api.reads, [1]);
        expect(s.rooms.unread.value.official, 0);
        await t.tap(find.byTooltip('More').first);
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text('Mute notifications'), findsOneWidget);
        expect(find.textContaining('Report'), findsNothing);
        expect(find.textContaining('Block'), findsNothing);
        expect(find.textContaining('Delete'), findsNothing);
        await disposeSocial(t);
      },
    );

    testWidgets('the last message stays above the system bottom inset', (
      t,
    ) async {
      seeker();
      setup();
      t.view.viewPadding = FakeViewPadding(
        bottom: 48 * t.view.devicePixelRatio,
      );
      t.view.padding = FakeViewPadding(bottom: 48 * t.view.devicePixelRatio);
      addTearDown(t.view.resetPadding);
      addTearDown(t.view.resetViewPadding);
      await pumpSocial(t, const OfficialChatScreen());
      await t.pump(const Duration(milliseconds: 400));
      final bubble = t.getRect(find.textContaining('Welcome to Bakhli!').first);
      expect(
        bubble.bottom,
        lessThanOrEqualTo(
          t.view.physicalSize.height / t.view.devicePixelRatio - 48,
        ),
      );
      await disposeSocial(t);
    });

    testWidgets('a message with a link shows the link button', (t) async {
      seeker();
      setup(
        api: FakeOfficialApi(
          items: [
            officialMsg(1, welcome: true),
            officialMsg(
              2,
              body: 'Fair on Sunday',
              link: 'https://bakhli.app/e',
            ),
          ],
        ),
      );
      await pumpSocial(t, const OfficialChatScreen());
      await t.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('Fair on Sunday'), findsOneWidget);
      expect(find.text(OfficialChatStrings.openLink), findsOneWidget);
      await disposeSocial(t);
    });

    testWidgets('a failed load shows the error card with Retry', (t) async {
      seeker();
      final s = setup(
        api: FakeOfficialApi()..pageResult = BuddyOffline<OfficialPage>(),
      );
      await pumpSocial(t, const OfficialChatScreen());
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Retry'), findsOneWidget);
      s.api.pageResult = null;
      await t.tap(find.text('Retry'));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('Welcome to Bakhli!'), findsOneWidget);
      await disposeSocial(t);
    });
  });
}

class _Port implements DmHubPort {
  _Port(this.handlers);

  final Map<String, void Function(List<Object?>?)> handlers;

  @override
  bool get connected => true;

  @override
  void on(String event, void Function(List<Object?>?) handler) =>
      handlers[event] = handler;

  @override
  void off(String event) => handlers.remove(event);

  @override
  Future<Object?> invoke(String method, List<Object> args) async => null;
}
