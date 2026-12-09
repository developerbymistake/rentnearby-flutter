import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/home_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/explore_route_names.dart';
import 'package:bakhli/features/explore/home/explore_home_body.dart';
import 'package:bakhli/features/explore/home/explore_home_controller.dart';
import 'package:bakhli/features/explore/home/explore_search_pill.dart';
import 'package:bakhli/features/explore/home/home_plan_cards.dart';
import 'package:bakhli/features/explore/home/latest_events_rail.dart';
import 'package:bakhli/features/happening/widgets/event_poster_tile.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/widgets/tab_header.dart';
import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/explore/next_up/next_up_controller.dart';
import 'package:bakhli/features/explore/next_up/next_up_rail.dart';
import 'package:bakhli/features/explore/home/plans_rail.dart';
import 'package:bakhli/features/explore/home/recommended_rail.dart';
import 'package:bakhli/features/explore/widgets/rail_chevron.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/people/widgets/person_portrait_card.dart';
import 'package:bakhli/features/seeker_home/seeker_home_parts.dart';
import 'package:bakhli/screens/home_screen.dart';
import 'package:bakhli/widgets/home_hero_carousel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../social/shared/social_test_support.dart';
import '../next_up/next_up_kit.dart';

class _Home extends HomeController {
  @override
  // ignore: must_call_super
  void onInit() {}
  @override
  Future<void> reload() async {}
}

const _titles = ['Travellers You May Know', 'Popular Destinations', 'Trending Trip Plans', 'Latest Events', 'Upcoming Trip Plans', 'Follow us'];

const _emptyLines = {
  'Travellers You May Know': 'No travellers yet',
  'Popular Destinations': 'No destinations yet',
  'Trending Trip Plans': 'No trending plans yet',
  'Latest Events': 'No events yet',
  'Upcoming Trip Plans': 'No upcoming plans yet',
};

const _catalogCity = TripCityModel(cityKey: 7, name: 'Kedarnath', stateName: 'Uttarakhand', latitude: 30.7, longitude: 79.1, isPopularDestination: true);

final _routes = [
  ExploreRouteNames.search,
  ExploreRouteNames.plans,
  ExploreRouteNames.destinations,
  ExploreRouteNames.cityPlans,
  OutingRouteNames.page,
  AppRoutes.traveller,
  AppRoutes.notifications,
  AppRoutes.chatsList,
];

Widget _host() => const Scaffold(extendBody: true, body: HomeScreen());

void _register({String role = UserRoleKeys.seeker}) {
  Get.reset();
  exploreVisited.clear();
  putSeeker(role: role);
  Get.put<HomeController>(_Home());
  TripCityCatalog.to.seedForTest(const []);
}

Future<void> _pump(WidgetTester t, {Size size = const Size(392, 2400), double scale = 1.0}) =>
    pumpSocial(t, _host(), size: size, textScale: scale, pages: exploreStubPages(_routes));

Finder _chevron(String title) => find.byWidgetPredicate((w) => w is RailChevron && w.title == title);

