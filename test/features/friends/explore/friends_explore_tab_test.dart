import 'package:bakhli/features/explore/home/explore_strings.dart';
import 'package:bakhli/features/friends/data/friends_api.dart';
import 'package:bakhli/features/friends/explore/friends_explore_controller.dart';
import 'package:bakhli/features/friends/explore/friends_explore_model.dart';
import 'package:bakhli/features/friends/explore/friends_explore_strings.dart';
import 'package:bakhli/features/friends/explore/friends_explore_tab.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/people/going/people_going_controller.dart';
import 'package:bakhli/features/people/widgets/locked_person_card.dart';
import 'package:bakhli/features/people/widgets/person_portrait_card.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/real_phone.dart';
import '../../people/going/people_kit.dart';

Map<String, dynamic> explorePage(int n, {int locked = 0}) => {
      'items': [
        for (var i = 0; i < n; i++) {...x('person_card.json'), 'userId': 'e$i', 'name': 'Explore$i Test'},
      ],
      'lockedCount': locked,
    };

void main() {
  useBuddyRenderScale();

  late FakeOutingTransport t;
  late FriendsApi before;

  setUp(() {
    t = FakeOutingTransport();
    before = FriendsApi.instance;
    FriendsApi.instance = FriendsApi(transport: t, reads: repoWith(t));
  });

  tearDown(() {
    FriendsApi.instance = before;
    Get.reset();
  });

  void answer(int n, {int locked = 0}) => t.when('GET', OutingPaths.friendsExplore, (_) => envelope(explorePage(n, locked: locked)));

  Future<void> pump(WidgetTester tester, {Size size = phoneSize, double textScale = 1.0}) async {
    await pumpPhone(tester, const Scaffold(body: FriendsExploreTab()), size: size, textScale: textScale, toastHost: true);
    await settle(tester);
  }

  group('api and model', () {
    test('one GET of /friends/explore with no query; items keep the server order', () async {
      answer(3, locked: 2);
      final v = (await FriendsApi.instance.explore()).valueOrNull!;
      expect(t.calls.single.path, '/friends/explore');
      expect(t.calls.single.params, anyOf(isNull, isEmpty));
      expect(v.items.map((p) => p.userId), ['e0', 'e1', 'e2']);
      expect(v.lockedCount, 2);
    });

    test('missing or negative values are empty and zero', () {
      expect(FriendsExplore.fromJson(const {}).items, isEmpty);
      expect(FriendsExplore.fromJson(const {}).lockedCount, 0);
      expect(FriendsExplore.fromJson(const {'lockedCount': -3}).lockedCount, 0);
    });
  });

  group('controller', () {
    test('opening the tab again within 30 s asks the server again', () async {
      answer(2);
      await FriendsApi.instance.explore();
      await FriendsApi.instance.explore();
      expect(t.calls.length, 1, reason: 'a plain read inside 30 s comes from the cache');
      Get.put(FriendsExploreController());
      await Future<void>.delayed(Duration.zero);
      expect(t.calls.length, 2);
    });

    test('a failed reload keeps the shown people', () async {
      answer(2, locked: 1);
      final c = FriendsExploreController();
      await c.load();
      t.when('GET', OutingPaths.friendsExplore, (c) => throw refusal(c.path, 500, 'X'));
      await c.retry();
      expect(c.items.length, 2);
      expect(c.lockedCount.value, 1);
      expect(c.state.value, PeopleLoad.ready);
    });

    test('a plan change reloads; the first known plan and an unchanged one do not', () async {
      answer(5, locked: 5);
      final me = installMe(SeekerItemLimits.unknown);
      final c = Get.put(FriendsExploreController());
      await Future<void>.delayed(Duration.zero);
      expect(t.calls.length, 1);
      me.set(peopleLimits());
      await Future<void>.delayed(Duration.zero);
      expect(t.calls.length, 1);
      me.set(peopleLimits());
      await Future<void>.delayed(Duration.zero);
      expect(t.calls.length, 1);
      answer(10);
      me.set(peopleLimits(peopleSearch: true));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(t.calls.length, 2);
      expect(c.items.length, 10);
      expect(c.lockedCount.value, 0);
    });
  });

  testWidgets('free: open cards, locked cards, the line and Get Plus; no search box and no card button', (tester) async {
    answer(5, locked: 5);
    await pump(tester, size: const Size(360, 2400));
    expect(find.byType(PersonPortraitCard), findsNWidgets(5));
    expect(find.byType(LockedPersonCard), findsNWidgets(5));
    expect(tester.widgetList<PersonPortraitCard>(find.byType(PersonPortraitCard)).every((c) => c.size == PortraitSize.grid && c.whenLine == null), isTrue);
    expect(find.text(FriendsExploreStrings.plusLine), findsOneWidget);
    expect(find.text(ItemLimitStrings.getPlus), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  for (final (name, target) in [('a locked card', FriendsExploreTab.lockedKey(0)), ('Get Plus', FriendsExploreTab.getPlusKey)]) {
    testWidgets('$name opens the Plus sheet', (tester) async {
      answer(1, locked: 1);
      await pump(tester, size: const Size(360, 1200));
      await tester.tap(find.byKey(target));
      await settle(tester);
      final sheet = find.byKey(const ValueKey('plus_sheet_peopleSearch'));
      expect(sheet, findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text(FriendsExploreStrings.plusLine)), findsOneWidget);
    });
  }

  testWidgets('Plus: everybody, no locked card and no Get Plus', (tester) async {
    answer(10);
    await pump(tester, size: const Size(360, 2400));
    expect(find.byType(PersonPortraitCard), findsNWidgets(10));
    expect(find.byType(LockedPersonCard), findsNothing);
    expect(find.text(FriendsExploreStrings.plusLine), findsNothing);
    expect(find.byKey(FriendsExploreTab.getPlusKey), findsNothing);
  });

  testWidgets('empty: the travellers line', (tester) async {
    answer(0);
    await pump(tester);
    expect(find.byKey(FriendsExploreTab.emptyKey), findsOneWidget);
    expect(find.text(ExploreStrings.travellersEmpty), findsOneWidget);
  });

  testWidgets('error then Retry shows the people', (tester) async {
    t.when('GET', OutingPaths.friendsExplore, (c) => throw refusal(c.path, 500, 'X'));
    await pump(tester);
    expect(find.byKey(FriendsExploreTab.errorKey), findsOneWidget);
    answer(2);
    await tester.tap(find.text(OutingStrings.retry));
    await settle(tester);
    expect(find.byType(PersonPortraitCard), findsNWidgets(2));
  });

  testWidgets('fits at 320x640 text 1.3', (tester) async {
    answer(5, locked: 5);
    await pump(tester, size: const Size(320, 640), textScale: 1.3);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await settle(tester);
    expect(tester.takeException(), isNull);
  });
}
