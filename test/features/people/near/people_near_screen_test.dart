import 'package:bakhli/config/paging_strings.dart';
import 'package:bakhli/features/explore/explore_route_names.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/people/going/people_going_controller.dart';
import 'package:bakhli/features/people/near/near_people_controller.dart';
import 'package:bakhli/features/people/near/people_near_screen.dart';
import 'package:bakhli/features/people/people_routes.dart';
import 'package:bakhli/features/people/people_strings.dart';
import 'package:bakhli/features/people/widgets/person_portrait_card.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/plan_limits/plus_gate.dart';
import 'package:bakhli/widgets/paged_footer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/real_phone.dart';
import '../going/people_kit.dart';

void main() {
  useBuddyRenderScale();

  late FakeOutingTransport t;

  setUp(() => t = FakeOutingTransport());
  tearDown(Get.reset);

  group('controller', () {
    test('first page then the next page by cursor, duplicates dropped, done at the end', () async {
      t.when('GET', OutingPaths.peopleNear, (c) => envelope(c.params!['cursor'] == null ? nearPage(20, next: 'c2') : nearPage(5, offset: 18)));
      final c = NearPeopleController(repository: repoWith(t), cityKey: 5);
      await c.open();
      expect(t.calls.single.params, {'cityKey': 5, 'limit': 20});
      expect(c.items.length, 20);
      expect(c.done, isFalse);
      await c.loadMore();
      expect(t.calls.last.params, {'cityKey': 5, 'cursor': 'c2', 'limit': 20});
      expect(c.items.length, 23);
      expect(c.done, isTrue);
      await c.loadMore();
      expect(t.calls.length, 2);
    });

    test('own district sends no city', () async {
      t.when('GET', OutingPaths.peopleNear, (_) => envelope(nearPage(2)));
      await NearPeopleController(repository: repoWith(t)).open();
      expect(t.calls.single.params, {'limit': 20});
    });

    test('403 nearMe clears the list and calls the gate', () async {
      t.when('GET', OutingPaths.peopleNear, (c) => throw refusal(c.path, 403, 'PlusRequired', x('error_PlusRequired_nearMe.json')['data']));
      final c = NearPeopleController(repository: repoWith(t));
      String? feature;
      c.onPlusRequired = (d) async => feature = d.feature;
      await c.open();
      expect(feature, 'nearMe');
      expect(c.items, isEmpty);
    });

    test('a refresh during paging wins (seq guard)', () async {
      t.when('GET', OutingPaths.peopleNear, (c) => envelope(c.params!['cursor'] == null ? nearPage(20, next: 'c2') : nearPage(5, offset: 100)));
      final c = NearPeopleController(repository: repoWith(t));
      await c.open();
      final more = c.loadMore();
      await c.retry();
      await more;
      expect(c.items.length, 20);
    });

    test('reloads when the nearMe switch flips, not on an unchanged /social/me', () async {
      t.when('GET', OutingPaths.peopleNear, (_) => envelope(nearPage(3)));
      final me = installMe(peopleLimits());
      final c = NearPeopleController(repository: repoWith(t));
      await c.open();
      expect(t.calls.length, 1);
      me.set(peopleLimits());
      await Future<void>.delayed(Duration.zero);
      expect(t.calls.length, 1);
      me.set(peopleLimits(nearMe: true));
      await Future<void>.delayed(Duration.zero);
      expect(t.calls.length, 2);
      expect(c.state.value, PeopleLoad.ready);
      c.onClose();
      me.set(peopleLimits());
      await Future<void>.delayed(Duration.zero);
      expect(t.calls.length, 2);
    });

    test('45 people walk to the end, no repeat', () async {
      t.when('GET', OutingPaths.peopleNear, (c) => envelope(walkPage(c.params!['cursor'], nearPage)));
      final c = NearPeopleController(repository: repoWith(t));
      await c.open();
      await c.loadMore();
      await c.loadMore();
      expect(c.items.map((p) => p.userId).toSet().length, 45);
      expect(c.items.length, 45);
      expect(c.done, isTrue);
      expect(t.calls.length, 3);
    });

    test('a next page refused after the plan ended: rows go, the gate is called, nothing more is asked', () async {
      t.when('GET', OutingPaths.peopleNear, (c) {
        if (c.params!['cursor'] != null) throw refusal(c.path, 403, 'PlusRequired', x('error_PlusRequired_nearMe.json')['data']);
        return envelope(nearPage(20, next: 'c2'));
      });
      final c = NearPeopleController(repository: repoWith(t));
      String? feature;
      c.onPlusRequired = (d) async => feature = d.feature;
      await c.open();
      await c.loadMore();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(feature, 'nearMe');
      expect(c.items, isEmpty);
      await c.loadMore();
      expect(t.calls.length, 2);
    });

    test('error state when nothing is shown', () async {
      t.when('GET', OutingPaths.peopleNear, (c) => throw refusal(c.path, 500, 'X'));
      final c = NearPeopleController(repository: repoWith(t));
      await c.open();
      expect(c.state.value, PeopleLoad.failed);
    });
  });

  testWidgets('G1: title, grid of portrait cards, no filter icon', (tester) async {
    t.when('GET', OutingPaths.peopleNear, (_) => envelope(nearPage(4)));
    await pumpPhone(tester, PeopleNearScreen(controller: NearPeopleController(repository: repoWith(t))), toastHost: true);
    await settle(tester);
    expect(find.text(PeopleStrings.nearTitle), findsOneWidget);
    expect(find.byType(PersonPortraitCard), findsNWidgets(4));
    expect(find.byIcon(Icons.tune_rounded), findsNothing);
    expect(find.byIcon(Icons.filter_list_rounded), findsNothing);
  });

  testWidgets('G1: 403 nearMe shows the gate with the people line and pops after it', (tester) async {
    t.when('GET', OutingPaths.peopleNear, (c) => throw refusal(c.path, 403, 'PlusRequired', x('error_PlusRequired_nearMe.json')['data']));
    await pumpPhone(
      tester,
      Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: TextButton(
              key: const ValueKey('go'),
              onPressed: () => Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => PeopleNearScreen(controller: NearPeopleController(repository: repoWith(t))))),
              child: const Text('go'),
            ),
          ),
        ),
      ),
      toastHost: true,
    );
    await tester.tap(find.byKey(const ValueKey('go')));
    await settle(tester);
    expect(find.byKey(const ValueKey('plus_sheet_nearMe')), findsOneWidget);
    expect(find.text(PeopleStrings.nearLockedLine), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const ValueKey('plus_sheet_nearMe')))).pop();
    await settle(tester);
    expect(find.byType(PeopleNearScreen), findsNothing);
    expect(find.byKey(const ValueKey('go')), findsOneWidget);
  });

  testWidgets('G1: 403 nearMe then Get Plus leaves Plans & Billing on top and closes G1 underneath', (tester) async {
    t.when('GET', OutingPaths.peopleNear, (c) => throw refusal(c.path, 403, 'PlusRequired', x('error_PlusRequired_nearMe.json')['data']));
    final before = PlusGate.actions;
    PlusGate.actions = _PushPlansActions();
    addTearDown(() => PlusGate.actions = before);
    await pumpPhone(
      tester,
      Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: TextButton(
              key: const ValueKey('go'),
              onPressed: () => Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => PeopleNearScreen(controller: NearPeopleController(repository: repoWith(t))))),
              child: const Text('go'),
            ),
          ),
        ),
      ),
      toastHost: true,
    );
    await tester.tap(find.byKey(const ValueKey('go')));
    await settle(tester);
    final sheet = find.byKey(const ValueKey('plus_sheet_nearMe'));
    expect(sheet, findsOneWidget);
    await tester.tap(find.descendant(of: sheet, matching: find.text(ItemLimitStrings.getPlus)));
    await settle(tester);
    expect(find.byKey(_PushPlansActions.plansKey), findsOneWidget);
    expect(find.byType(PeopleNearScreen), findsNothing);
    expect(sheet, findsNothing);
    Navigator.of(tester.element(find.byKey(_PushPlansActions.plansKey))).pop();
    await settle(tester);
    expect(find.byKey(const ValueKey('go')), findsOneWidget);
    expect(find.byType(PeopleNearScreen), findsNothing);
  });

  testWidgets('G1: nobody near = title and one line', (tester) async {
    t.when('GET', OutingPaths.peopleNear, (_) => envelope(nearPage(0)));
    await pumpPhone(tester, PeopleNearScreen(controller: NearPeopleController(repository: repoWith(t))), toastHost: true);
    await settle(tester);
    expect(find.text(PeopleStrings.nearTitle), findsOneWidget);
    expect(find.byKey(PeopleNearScreen.emptyKey), findsOneWidget);
    expect(find.text(PeopleStrings.noneNear), findsOneWidget);
    expect(find.byType(PersonPortraitCard), findsNothing);
  });

  testWidgets('G1 pages on scroll; the retry row asks again, at 320x640 text 1.3', (tester) async {
    var fail = true;
    t.when('GET', OutingPaths.peopleNear, (c) {
      if (c.params!['cursor'] == null) return envelope(nearPage(20, next: 'c2'));
      if (fail) throw refusal(c.path, 500, 'X');
      return envelope(nearPage(5, offset: 20));
    });
    final c = NearPeopleController(repository: repoWith(t));
    await pumpPhone(tester, PeopleNearScreen(controller: c), size: const Size(320, 640), textScale: 1.3, toastHost: true);
    await settle(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -20000));
    await settle(tester);
    expect(c.items.length, 20);
    await tester.ensureVisible(find.byKey(PagedFooter.retryKey, skipOffstage: false));
    await settle(tester);
    expect(tester.takeException(), isNull);
    fail = false;
    await tester.tap(find.text(PagingStrings.loadMoreFailed));
    await settle(tester);
    expect(c.items.length, 25);
    expect(c.done, isTrue);
  });

  testWidgets('G1 fits at 320x640 text 1.3', (tester) async {
    t.when('GET', OutingPaths.peopleNear, (_) => envelope(nearPage(6)));
    await pumpPhone(tester, PeopleNearScreen(controller: NearPeopleController(repository: repoWith(t))), size: const Size(320, 640), textScale: 1.3);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  test('route list registers /people-near', () {
    expect(peoplePages.map((p) => p.name), [ExploreRouteNames.peopleNear]);
  });
}

/// Opens a stand-in Plans & Billing page on the same root navigator as the real `Get.toNamed(AppRoutes.plansBilling)`.
class _PushPlansActions extends RecordingActions {
  static const Key plansKey = ValueKey('plans_billing_page');

  @override
  void openPlans() {
    super.openPlans();
    Get.to<void>(() => const Scaffold(key: plansKey, body: Text('Plans & Billing')));
  }
}