Rect _pill(WidgetTester t) => t.getRect(find.byKey(ExploreSearchPill.pillKey));

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  tearDown(Get.reset);

  testWidgets('E-B1: sections in mock order, pill on top, Follow us last', (t) async {
    _register();
    putExplore(home: fullHome());
    await _pump(t);
    final pill = _pill(t);
    final ys = [for (final s in _titles) t.getTopLeft(find.text(s)).dy];
    expect(pill.bottom, lessThan(ys.first));
    for (var i = 1; i < ys.length; i++) {
      expect(ys[i], greaterThan(ys[i - 1]), reason: _titles[i]);
    }
    expect(find.byType(HomeHeroCarousel), findsNothing);
    expect(find.text('Hi, Rahul'), findsNothing);
    expect(find.text('Where to next?'), findsNothing);
    expect(
      t.getRect(find.byKey(ExploreSearchPill.pillKey)).center.dy,
      closeTo(
        t
            .getRect(
              find.byWidgetPredicate(
                (w) => w is RoundIconButton3D && w.asset == ListingArt.bell,
              ),
            )
            .center
            .dy,
        DS.s(6),
      ),
    );
    expect(find.text('Search plans, events or places'), findsOneWidget);
    expect(t.takeException(), isNull);
    await drain(t);
  });

  testWidgets('no "See all" text; Recommended has no chevron; three chevrons', (t) async {
    _register();
    putExplore(home: fullHome());
    await _pump(t);
    expect(find.text('See all'), findsNothing);
    expect(find.byType(RailChevron), findsNWidgets(3));
    expect(find.descendant(of: find.byType(RecommendedRail), matching: find.byType(RailChevron)), findsNothing);
    for (final s in ['Trending Trip Plans', 'Upcoming Trip Plans', 'Popular Destinations']) {
      expect(_chevron(s), findsOneWidget, reason: s);
    }
    await drain(t);
  });

  for (final (name, home, title) in [
    ('travellers', homeWith(travellers: true), 'Travellers You May Know'),
    ('trending', homeWith(trending: true), 'Trending Trip Plans'),
    ('latest events', homeWith(latestEvents: true), 'Latest Events'),
    ('upcoming', homeWith(upcoming: true), 'Upcoming Trip Plans'),
    ('destinations', homeWith(destinations: true), 'Popular Destinations'),
  ]) {
    testWidgets('only $name has data: every heading stays, the others show one line', (t) async {
      _register();
      putExplore(home: home);
      await _pump(t);
      for (final s in _titles) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      for (final e in _emptyLines.entries) {
        expect(find.text(e.value), e.key == title ? findsNothing : findsOneWidget, reason: e.value);
      }
      expect(find.text('0 active plans'), findsNothing);
      await drain(t);
    });
  }

  testWidgets('no data at all = every heading with its line, then Follow us', (t) async {
    _register();
    putExplore(home: const ExploreHome());
    await _pump(t);
    expect(find.byKey(ExploreSearchPill.pillKey), findsOneWidget);
    for (final s in _titles) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    for (final line in _emptyLines.values) {
      expect(find.text(line), findsOneWidget, reason: line);
    }
    expect(find.byType(SeekerHomeSkeleton), findsNothing);
    expect(find.byType(StateCard), findsNothing);
    expect(find.byType(SeekerRailsErrorCard), findsNothing);
    await drain(t);
  });

  testWidgets('no destinations with plans: the catalog cities, no plan count; tap opens the city plans', (t) async {
    _register();
    TripCityCatalog.to.seedForTest(const [_catalogCity]);
    putExplore(home: const ExploreHome());
    await _pump(t);
    expect(find.text('Kedarnath'), findsOneWidget);
    expect(find.textContaining('active plan'), findsNothing);
    expect(find.text('No destinations yet'), findsNothing);
    await t.tap(find.text('Kedarnath'));
    await settle(t);
    expect(exploreVisited, [ExploreRouteNames.cityPlans]);
    await drain(t);
  });

  testWidgets('Home has the blue header; trending is a scene card, upcoming a ticket', (t) async {
    _register();
    final home = fullHome();
    putExplore(home: home);
    await _pump(t);
    expect(find.byKey(BlueTabFrame.headerKey), findsOneWidget);
    expect(find.byType(TrendingPlanCard), findsNWidgets(home.trending.length));
    expect(find.byType(UpcomingTicket), findsNWidgets(home.upcoming.where((o) => !o.isEvent).length));
    await drain(t);
  });

  testWidgets('E-S2: skeleton (the three rails) under the real pill, first open only', (t) async {
    _register();
    putExplore(loading: true);
    await _pump(t);
    expect(find.byKey(ExploreSearchPill.pillKey), findsOneWidget);
    expect(find.byKey(ExploreHomeBody.skeletonKey), findsOneWidget);
    for (final k in const [SeekerHomeSkeleton.peopleKey, SeekerHomeSkeleton.destinationsKey, SeekerHomeSkeleton.plansKey]) {
      expect(find.byKey(k), findsOneWidget);
    }
    expect(_pill(t).bottom, lessThanOrEqualTo(t.getRect(find.byType(SeekerHomeSkeleton)).top));
    await drain(t);
  });

  testWidgets('a reload never hides shown data (loading flag with data = content)', (t) async {
    _register();
    putExplore(home: fullHome(), loading: true);
    await _pump(t);
    expect(find.byType(SeekerHomeSkeleton), findsNothing);
    expect(find.text('Trending Trip Plans'), findsOneWidget);
    await drain(t);
  });

  testWidgets('E-S3 offline: StateCard.error offline + Retry under the pill; Retry forces a load', (t) async {
    _register();
    final c = putExplore(offline: true);
    await _pump(t);
    expect(find.byKey(ExploreSearchPill.pillKey), findsOneWidget);
    expect(find.byKey(ExploreHomeBody.offlineKey), findsOneWidget);
    expect(find.text('You are offline. Try again when you are connected.'), findsOneWidget);
    expect(find.byType(SeekerRailsErrorCard), findsNothing);
    final before = c.loads;
    await t.tap(find.text('Retry'));
    await t.pump();
    expect(c.loads, before + 1);
    await drain(t);
  });

  testWidgets('E-S4 error: SeekerRailsErrorCard under the pill', (t) async {
    _register();
    putExplore(failed: true);
    await _pump(t);
    expect(find.byKey(ExploreSearchPill.pillKey), findsOneWidget);
    expect(find.byKey(ExploreHomeBody.errorKey), findsOneWidget);
    expect(find.text('Couldn’t load'), findsOneWidget);
    expect(find.text('Check your internet and try again.'), findsOneWidget);
    expect(find.byKey(ExploreHomeBody.offlineKey), findsNothing);
    await drain(t);
  });

  testWidgets('the pill stays fixed while the body scrolls', (t) async {
    _register();
    putExplore(home: fullHome());
    await _pump(t, size: const Size(392, 800));
    final before = _pill(t);
    final scroll = find.byKey(ExploreHomeBody.scrollKey);
    final pos = t.state<ScrollableState>(find.descendant(of: scroll, matching: find.byType(Scrollable)).first).position;
    await t.drag(scroll, const Offset(0, -500));
    await t.pump(const Duration(milliseconds: 500));
    expect(pos.pixels, greaterThan(0));
    expect(_pill(t), before);
    await drain(t);
  });

  testWidgets('Explore asks for its data when it is first built (one load)', (t) async {
    _register();
    final c = putExplore(loading: true);
    await _pump(t);
    expect(c.loads, 1);
    await drain(t);
  });

  testWidgets('pill tap opens search', (t) async {
    _register();
    putExplore(home: fullHome());
    await _pump(t);
    await t.tap(find.byKey(ExploreSearchPill.pillKey));
    await settle(t);
    expect(exploreVisited, [ExploreRouteNames.search]);
    await drain(t);
  });

  testWidgets('chevrons open Trending, Upcoming and the destinations grid', (t) async {
    _register();
    putExplore(home: fullHome());
    await _pump(t);
    for (final s in ['Trending Trip Plans', 'Upcoming Trip Plans', 'Popular Destinations']) {
      await t.tap(_chevron(s));
      await settle(t);
      Get.back();
      await settle(t);
    }
    expect(exploreVisited, [ExploreRouteNames.plans, ExploreRouteNames.plans, ExploreRouteNames.destinations]);
    await drain(t);
  });

  testWidgets('chevron of Trending passes mode trending, of Upcoming mode upcoming', (t) async {
    _register();
    putExplore(home: fullHome());
    await _pump(t);
    await t.tap(_chevron('Trending Trip Plans'));
    await settle(t);
    expect(find.textContaining('trending'), findsOneWidget);
    Get.back();
    await settle(t);
    await t.tap(_chevron('Upcoming Trip Plans'));
    await settle(t);
    expect(find.textContaining('upcoming'), findsOneWidget);
    await drain(t);
  });

  testWidgets('person card opens the traveller profile', (t) async {
    _register();
    final home = fullHome();
    putExplore(home: home);
    await _pump(t);
    final first = home.travellers.first;
    expect(find.byType(PersonPortraitCard), findsWidgets);
    await t.tap(find.byKey(RecommendedRail.cardKey(first.userId)));
    await settle(t);
    expect(exploreVisited, [AppRoutes.traveller]);
    expect(find.textContaining(first.userId), findsOneWidget);
    await drain(t);
  });

  testWidgets('plan card opens the plan page', (t) async {
    _register();
    final home = fullHome();
    putExplore(home: home);
    await _pump(t);
    final o = home.trending.first;
    await t.tap(find.descendant(of: find.byKey(PlansRail.railKey(ExplorePlansMode.trending)), matching: find.byKey(PlansRail.cardKey(o.tripId))));
    await settle(t);
    expect(exploreVisited, [OutingRouteNames.page]);
    await drain(t);
  });

  testWidgets('Latest Events: served order, newest first, city on each poster, no chevron', (t) async {
    _register();
    putExplore(home: fullHome());
    await _pump(t);
    final rail = find.byKey(LatestEventsRail.railKey);
    final tiles = t.widgetList<EventPosterTile>(find.descendant(of: rail, matching: find.byType(EventPosterTile))).toList();
    expect([for (final w in tiles) w.outing.tripId], ['latest-1', 'latest-2']);
    expect(t.getTopLeft(find.byKey(EventPosterTile.keyOf('latest-1'))).dx, lessThan(t.getTopLeft(find.byKey(EventPosterTile.keyOf('latest-2'))).dx));
    expect(find.descendant(of: rail, matching: find.text('Shimla')), findsOneWidget);
    expect(find.descendant(of: rail, matching: find.text('Nainital')), findsOneWidget);
    expect(find.descendant(of: rail, matching: find.text('Tallital Boat Club')), findsNothing);
    expect(find.descendant(of: rail, matching: find.byType(RailChevron)), findsNothing);
    await drain(t);
  });

  testWidgets('Latest Events: empty keeps the heading with one line', (t) async {
    _register();
    putExplore(home: homeWith(trending: true, upcoming: true));
    await _pump(t);
    final rail = find.byKey(LatestEventsRail.railKey);
    expect(find.descendant(of: rail, matching: find.text('Latest Events')), findsOneWidget);
    expect(find.descendant(of: rail, matching: find.text('No events yet')), findsOneWidget);
    expect(find.byType(EventPosterTile), findsNothing);
    await drain(t);
  });

  testWidgets('Latest Events: a poster opens the event page', (t) async {
    _register();
    putExplore(home: fullHome());
    await _pump(t);
    await t.tap(find.byKey(EventPosterTile.keyOf('latest-1')));
    await settle(t);
    expect(exploreVisited, [OutingRouteNames.page]);
    await drain(t);
  });

  testWidgets('Trending and Upcoming show plans only; an event stays in Latest Events', (t) async {
    _register();
    final home = fullHome();
    final event = home.latestEvents.first;
    final plan = home.trending.single;
    putExplore(home: ExploreHome(trending: [event, plan], upcoming: [event], latestEvents: [event]));
    await _pump(t);
    expect(find.descendant(of: find.byKey(LatestEventsRail.railKey), matching: find.byKey(EventPosterTile.keyOf(event.tripId))), findsOneWidget);
    final trending = find.byKey(PlansRail.railKey(ExplorePlansMode.trending));
    final upcoming = find.byKey(PlansRail.railKey(ExplorePlansMode.upcoming));
    expect(find.descendant(of: trending, matching: find.byKey(PlansRail.cardKey(plan.tripId))), findsOneWidget);
    for (final rail in [trending, upcoming]) {
      expect(find.descendant(of: rail, matching: find.byKey(PlansRail.cardKey(event.tripId))), findsNothing);
    }
    expect(find.descendant(of: upcoming, matching: find.text('No upcoming plans yet')), findsOneWidget);
    await drain(t);
  });

  for (final scale in const [1.0, 1.3, 2.0]) {
    testWidgets('Latest Events: five long posters fit at 320 @$scale', (t) async {
      _register();
      final five = [for (var i = 1; i <= 5; i++) ('latest-$i', 'A very long event title that needs two full lines $i', 'Thiruvananthapuram')];
      putExplore(home: ExploreHome.fromJson({'latestEvents': latestEventsJson(five)}));
      await _pump(t, size: const Size(320, 640), scale: scale);
      await t.ensureVisible(find.byKey(EventPosterTile.keyOf('latest-1')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(EventPosterTile), findsNWidgets(5));
      expect(t.takeException(), isNull);
      await drain(t);
    });
  }

  testWidgets('destination tile opens the city plans with key and name', (t) async {
    _register();
    putExplore(home: fullHome());
    await _pump(t);
    expect(find.text('12 active plans'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('popular-210000001')));
    await settle(t);
    expect(exploreVisited, [ExploreRouteNames.cityPlans]);
    expect(find.textContaining('210000001'), findsOneWidget);
    await drain(t);
  });

  testWidgets('non-traveller: carousel + Follow us, no pill, no explore controller', (t) async {
    _register(role: UserRoleKeys.stayOwner);
    await _pump(t);
    expect(find.byType(HomeHeroCarousel), findsOneWidget);
    expect(find.text('Follow us'), findsOneWidget);
    expect(find.byKey(ExploreSearchPill.pillKey), findsNothing);
    expect(Get.isRegistered<ExploreHomeController>(), isFalse);
    await drain(t);
  });

  for (final size in const [Size(320, 640), Size(392, 800), Size(800, 1280)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('E-B1 fits at ${size.width.toInt()}x${size.height.toInt()} @$scale', (t) async {
        _register();
        putExplore(home: fullHome());
        await _pump(t, size: size, scale: scale);
        expect(t.takeException(), isNull);
        final pill = _pill(t);
        expect(pill.width, lessThanOrEqualTo(640));
        expect(pill.left, greaterThanOrEqualTo(0));
        expect(pill.right, lessThanOrEqualTo(size.width));
        final scroll = find.byKey(ExploreHomeBody.scrollKey);
        final pos = t.state<ScrollableState>(find.descendant(of: scroll, matching: find.byType(Scrollable)).first).position;
        pos.jumpTo(pos.maxScrollExtent);
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text('Follow us'), findsOneWidget);
        expect(t.takeException(), isNull);
        await drain(t);
      });
    }
  }

  for (final scale in const [1.0, 1.3]) {
    testWidgets('E-S2, E-S3, E-S4 fit at 320x640 @$scale', (t) async {
      for (final (loading, offline, failed) in const [(true, false, false), (false, true, false), (false, false, true)]) {
        _register();
        putExplore(loading: loading, offline: offline, failed: failed);
        await _pump(t, size: const Size(320, 640), scale: scale);
        expect(t.takeException(), isNull);
        expect(find.byKey(ExploreSearchPill.pillKey), findsOneWidget);
        await drain(t);
      }
    });
  }

  // The real body with the trip card registered (StillExploreController alone registers none).
  for (final (size, scale) in const [(Size(392, 2400), 1.0), (Size(320, 640), 1.3)]) {
    for (final failed in const [false, true]) {
      testWidgets('trip card sits under the pill, above ${failed ? 'the error card' : 'the first heading'} at ${size.width.toInt()} @$scale', (t) async {
        _register();
        putExplore(home: failed ? null : fullHome(), failed: failed);
        final kit = ExploreRepoKit();
        kit.transport.when('GET', nextUpPath, (_) => envelope(feedJson([itemJson(role: 'member')])));
        Get.put(NextUpController(repository: kit.repo, clock: nextUpNow, userIdOf: () => kit.user, tabs: () => (stays: true, taxi: true)));
        await _pump(t, size: size, scale: scale);
        expect(t.takeException(), isNull);
        final rail = t.getRect(find.byKey(NextUpRail.railKey));
        expect(rail.height, greaterThan(0));
        expect(rail.top, greaterThanOrEqualTo(_pill(t).bottom));
        final below = failed ? find.byKey(ExploreHomeBody.errorKey) : find.text(_titles.first);
        expect(t.getTopLeft(below).dy, greaterThanOrEqualTo(rail.bottom));
        await drain(t);
      });
    }
  }
}
