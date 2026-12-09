import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/screens/trips_discovery_screen.dart';
import 'package:bakhli/features/trip/trip_strings_hub.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_tile_config.dart';
import 'package:bakhli/navigation/tour_keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/five_sizes.dart';
import '../../support/real_phone.dart';
import '../outings/page/outing_page_test_kit.dart';

late FakeOutingTransport t;
final log = <String>[];

Widget _screen() => const TripsDiscoveryScreen();

final _pages = [
  GetPage(name: OutingRouteNames.plansHub, page: () => const Scaffold(body: Text('plans page'))),
  GetPage(name: OutingRouteNames.eventsHub, page: () => const Scaffold(body: Text('events page'))),
  GetPage(name: OutingRouteNames.ridesHub, page: () => const Scaffold(body: Text('rides page'))),
  GetPage(name: OutingRouteNames.feed, page: () => const Scaffold(body: Text('feed page'))),
];

Future<void> _pump(WidgetTester tester, {Size size = phoneSize, double scale = 1.0}) async {
  await pumpAtSize(tester, _screen(), size, textScale: scale);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Finder _tile(String id) => find.byKey(TripsDiscoveryScreen.tileKey(id));

void main() {
  setUp(() {
    log.clear();
    t = FakeOutingTransport();
    t.when('GET', OutingPaths.mine, (_) => envelope({'items': const [], 'nextCursor': null}));
    OutingRepository.instance = repoWith(t);
    Get.put<TripCityCatalog>(FakeCatalog(), permanent: true);
    stubSeams(log);
    TripClock.clockUtc = () => DateTime.utc(2030, 12, 2, 6);
  });
  tearDown(() {
    TripClock.resetClock();
    Get.reset();
  });

  testWidgets('section 1: header, "What do you need?", CREATE TRIP first and CREATE EVENT right under it', (tester) async {
    await _pump(tester);
    expect(find.text(TripStringsHub.needTitle), findsOneWidget);
      expect(find.text(TripStringsHub.needSub), findsOneWidget);
    expect(find.text(OutingStrings.tripsHeader), findsNothing);
    expect(find.byWidgetPredicate(
          (w) => w is RoundIconButton3D && w.asset == ListingArt.clipboard,
        ),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is RoundIconButton3D && w.asset == ListingArt.bell,
        ), findsOneWidget);
    expect(_tile(HubTiles.plansId), findsOneWidget);
    expect(_tile(HubTiles.eventsId), findsOneWidget);
    final plans = tester.getRect(_tile(HubTiles.plansId));
    final events = tester.getRect(_tile(HubTiles.eventsId));
    final title = tester.getRect(find.text(TripStringsHub.needTitle));
    expect(plans.top, greaterThan(title.bottom));
    expect(events.top, greaterThan(plans.bottom), reason: 'the event tile sits directly below CREATE TRIP');
  });

  testWidgets('tiles run down the page in the owner order', (tester) async {
    await _pump(tester, size: const Size(392, 2400));
    final tops = [for (final id in ['plans', 'events', 'rides', 'groups', 'taxi', 'stays', 'rentals']) tester.getRect(_tile(id)).top];
    expect(tops, [...tops]..sort());
    expect(tops.toSet().length, tops.length);
  });

  testWidgets('no start cards, no "Your trips", no See all, no empty line, no list call on the tab itself', (tester) async {
    await _pump(tester);
    expect(find.text(OutingStrings.planCardTitle), findsNothing);
    expect(find.text(OutingStrings.eventCardTitle), findsNothing);
    expect(find.text(OutingStrings.yourTrips), findsNothing);
    expect(find.text(OutingStrings.seeAll), findsNothing);
    expect(find.textContaining(OutingStrings.seeAll), findsNothing);
    expect(find.text(OutingStrings.noTripsYet), findsNothing);
    expect(find.byKey(const ValueKey('stub_plan_strip')), findsNothing);
    expect(find.byKey(const ValueKey('stub_locked_items')), findsNothing);
    expect(t.calls.where((c) => c.path == OutingPaths.mine), isEmpty);
  });

  testWidgets('CREATE TRIP opens the Plans page', (tester) async {
    await pumpPhone(tester, _screen(), pages: _pages);
    await tester.pump();
    await tester.tap(_tile(HubTiles.plansId));
    await tester.pumpAndSettle();
    expect(find.text('plans page'), findsOneWidget);
    expect(log, isEmpty, reason: 'the limit gate runs on Start inside the page, not on the tile');
  });

  testWidgets('CREATE EVENT opens the Events page', (tester) async {
    await pumpPhone(tester, _screen(), pages: _pages);
    await tester.pump();
    await tester.tap(_tile(HubTiles.eventsId));
    await tester.pumpAndSettle();
    expect(find.text('events page'), findsOneWidget);
  });

  testWidgets('CREATE BIKE RIDE opens the Rides page and sits right below CREATE EVENT', (tester) async {
    await pumpPhone(tester, _screen(), pages: _pages);
    await tester.pump();
    final rides = _tile(HubTiles.ridesId);
    await tester.scrollUntilVisible(rides, 300, scrollable: find.byType(Scrollable).first);
    expect(tester.getRect(rides).top, greaterThan(tester.getRect(_tile(HubTiles.eventsId)).bottom));
    expect(find.text('CREATE BIKE RIDE'), findsOneWidget);
    expect(find.text('Plan your next ride with a squad'), findsOneWidget);
    await tester.tap(rides);
    await tester.pumpAndSettle();
    expect(find.text('rides page'), findsOneWidget);
    expect(log, isEmpty);
  });

  testWidgets('kept hub tiles follow; where and buddy ids are gone; groups opens the feed', (tester) async {
    await pumpPhone(tester, _screen(), pages: _pages);
    await tester.pump();
    expect(HubTiles.all.map((c) => c.id), isNot(contains('where')));
    expect(HubTiles.all.map((c) => c.id), isNot(contains('buddy')));
    final groups = _tile('groups');
    await tester.scrollUntilVisible(groups, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(groups);
    await tester.pumpAndSettle();
    expect(find.text('feed page'), findsOneWidget);
  });

  testWidgets('tour targets moved to the two top tiles', (tester) async {
    await _pump(tester);
    expect(find.descendant(of: find.byKey(TourKeys.tripsPlanCard), matching: _tile(HubTiles.plansId)), findsOneWidget);
    expect(find.descendant(of: find.byKey(TourKeys.tripsEventCard), matching: _tile(HubTiles.eventsId)), findsOneWidget);
  });

  group('sizes (section 1)', () {
    testSevenSizes('Trips tab', _screen);
  });

  group('goldens', () {
    testWidgets('T1 Trips tab tiles', (tester) async {
      await _pump(tester, size: const Size(392, 780));
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/T1.png'));
    });
  });
}
