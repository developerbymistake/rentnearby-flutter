import 'package:bakhli/features/friends/friends_strings.dart';
import 'package:bakhli/features/friends/screens/friends_screen.dart';
import 'package:bakhli/features/friends/widgets/friends_hub_empty.dart';
import 'package:bakhli/features/friends/widgets/friends_hub_header.dart';
import 'package:bakhli/features/friends/widgets/friends_list_tab.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/five_sizes.dart';
import '../../support/keyboard_probe.dart';
import '../outings/data/fake_outing_transport.dart';
import '../social/shared/social_test_support.dart';
import 'friends_test_kit.dart';

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  FakeOutingTransport withFriends(List<Map<String, dynamic>> items, {int? count}) {
    final t = installFriends();
    t.when('GET', OutingPaths.friends, (c) {
      final q = c.params?['q'] as String?;
      final hits = q == null ? items : [for (final f in items) if ((f['person'] as Map)['name'].toString().toLowerCase().contains(q.toLowerCase())) f];
      return page(hits, count: q == null ? (count ?? items.length) : null);
    });
    return t;
  }

  testWidgets('P6: search, the count label and a Message pill per friend', (t) async {
    withFriends([friend('k1', 'Karan Mehta'), friend('s1', 'Sneha Kapoor'), friend('v1', 'Vikram Negi')], count: 12);
    await pumpSocial(t, const FriendsScreen());
    expect(find.text(FriendsStrings.friends), findsNWidgets(2), reason: 'page title and tab label');
    expect(find.byKey(FriendsListTab.searchKey), findsOneWidget);
    expect(find.text(FriendsStrings.friendsCount(12)), findsOneWidget);
    expect(find.byKey(FriendsListTab.messageKey('k1')), findsOneWidget);
    expect(find.text('Karan Mehta'), findsOneWidget);
  });

  testWidgets('P6: server search (q, debounce) and the no-result line', (t) async {
    final tr = withFriends([friend('k1', 'Karan Mehta'), friend('s1', 'Sneha Kapoor')]);
    await pumpSocial(t, const FriendsScreen());
    await t.enterText(find.descendant(of: find.byKey(FriendsListTab.searchKey), matching: find.byType(TextField)), 'sne');
    await t.pump(const Duration(milliseconds: 350));
    await settle(t);
    expect(find.text('Sneha Kapoor'), findsOneWidget);
    expect(find.text('Karan Mehta'), findsNothing);
    expect(tr.calls.last.params!['q'], 'sne');
    await t.enterText(find.descendant(of: find.byKey(FriendsListTab.searchKey), matching: find.byType(TextField)), 'zzz');
    await t.pump(const Duration(milliseconds: 350));
    await settle(t);
    expect(find.text('Sneha Kapoor'), findsNothing);
    expect(find.text(FriendsStrings.noMatch), findsOneWidget);
    expect(find.byKey(FriendsListTab.searchKey), findsOneWidget);
  });

  testWidgets('clearing a search with no result never shows the no-friends state', (t) async {
    final tr = withFriends([friend('k1', 'Karan Mehta')]);
    await pumpSocial(t, const FriendsScreen());
    final field = find.descendant(of: find.byKey(FriendsListTab.searchKey), matching: find.byType(TextField));
    await t.enterText(field, 'zzz');
    await t.pump(const Duration(milliseconds: 350));
    await settle(t);
    expect(find.text(FriendsStrings.noMatch), findsOneWidget);
    await t.enterText(field, '');
    await t.pump();
    expect(find.text(FriendsStrings.noFriends), findsNothing);
    await settle(t);
    expect(find.text(FriendsStrings.noFriends), findsNothing);
    expect(find.text('Karan Mehta'), findsOneWidget);
    expect(tr.calls.last.params?['q'], isNull);
  });

  testWidgets('P6e: no friends yet: the search stays, two lines and Explore travellers (no count)', (t) async {
    withFriends(const []);
    await pumpSocial(t, const FriendsScreen());
    expect(find.byKey(FriendsListTab.searchKey), findsOneWidget);
    expect(find.text(FriendsStrings.noFriends), findsOneWidget);
    expect(find.text(FriendsStrings.noFriendsLine), findsOneWidget);
    expect(find.byKey(FriendsHubEmpty.actionKey), findsOneWidget);
    expect(find.text(FriendsStrings.exploreTravellers), findsOneWidget);
    expect(find.text(FriendsStrings.friendsCount(0)), findsNothing);
  });

  testWidgets('keyboard probe: the header stays and the search field stays visible (KB1)', (t) async {
    withFriends([friend('k1', 'Karan Mehta')]);
    await pumpAtSize(t, const FriendsScreen(), const Size(360, 640));
    await settle(t);
    final field = find.descendant(of: find.byKey(FriendsListTab.searchKey), matching: find.byType(TextField));
    await probeKeyboard(t, header: find.byType(FriendsHubHeader), cta: find.byKey(FriendsListTab.bodyKey), field: field);
  });

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('P6 fits at ${sizeLabel(size)} @$scale', (t) async {
        withFriends([friend('k1', 'Karan Mehta Singh Bisht'), friend('s1', 'Sneha Kapoor')]);
        await pumpAtSize(t, const FriendsScreen(), size, textScale: scale);
        await settle(t);
        expect(t.takeException(), isNull);
      });
    }
  }
}
