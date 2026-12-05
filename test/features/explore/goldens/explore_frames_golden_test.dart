import 'dart:async';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/controllers/home_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/list/outing_cover_card.dart';
import 'package:bakhli/features/explore/explore_route_names.dart';
import 'package:bakhli/features/explore/home/destinations_store.dart';
import 'package:bakhli/features/explore/home/explore_destinations_screen.dart';
import 'package:bakhli/features/explore/home/explore_home_body.dart';
import 'package:bakhli/features/explore/home/explore_home_controller.dart';
import 'package:bakhli/features/explore/home/explore_plans_list_controller.dart';
import 'package:bakhli/features/explore/home/explore_plans_list_screen.dart';
import 'package:bakhli/features/explore/home/explore_search_pill.dart';
import 'package:bakhli/features/explore/home/explore_strings.dart';
import 'package:bakhli/features/explore/home/recommended_rail.dart';
import 'package:bakhli/features/explore/widgets/rail_chevron.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/people/widgets/person_portrait_card.dart';
import 'package:bakhli/features/seeker_home/seeker_home_parts.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/features/trip/widgets/trip_city_tile.dart';
import 'package:bakhli/screens/home_screen.dart';
import 'package:bakhli/widgets/home_hero_carousel.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/real_phone.dart';
import '../../social/shared/social_test_support.dart';
import '../home/explore_home_kit.dart';
import 'explore_golden_kit.dart';

// Explore frames (explore_all_mock.html section A); the only fake is the transport under OutingRepository.

class _Home extends HomeController {
  @override
  // ignore: must_call_super
  void onInit() {}
  @override
  Future<void> reload() async {}
}

const _sections = [
  ExploreStrings.recommendedTitle,
  ExploreStrings.destinationsTitle,
  ExploreStrings.homeTrendingTitle,
  ExploreStrings.latestEventsTitle,
  ExploreStrings.homeUpcomingTitle,
  ExploreStrings.followTitle,
];

final _stubRoutes = [
  ExploreRouteNames.search,
  ExploreRouteNames.plans,
  ExploreRouteNames.destinations,
  ExploreRouteNames.cityPlans,
  OutingRouteNames.page,
  AppRoutes.traveller,
  AppRoutes.notifications,
  AppRoutes.chatsList,
];

late ExploreRepoKit kit;

Map<String, dynamic> _homeJson({bool travellers = true, bool trending = true, bool upcoming = true, bool destinations = true, bool latestEvents = true}) {
  final j = clean(exploreSample('explore_home.json'));
  return {
    'travellers': travellers ? j['travellers'] : <Object>[],
    'trending': trending ? j['trending'] : <Object>[],
    'upcoming': upcoming ? j['upcoming'] : <Object>[],
    'destinations': destinations ? j['destinations'] : <Object>[],
    'latestEvents': latestEvents ? latestEventsJson() : <Object>[],
  };
}

Future<void> _pumpHome(WidgetTester t, GoldenSize s) async {
  putSeeker();
  Get.put<HomeController>(_Home());
  TripCityCatalog.to.seedForTest(const []);
  Get.put<ExploreHomeController>(ExploreHomeController(repository: kit.repo, clock: () => kit.now, userIdOf: () => kit.user));
  await pumpPhone(t, const Scaffold(extendBody: true, body: HomeScreen()), size: s.size, textScale: s.text, toastHost: true, pages: exploreStubPages(_stubRoutes));
  await settle(t);
}

// withRetry (lib/utils/network_retry.dart) waits 2 s then 5 s before a network error reaches the screen.
Future<void> _pastRetryBackoff(WidgetTester t) async {
  await t.pump(const Duration(seconds: 2));
  await t.pump(const Duration(seconds: 5));
  await t.pump(const Duration(seconds: 1));
  await settle(t);
}

