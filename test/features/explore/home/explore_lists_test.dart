import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/explore_route_names.dart';
import 'package:bakhli/features/explore/home/explore_destinations_screen.dart';
import 'package:bakhli/features/explore/home/explore_home_routes.dart';
import 'package:bakhli/features/explore/home/explore_plans_list_controller.dart';
import 'package:bakhli/features/explore/home/explore_plans_list_screen.dart';
import 'package:bakhli/features/outings/controllers/outing_feed_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/list/outing_cover_card.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/features/trip/widgets/trip_city_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../social/shared/social_test_support.dart';
import 'explore_home_kit.dart';

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  late ExploreRepoKit kit;

  setUp(() {
    Get.reset();
    exploreVisited.clear();
    kit = ExploreRepoKit();
  });
  tearDown(Get.reset);

  group('ExplorePlansListController', () {
    test('Trending: kind all + sort popular, keyset pages of 20 to the end, duplicates dropped', () async {
      kit.transport.when('GET', OutingPaths.feed, (call) {
        if (call.params?['cursor'] == null) return envelope(feedPageJson(['t1', 't2'], next: 'c2'));
        return envelope(feedPageJson(['t2', 't3']));
      });
      final c = ExplorePlansListController(ExplorePlansMode.trending, repository: kit.repo);
      await c.open();
      expect(kit.transport.calls.single.params, {'kind': 'all', 'limit': 20, 'sort': 'popular'});
      expect(c.items.length, 2);
      expect(c.hasMore, isTrue);
      await c.loadMore();
      expect(kit.transport.calls.last.params, {'kind': 'all', 'cursor': 'c2', 'limit': 20, 'sort': 'popular'});
      expect(c.items.map((o) => o.tripId), ['t1', 't2', 't3']);
      expect(c.hasMore, isFalse);
      await c.loadMore();
      expect(kit.transport.calls.length, 2);
    });

    testWidgets('Trending screen: a short first page loads the next one without a scroll', (t) async {
      kit.transport.when('GET', OutingPaths.feed, (call) {
        if (call.params?['cursor'] == null) return envelope(feedPageJson(['p1'], next: 'c2'));
        return envelope(feedPageJson(['p2']));
      });
      putSeeker();
      await pumpSocial(t, ExplorePlansListScreen(mode: ExplorePlansMode.trending, controller: ExplorePlansListController(ExplorePlansMode.trending, repository: kit.repo)));
      await settle(t);
      expect(find.byKey(ExplorePlansListScreen.cardKey('p2')), findsOneWidget);
      expect(kit.transport.calls.length, 2);
      await drain(t);
    });

    test('Upcoming: kind all + sort start, keyset pages, duplicates dropped', () async {
      kit.transport.when('GET', OutingPaths.feed, (call) {
        final cursor = call.params?['cursor'];
        if (cursor == null) return envelope(feedPageJson(['u1', 'u2'], next: 'c2'));
        return envelope(feedPageJson(['u2', 'u3']));
      });
      final c = ExplorePlansListController(ExplorePlansMode.upcoming, repository: kit.repo);
      await c.open();
      expect(kit.transport.calls.first.params, {'kind': 'all', 'limit': 20, 'sort': 'start', 'days': 20});
      expect(c.hasMore, isTrue);
      await c.loadMore();
      expect(kit.transport.calls.last.params, {'kind': 'all', 'cursor': 'c2', 'limit': 20, 'sort': 'start', 'days': 20});
      expect(c.items.map((o) => o.tripId), ['u1', 'u2', 'u3']);
      expect(c.hasMore, isFalse);
    });

    test('seq guard: a page answer that lands after a reload is dropped', () async {
      final gate = Completer<void>();
      var round = 0;
      kit.transport.when('GET', OutingPaths.feed, (call) async {
        if (call.params?['cursor'] != null) {
          await gate.future;
          return envelope(feedPageJson(['late']));
        }
        round++;
        return envelope(feedPageJson(['r$round'], next: 'c2'));
      });
      final c = ExplorePlansListController(ExplorePlansMode.upcoming, repository: kit.repo);
      await c.open();
      final more = c.loadMore();
      await c.reload();
      gate.complete();
      await more;
      expect(c.items.map((o) => o.tripId), ['r2']);
    });

    test('Upcoming: empty pages with a cursor are asked on at once, first and next', () async {
      const pages = [<String>[], <String>['u1'], <String>[], <String>['u2']];
      kit.transport.when('GET', OutingPaths.feed, (call) {
        final page = int.parse((call.params?['cursor'] ?? '0') as String);
        return envelope(feedPageJson(pages[page], next: page + 1 < pages.length ? '${page + 1}' : null));
      });
      final c = ExplorePlansListController(ExplorePlansMode.upcoming, repository: kit.repo);
      await c.open();
      expect(c.items.map((o) => o.tripId), ['u1']);
      await c.loadMore();
      expect(c.items.map((o) => o.tripId), ['u1', 'u2']);
      expect(c.hasMore, isFalse);
      expect(kit.transport.calls.length, 4);
    });

    testWidgets('Upcoming screen: a short first page loads the next one without a scroll', (t) async {
      kit.transport.when('GET', OutingPaths.feed, (call) {
        if (call.params?['cursor'] == null) return envelope(feedPageJson(['p1'], next: 'c2'));
        return envelope(feedPageJson(['p2']));
      });
      putSeeker();
      await pumpSocial(t, ExplorePlansListScreen(mode: ExplorePlansMode.upcoming, controller: ExplorePlansListController(ExplorePlansMode.upcoming, repository: kit.repo)));
      await settle(t);
      expect(find.byKey(ExplorePlansListScreen.cardKey('p2')), findsOneWidget);
      expect(kit.transport.calls.length, 2);
      await drain(t);
    });

    test('error with nothing shown: failed; offline maps to offline', () async {
      kit.transport.when('GET', OutingPaths.feed, (_) => throw refusal(OutingPaths.feed, 500, 'ServerError'));
      final c = ExplorePlansListController(ExplorePlansMode.trending, repository: kit.repo);
      await c.open();
      expect(c.state.value, FeedLoad.failed);
    });

    test('empty answer: ready with no items', () async {
      kit.transport.when('GET', OutingPaths.feed, (_) => envelope({'items': [], 'nextCursor': null}));
      final c = ExplorePlansListController(ExplorePlansMode.upcoming, repository: kit.repo);
      await c.open();
      expect(c.state.value, FeedLoad.ready);
      expect(c.items, isEmpty);
    });
  });

  Future<void> pumpList(WidgetTester t, ExplorePlansMode mode, {Size size = const Size(392, 800), double scale = 1.0}) async {
    putSeeker();
    await pumpSocial(
      t,
      ExplorePlansListScreen(mode: mode, controller: ExplorePlansListController(mode, repository: kit.repo)),
      size: size,
      textScale: scale,
      pages: exploreStubPages([OutingRouteNames.page]),
    );
  }

  group('E-L0 / E-L1 screen', () {
    testWidgets('title, one column of cover cards, no filter chips; tap opens the plan page', (t) async {
      kit.transport.when('GET', OutingPaths.feed, (_) => envelope(feedPageJson(['a1', 'a2', 'a3'])));
      await pumpList(t, ExplorePlansMode.trending);
      expect(find.text('Trending Plans'), findsOneWidget);
      expect(find.byType(PlanListCard), findsWidgets);
      expect(find.byType(ChoicePill), findsNothing);
      final a = t.getRect(find.byKey(ExplorePlansListScreen.cardKey('a1')));
      final b = t.getRect(find.byKey(ExplorePlansListScreen.cardKey('a2')));
      expect(t.widget(find.byKey(ExplorePlansListScreen.cardKey('a1'))), isA<PlanListCard>());
      expect(a.left, b.left);
      expect(a.width, b.width);
      expect(b.top, greaterThan(a.bottom));
      expect(b.top - a.bottom, moreOrLessEquals(DS.gv(12), epsilon: 0.5));
      await t.tap(find.byKey(ExplorePlansListScreen.cardKey('a1')));
      await settle(t);
      expect(exploreVisited, [OutingRouteNames.page]);
      await drain(t);
    });

    testWidgets('Upcoming title', (t) async {
      kit.transport.when('GET', OutingPaths.feed, (_) => envelope(feedPageJson(['a1'])));
      await pumpList(t, ExplorePlansMode.upcoming);
      expect(find.text('Upcoming Plans'), findsOneWidget);
      await drain(t);
    });

    for (final mode in ExplorePlansMode.values) {
      testWidgets('${mode.name}: an event in the answer gets no card', (t) async {
        final page = feedPageJson(['a1', 'e1']);
        (page['items'] as List)[1] = latestEventsJson(const [('e1', 'Ridge night walk', 'Shimla')]).single;
        kit.transport.when('GET', OutingPaths.feed, (_) => envelope(page));
        await pumpList(t, mode);
        expect(find.byKey(ExplorePlansListScreen.cardKey('a1')), findsOneWidget);
        expect(find.byKey(ExplorePlansListScreen.cardKey('e1')), findsNothing);
        await drain(t);
      });
    }

    testWidgets('loading: 3 skeleton boxes', (t) async {
      final gate = Completer<void>();
      kit.transport.gate = gate;
      kit.transport.when('GET', OutingPaths.feed, (_) => envelope(feedPageJson(['a1'])));
      await pumpList(t, ExplorePlansMode.trending);
      expect(find.byKey(ExplorePlansListScreen.loadingKey), findsOneWidget);
      expect(find.byType(SkeletonBox), findsNWidgets(3));
      gate.complete();
      await settle(t);
      expect(find.byKey(ExplorePlansListScreen.loadingKey), findsNothing);
      await drain(t);
    });

    testWidgets('empty answer: header and one line', (t) async {
      kit.transport.when('GET', OutingPaths.feed, (_) => envelope({'items': [], 'nextCursor': null}));
      await pumpList(t, ExplorePlansMode.upcoming);
      expect(find.text('Upcoming Plans'), findsOneWidget);
      expect(find.text('No upcoming plans yet'), findsOneWidget);
      expect(find.byType(PlanListCard), findsNothing);
      expect(find.byType(StateCard), findsNothing);
      expect(find.byType(SkeletonBox), findsNothing);
      await drain(t);
    });

    testWidgets('error: StateCard.error + Retry loads again', (t) async {
      var fail = true;
      kit.transport.when('GET', OutingPaths.feed, (_) {
        if (fail) throw refusal(OutingPaths.feed, 500, 'ServerError');
        return envelope(feedPageJson(['a1']));
      });
      await pumpList(t, ExplorePlansMode.trending);
      expect(find.byKey(ExplorePlansListScreen.errorKey), findsOneWidget);
      fail = false;
      await t.tap(find.text('Retry'));
      await settle(t);
      expect(find.byKey(ExplorePlansListScreen.cardKey('a1')), findsOneWidget);
      await drain(t);
    });

    testWidgets('Upcoming loads the next page near the end of the list', (t) async {
      kit.transport.when('GET', OutingPaths.feed, (call) {
        if (call.params?['cursor'] == null) return envelope(feedPageJson([for (var i = 0; i < 8; i++) 'p$i'], next: 'c2'));
        return envelope(feedPageJson(['q1']));
      });
      await pumpList(t, ExplorePlansMode.upcoming);
      final pos = t.state<ScrollableState>(find.byType(Scrollable).last).position;
      pos.jumpTo(pos.maxScrollExtent);
      await settle(t);
      expect(kit.transport.calls.where((c) => c.params?['cursor'] == 'c2').length, 1);
      await drain(t);
    });

    for (final size in const [Size(320, 640), Size(800, 1280)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('list fits at ${size.width.toInt()}x${size.height.toInt()} @$scale', (t) async {
          kit.transport.when('GET', OutingPaths.feed, (_) => envelope(feedPageJson(['a1', 'a2'])));
          await pumpList(t, ExplorePlansMode.trending, size: size, scale: scale);
          expect(t.takeException(), isNull);
          await drain(t);
        });
      }
    }
  });

  group('DestinationsStore', () {
    test('5 min memo and one flight; force asks again', () async {
      kit.transport.when('GET', OutingPaths.destinations, (_) => envelope(destinationsJson()));
      final s = storeWith(kit);
      await Future.wait([s.load(), s.load()]);
      await s.load();
      expect(kit.transport.calls.length, 1);
      expect(kit.transport.calls.single.params ?? const {}, isEmpty, reason: 'the server fixes the page size');
      expect(s.items.length, 2);
      await s.load(force: true);
      expect(kit.transport.calls.length, 2);
    });

    test('another user starts empty and loads again', () async {
      kit.transport.when('GET', OutingPaths.destinations, (_) => envelope(destinationsJson()));
      final s = storeWith(kit);
      await s.load();
      kit.user = 'user-b';
      await s.load();
      expect(kit.transport.calls.length, 2);
    });

    test('pages by cursor to the end; a forced load starts again at page 1', () async {
      kit.transport.when('GET', OutingPaths.destinations, (call) {
        final j = destinationsJson();
        final all = j['items'] as List;
        return envelope(call.params?['cursor'] == null ? {'items': [all[0]], 'nextCursor': 'd2'} : {'items': [all[0], all[1]]});
      });
      final s = storeWith(kit);
      await s.load();
      expect(s.items.length, 1);
      await s.loadMore();
      expect(kit.transport.calls.last.params, {'cursor': 'd2'});
      expect(s.items.length, 2, reason: 'a repeated city is dropped');
      await s.load(force: true);
      expect(s.items.length, 1);
    });

    test('failure with nothing shown: failed', () async {
      kit.transport.when('GET', OutingPaths.destinations, (_) => throw refusal(OutingPaths.destinations, 500, 'ServerError'));
      final s = storeWith(kit);
      await s.load();
      expect(s.state.value, FeedLoad.failed);
    });
  });

  Future<void> pumpGrid(WidgetTester t, {Size size = const Size(392, 800), double scale = 1.0}) async {
    putSeeker();
    await pumpSocial(t, ExploreDestinationsScreen(store: storeWith(kit)), size: size, textScale: scale, pages: exploreStubPages([ExploreRouteNames.cityPlans]));
  }

  group('E-D1 screen', () {
    testWidgets('title, 2-column grid of hub tiles with active plans, one search bar; tap opens city plans', (t) async {
      kit.transport.when('GET', OutingPaths.destinations, (_) => envelope(destinationsJson()));
      await pumpGrid(t);
      expect(find.text('Popular Destinations'), findsOneWidget);
      expect(find.byKey(ExploreDestinationsScreen.gridKey), findsOneWidget);
      expect(find.text('12 active plans'), findsOneWidget);
      expect(find.text('3 active plans'), findsOneWidget);
      expect(find.byKey(ExploreDestinationsScreen.searchKey), findsOneWidget);
      final a = t.getRect(find.byKey(ExploreDestinationsScreen.tileKey(210000001)));
      final b = t.getRect(find.byKey(ExploreDestinationsScreen.tileKey(210000042)));
      expect(a.top, moreOrLessEquals(b.top, epsilon: 0.5));
      expect(b.left, greaterThan(a.right));
      expect(a.width, moreOrLessEquals(b.width, epsilon: 0.5));
      expect(t.widget<TripCityTile>(find.byKey(ExploreDestinationsScreen.tileKey(210000001))).hub, isTrue);
      await t.tap(find.byKey(ExploreDestinationsScreen.tileKey(210000042)));
      await settle(t);
      expect(exploreVisited, [ExploreRouteNames.cityPlans]);
      expect(find.textContaining('Manali'), findsOneWidget);
      await drain(t);
    });

    testWidgets('empty answer: header and one line', (t) async {
      kit.transport.when('GET', OutingPaths.destinations, (_) => envelope({'items': []}));
      TripCityCatalog.to.seedForTest(const []);
      await pumpGrid(t);
      expect(find.text('Popular Destinations'), findsOneWidget);
      expect(find.byType(TripCityTile), findsNothing);
      expect(find.text('No destinations yet'), findsOneWidget);
      expect(find.byType(StateCard), findsNothing);
      await drain(t);
    });

    testWidgets('no active plans: the catalog popular cities, without a plan count', (t) async {
      kit.transport.when('GET', OutingPaths.destinations, (_) => envelope({'items': []}));
      TripCityCatalog.to.seedForTest(const [TripCityModel(cityKey: 7, name: 'Kedarnath', latitude: 30.7, longitude: 79.1, isPopularDestination: true)]);
      await pumpGrid(t);
      expect(find.byKey(ExploreDestinationsScreen.tileKey(7)), findsOneWidget);
      expect(find.textContaining('active plan'), findsNothing);
      expect(find.text('No destinations yet'), findsNothing);
      await drain(t);
    });

    testWidgets('error: StateCard.error + Retry', (t) async {
      var fail = true;
      kit.transport.when('GET', OutingPaths.destinations, (_) {
        if (fail) throw refusal(OutingPaths.destinations, 500, 'ServerError');
        return envelope(destinationsJson());
      });
      await pumpGrid(t);
      expect(find.byKey(ExploreDestinationsScreen.errorKey), findsOneWidget);
      fail = false;
      await t.tap(find.text('Retry'));
      await settle(t);
      expect(find.text('12 active plans'), findsOneWidget);
      await drain(t);
    });

    for (final size in const [Size(320, 640), Size(800, 1280)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('grid fits at ${size.width.toInt()}x${size.height.toInt()} @$scale', (t) async {
          kit.transport.when('GET', OutingPaths.destinations, (_) => envelope(destinationsJson()));
          await pumpGrid(t, size: size, scale: scale);
          expect(t.takeException(), isNull);
          await drain(t);
        });
      }
    }
  });

  test('routes: the two Explore home pages', () {
    expect(exploreHomePages.map((p) => p.name), [ExploreRouteNames.plans, ExploreRouteNames.destinations]);
  });
}
