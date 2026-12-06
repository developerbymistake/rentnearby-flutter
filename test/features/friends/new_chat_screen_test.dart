import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/friends/friends_strings.dart';
import 'package:bakhli/features/friends/screens/new_chat_screen.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/friends/widgets/friend_list_parts.dart';
import 'package:bakhli/features/friends/widgets/friend_row.dart';
import 'package:bakhli/features/friends/widgets/plus_crown.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/social/c/chat/chats_strings.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/five_sizes.dart';
import '../../support/keyboard_probe.dart';
import '../outings/data/fake_outing_transport.dart';
import '../social/shared/social_test_support.dart';
import 'friends_test_kit.dart';

// withRetry waits 2 s then 5 s on a network error before the third and last try.
Future<void> pastRetryBackoff(WidgetTester t) async {
  await t.pump(const Duration(seconds: 2));
  await t.pump(const Duration(seconds: 5));
  await settle(t);
}

Map<String, dynamic> _plusFriend(String id, String name) => {'person': person(id, name, plus: true), 'since': '2026-11-20T09:00:00Z'};

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  FakeOutingTransport withFriends(List<Map<String, dynamic>> items, {int? count}) {
    final t = installFriends();
    t.when('GET', OutingPaths.friends, (c) {
      final q = c.params?['q'] as String?;
      final hits = q == null ? items : [for (final f in items) if ((f['person'] as Map)['name'].toString().toLowerCase().startsWith(q.toLowerCase())) f];
      return page(hits, count: q == null ? (count ?? items.length) : null);
    });
    return t;
  }

  Finder field() => find.descendant(of: find.byKey(NewChatScreen.searchKey), matching: find.byType(TextField));

  testWidgets('NC1: title New chat, search, count, friend cards with name and Plus crown, no age, no Message pill, no menu', (t) async {
    withFriends([_plusFriend('k1', 'Karan Mehta'), friend('m1', 'Meera Joshi')], count: 12);
    await pumpSocial(t, const NewChatScreen());
    expect(find.text(ChatsStrings.newChat), findsOneWidget);
    expect(find.byKey(NewChatScreen.searchKey), findsOneWidget);
    expect(find.text(FriendsStrings.friendsCount(12)), findsOneWidget);
    expect(find.text('Karan Mehta'), findsOneWidget);
    expect(find.text('Karan Mehta, 26'), findsNothing);
    final karan = find.byKey(NewChatScreen.rowKey('k1'));
    expect(t.widget<PlusCrown>(find.descendant(of: karan, matching: find.byType(PlusCrown))).show, isTrue);
    expect(find.byType(RowPill), findsNothing);
    expect(find.text(FriendsStrings.message), findsNothing);
    expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
    expect(find.text(FriendsStrings.addFriend), findsNothing);
    expect(find.text(FriendsStrings.findByUsername), findsNothing);
  });

  testWidgets('issue 9: back button and title New chat share one row, search sits right under', (t) async {
    withFriends([friend('m1', 'Meera Joshi')]);
    await pumpSocial(t, const NewChatScreen());
    final back = t.getRect(find.byIcon(Icons.chevron_left_rounded));
    final title = t.getRect(find.text(ChatsStrings.newChat));
    expect(title.left, greaterThan(back.right));
    expect(title.center.dy, closeTo(back.center.dy, back.height / 2));
    expect(t.getRect(find.byKey(NewChatScreen.searchKey)).top, lessThan(back.bottom + 40));
  });

  testWidgets('NC1: tapping anywhere on the card opens the direct chat with that friend', (t) async {
    withFriends([friend('k1', 'Karan Mehta')]);
    Map<String, dynamic>? args;
    await pumpSocial(t, const NewChatScreen(), pages: [
      GetPage<dynamic>(name: AppRoutes.dmRoom, page: () {
        args = Get.arguments as Map<String, dynamic>;
        return const Scaffold(body: Text('dm'));
      }),
    ]);
    final card = t.getRect(find.descendant(of: find.byKey(NewChatScreen.rowKey('k1')), matching: find.byType(Tap3D)).first);
    await t.tapAt(Offset(card.right - 12, card.center.dy));
    await settle(t);
    expect(find.text('dm'), findsOneWidget);
    expect(args?['userId'], 'k1');
    expect(args?['name'], 'Karan Mehta');
  });

  testWidgets('NC1b: name prefix search on the server; the count hides while searching', (t) async {
    final tr = withFriends([friend('k1', 'Karan Mehta'), friend('k2', 'Kavya Rawat'), friend('s1', 'Sneha Kapoor')], count: 3);
    await pumpSocial(t, const NewChatScreen());
    await t.enterText(field(), 'Ka');
    await t.pump(const Duration(milliseconds: 350));
    await settle(t);
    expect(tr.calls.last.params!['q'], 'Ka');
    expect(find.text('Karan Mehta'), findsOneWidget);
    expect(find.text('Kavya Rawat'), findsOneWidget);
    expect(find.text('Sneha Kapoor'), findsNothing);
    expect(find.text(FriendsStrings.friendsCount(3)), findsNothing);
  });

  testWidgets('NC1c: no match shows one line and keeps the search field', (t) async {
    withFriends([friend('k1', 'Karan Mehta')]);
    await pumpSocial(t, const NewChatScreen());
    await t.enterText(field(), 'Zor');
    await t.pump(const Duration(milliseconds: 350));
    await settle(t);
    expect(find.text('Karan Mehta'), findsNothing);
    expect(find.text(FriendsStrings.noMatch), findsOneWidget);
    expect(find.byKey(NewChatScreen.searchKey), findsOneWidget);
  });

  testWidgets('NC1d: no friends yet: search and heading stay with one line, no count, no Add friend, no Find by username', (t) async {
    withFriends(const []);
    await pumpSocial(t, const NewChatScreen());
    expect(find.byKey(PeopleStates.emptyLineKey), findsOneWidget);
    expect(find.text(FriendsStrings.noFriends), findsOneWidget);
    expect(find.byType(StateCard), findsNothing, reason: 'no art and no button in an empty section');
    expect(find.byKey(NewChatScreen.searchKey), findsOneWidget);
    expect(find.text(FriendsStrings.friendsCount(0)), findsNothing);
    expect(find.text(FriendsStrings.addFriend), findsNothing);
    expect(find.text(FriendsStrings.findByUsername), findsNothing);
  });

  testWidgets('NC1f: offline shows the error card with Retry and no search field', (t) async {
    final tr = installFriends();
    tr.when('GET', OutingPaths.friends, (c) => throw DioException(requestOptions: RequestOptions(path: c.path), type: DioExceptionType.connectionError));
    await pumpSocial(t, const NewChatScreen());
    await pastRetryBackoff(t);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byKey(NewChatScreen.searchKey), findsNothing);
  });

  testWidgets('keyboard probe: the header and the search field stay put (T11)', (t) async {
    withFriends([friend('k1', 'Karan Mehta')]);
    await pumpAtSize(t, const NewChatScreen(), const Size(360, 640));
    await settle(t);
    final search = t.getRect(field());
    await probeKeyboard(t, header: find.byType(PageHeader3D), cta: find.byKey(NewChatScreen.bodyKey), field: field());
    expect(t.getRect(field()), search);
  });

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('NC1 fits at ${sizeLabel(size)} @$scale', (t) async {
        withFriends([_plusFriend('k1', 'Karan Mehta Singh Bisht Rawat'), friend('s1', 'Sneha Kapoor')]);
        await pumpAtSize(t, const NewChatScreen(), size, textScale: scale);
        await settle(t);
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('frame NC1 golden', (t) async {
    withFriends([_plusFriend('k1', 'Karan Mehta'), friend('m1', 'Meera Joshi'), friend('r1', 'Riya Bisht')], count: 12);
    await pumpAtSize(t, const NewChatScreen(), const Size(392, 800));
    await settle(t);
    await expectLater(find.byType(NewChatScreen), matchesGoldenFile('goldens/NC1.png'));
  });

  testWidgets('frame NC1d golden', (t) async {
    withFriends(const []);
    await pumpAtSize(t, const NewChatScreen(), const Size(392, 800));
    await settle(t);
    await expectLater(find.byType(NewChatScreen), matchesGoldenFile('goldens/NC1d.png'));
  });
}