void _expectSections(Set<String> shown) {
  for (final title in _sections) {
    expect(find.text(title), shown.contains(title) ? findsOneWidget : findsNothing, reason: title);
  }
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);

  setUp(() {
    Get.reset();
    exploreVisited.clear();
    kit = ExploreRepoKit();
    OutingRepository.instance = kit.repo;
    TripClock.clockUtc = () => DateTime.utc(2026, 12, 2, 6);
  });

  tearDown(() {
    TripClock.resetClock();
    Get.reset();
  });

  group('E-B1 full data', () {
    for (final s in [...scrollSizes, tablet]) {
      testWidgets('E-B1 at $s', (t) async {
        kit.transport.when('GET', OutingPaths.explore, (_) => envelope(_homeJson()));
        await _pumpHome(t, s);
        expectPinnedPill(ExploreSearchPill.pillKey);
        expect(find.byType(HomeHeroCarousel), findsNothing);
        expectNoSeeAll();
        expect(find.byType(RailChevron), findsNWidgets(3));
        expect(find.descendant(of: find.byType(RecommendedRail), matching: find.byType(RailChevron)), findsNothing);
        expect(find.byType(PersonPortraitCard), findsWidgets);
        expectNameOnlyPeopleCards(agesOf(exploreSample('explore_home.json')['travellers'] as List));
        expect(kit.transport.calls.where((c) => c.path == OutingPaths.explore).length, 1, reason: 'one request per open');
        await frameShot(t, 'E-B1', s);
        await drain(t);
      });
    }

    testWidgets('E-B1 full length at 392', (t) async {
      kit.transport.when('GET', OutingPaths.explore, (_) => envelope(_homeJson()));
      await _pumpHome(t, const GoldenSize(Size(392, 2600), 1.0, '392'));
      _expectSections(_sections.toSet());
      final ys = [for (final title in _sections) t.getTopLeft(find.text(title)).dy];
      for (var i = 1; i < ys.length; i++) {
        expect(ys[i], greaterThan(ys[i - 1]), reason: 'mock order: ${_sections[i]}');
      }
      expect(t.getRect(find.byKey(ExploreSearchPill.pillKey)).bottom, lessThan(ys.first));
      await frameShot(t, 'E-B1', const GoldenSize(Size(392, 2600), 1.0, '392'), extra: 'full');
      await drain(t);
    });

    testWidgets('E-B1 scrolled to the end at 392 (Follow us)', (t) async {
      kit.transport.when('GET', OutingPaths.explore, (_) => envelope(_homeJson()));
      await _pumpHome(t, phone392);
      final pill = t.getRect(find.byKey(ExploreSearchPill.pillKey));
      final pos = t.state<ScrollableState>(find.descendant(of: find.byKey(ExploreHomeBody.scrollKey), matching: find.byType(Scrollable)).first).position;
      pos.jumpTo(pos.maxScrollExtent);
      await settle(t);
      expect(find.text(ExploreStrings.followTitle), findsOneWidget);
      expect(t.getRect(find.byKey(ExploreSearchPill.pillKey)), pill, reason: 'the pill never moves with the body');
      await frameShot(t, 'E-B1', phone392, extra: 'end');
      await drain(t);
    });
  });

  group('S1 header search pill', () {
    for (final s in scrollSizes) {
      testWidgets('S1 at $s', (t) async {
        kit.transport.when('GET', OutingPaths.explore, (_) => envelope(_homeJson()));
        await _pumpHome(t, s);
        expectPinnedPill(ExploreSearchPill.pillKey);
        expect(find.text(ExploreStrings.searchHint), findsOneWidget);
        expect(find.text('Hi, Rahul'), findsOneWidget);
        await frameShot(t, 'S1', s);
        await drain(t);
      });
    }
  });

  group('E-N1 some sections empty (heading + one line)', () {
    for (final s in scrollSizes) {
      testWidgets('E-N1 at $s', (t) async {
        kit.transport.when('GET', OutingPaths.explore, (_) => envelope(_homeJson(travellers: false, upcoming: false)));
        await _pumpHome(t, s);
        expectPinnedPill(ExploreSearchPill.pillKey);
        _expectSections(_sections.toSet());
        expect(find.byType(PersonPortraitCard), findsNothing);
        expect(find.text(ExploreStrings.travellersEmpty), findsOneWidget);
        expect(find.text(ExploreStrings.upcomingEmpty), findsOneWidget);
        expect(find.text(ExploreStrings.trendingEmpty), findsNothing);
        expectNoSeeAll();
        await frameShot(t, 'E-N1', s);
        await drain(t);
      });
    }
  });

  group('E-N2 nothing at all', () {
    for (final s in scrollSizes) {
      testWidgets('E-N2 at $s', (t) async {
        kit.transport.when('GET', OutingPaths.explore, (_) => envelope(clean(exploreSample('explore_home_empty.json'))));
        await _pumpHome(t, s);
        expectPinnedPill(ExploreSearchPill.pillKey);
        _expectSections(_sections.toSet());
        for (final line in const [ExploreStrings.travellersEmpty, ExploreStrings.destinationsEmpty, ExploreStrings.trendingEmpty, ExploreStrings.latestEventsEmpty, ExploreStrings.upcomingEmpty]) {
          expect(find.text(line), findsOneWidget, reason: line);
        }
        expect(find.byType(SeekerHomeSkeleton), findsNothing);
        expect(find.byType(StateCard), findsNothing);
        expect(find.byType(SeekerRailsErrorCard), findsNothing);
        await frameShot(t, 'E-N2', s);
        await drain(t);
      });
    }
  });

  group('E-S2 first load', () {
    for (final s in scrollSizes) {
      testWidgets('E-S2 at $s', (t) async {
        final gate = Completer<void>();
        kit.transport.gate = gate;
        kit.transport.when('GET', OutingPaths.explore, (_) => envelope(_homeJson()));
        await _pumpHome(t, s);
        expectPinnedPill(ExploreSearchPill.pillKey);
        expect(find.byKey(ExploreHomeBody.skeletonKey), findsOneWidget);
        for (final k in const [SeekerHomeSkeleton.peopleKey, SeekerHomeSkeleton.destinationsKey, SeekerHomeSkeleton.plansKey]) {
          expect(find.byKey(k), findsOneWidget);
        }
        expect(t.getRect(find.byKey(ExploreSearchPill.pillKey)).bottom, lessThanOrEqualTo(t.getRect(find.byType(SeekerHomeSkeleton)).top));
        _expectSections(const {});
        await frameShot(t, 'E-S2', s);
        gate.complete();
        await settle(t);
        await drain(t);
      });
    }
  });

  group('E-S3 offline', () {
    for (final s in scrollSizes) {
      testWidgets('E-S3 at $s', (t) async {
        kit.transport.when('GET', OutingPaths.explore, (_) => throw DioException(requestOptions: RequestOptions(path: OutingPaths.explore), type: DioExceptionType.connectionError));
        await _pumpHome(t, s);
        await _pastRetryBackoff(t);
        expectPinnedPill(ExploreSearchPill.pillKey);
        expect(find.byKey(ExploreHomeBody.offlineKey), findsOneWidget);
        expect(find.byKey(ExploreHomeBody.errorKey), findsNothing);
        expect(find.text('Retry'), findsOneWidget);
        _expectSections(const {});
        await frameShot(t, 'E-S3', s);
        await drain(t);
      });
    }
  });

  group('E-S4 error', () {
    for (final s in scrollSizes) {
      testWidgets('E-S4 at $s', (t) async {
        kit.transport.when('GET', OutingPaths.explore, (_) => throw refusal(OutingPaths.explore, 500, 'ServerError'));
        await _pumpHome(t, s);
        expectPinnedPill(ExploreSearchPill.pillKey);
        expect(find.byKey(ExploreHomeBody.errorKey), findsOneWidget);
        expect(find.byType(SeekerRailsErrorCard), findsOneWidget);
        expect(find.byKey(ExploreHomeBody.offlineKey), findsNothing);
        _expectSections(const {});
        await frameShot(t, 'E-S4', s);
        await drain(t);
      });
    }
  });

  Future<void> pumpList(WidgetTester t, ExplorePlansMode mode, GoldenSize s) async {
    putSeeker();
    kit.transport.when('GET', OutingPaths.feed, (_) => envelope(clean(exploreSample('feed_all_page.json'))));
    await pumpPhone(
      t,
      ExplorePlansListScreen(mode: mode, controller: ExplorePlansListController(mode, repository: kit.repo)),
      size: s.size,
      textScale: s.text,
      toastHost: true,
      pages: exploreStubPages([OutingRouteNames.page]),
    );
    await settle(t);
  }

  for (final (frame, mode, title) in [
    ('E-L0', ExplorePlansMode.trending, ExploreStrings.trendingTitle),
    ('E-L1', ExplorePlansMode.upcoming, ExploreStrings.upcomingTitle),
  ]) {
    group('$frame list', () {
      for (final s in scrollSizes) {
        testWidgets('$frame at $s', (t) async {
          await pumpList(t, mode, s);
          expect(find.text(title), findsOneWidget);
          expect(find.byType(PlanListCard), findsWidgets);
          expect(find.byType(ChoicePill), findsNothing, reason: 'no chips on the list');
          expectNoSeeAll();
          expect(kit.transport.calls.first.params!['sort'], mode == ExplorePlansMode.trending ? 'popular' : 'start');
          await frameShot(t, frame, s);
          await drain(t);
        });
      }
    });
  }

  group('E-D1 destinations grid', () {
    for (final s in scrollSizes) {
      testWidgets('E-D1 at $s', (t) async {
        putSeeker();
        kit.transport.when('GET', OutingPaths.destinations, (_) => envelope(clean(exploreSample('destinations.json'))));
        final store = DestinationsStore(repository: kit.repo, clock: () => kit.now, userIdOf: () => kit.user);
        await pumpPhone(t, ExploreDestinationsScreen(store: store), size: s.size, textScale: s.text, toastHost: true, pages: exploreStubPages([ExploreRouteNames.cityPlans]));
        await settle(t);
        expect(find.text(ExploreStrings.destinationsTitle), findsOneWidget);
        expect(find.byKey(ExploreDestinationsScreen.gridKey), findsOneWidget);
        expect(find.byType(TripCityTile), findsWidgets);
        expect(find.byKey(ExploreDestinationsScreen.searchKey), findsOneWidget);
        expectNoSeeAll();
        await frameShot(t, 'E-D1', s);
        await drain(t);
      });
    }
  });
}
