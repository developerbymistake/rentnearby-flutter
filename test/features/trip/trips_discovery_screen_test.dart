import 'package:bakhli/features/outings/controllers/my_outings_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/screens/trips_discovery_screen.dart';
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

void _serve(List<Map<String, dynamic>> items) =>
    t.when('GET', OutingPaths.mine, (_) => envelope({'items': items, 'nextCursor': null}));

Widget _screen() => TripsDiscoveryScreen(controller: MyOutingsController(repository: OutingRepository.instance));

final _pages = [
  GetPage(name: OutingRouteNames.create, page: () => const Scaffold(body: Text('create page'))),
  GetPage(name: OutingRouteNames.myOutings, page: () => const Scaffold(body: Text('my outings page'))),
  GetPage(name: OutingRouteNames.feed, page: () => const Scaffold(body: Text('feed page'))),
  GetPage(name: OutingRouteNames.page, page: () => const Scaffold(body: Text('outing page'))),
];

Future<void> _pump(WidgetTester tester, {Size size = phoneSize, double scale = 1.0}) async {
  await pumpAtSize(tester, _screen(), size, textScale: scale);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUp(() {
    log.clear();
    t = FakeOutingTransport();
    OutingRepository.instance = repoWith(t);
    Get.put<TripCityCatalog>(FakeCatalog(), permanent: true);
    stubSeams(log);
    TripClock.clockUtc = () => DateTime.utc(2030, 12, 2, 6);
  });
  tearDown(() {
    TripClock.resetClock();
    Get.reset();
  });

  testWidgets('frame 0: both start cards, strip and banner under them, "Your trips" empty line', (tester) async {
    _serve(const []);
    await _pump(tester);
    expect(find.byKey(TripsDiscoveryScreen.planCardKey), findsOneWidget);
    expect(find.byKey(TripsDiscoveryScreen.eventCardKey), findsOneWidget);
    expect(find.text(OutingStrings.planCardTitle), findsOneWidget);
    expect(find.text(OutingStrings.eventCardTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('stub_plan_strip')), findsOneWidget);
    expect(find.byKey(const ValueKey('stub_locked_items')), findsOneWidget);
    expect(find.byKey(TripsDiscoveryScreen.emptyKey), findsOneWidget);
    expect(find.byKey(TripsDiscoveryScreen.seeAllKey), findsNothing);
    expect(find.text(OutingStrings.planCardLine), findsOneWidget);
    expect(find.text(OutingStrings.eventCardLine), findsOneWidget);
    final plan = tester.getRect(find.byKey(TripsDiscoveryScreen.planCardKey));
    final strip = tester.getRect(find.byKey(const ValueKey('stub_plan_strip')));
    expect(strip.top, greaterThan(plan.bottom), reason: 'the strip sits under the start cards (RC-16)');
  });

  testWidgets('0b: BOTH start cards stay, first three cards and See all, no paging (RC-7)', (tester) async {
    _serve([
      cardJson('a', title: 'Nainital trip'),
      cardJson('b', kind: 'event', title: 'Sunday lake clean-up', when: {'mode': 'at', 'eventAt': '2030-12-07T12:30:00Z'}),
      cardJson('c', title: 'Goa plan', when: {'mode': 'rough', 'months': 2}, visibility: 'private'),
      cardJson('d', title: 'Fourth plan'),
    ]);
    await _pump(tester);
    expect(find.byKey(TripsDiscoveryScreen.planCardKey), findsOneWidget);
    expect(find.byKey(TripsDiscoveryScreen.eventCardKey), findsOneWidget);
    expect(find.text('Nainital trip'), findsOneWidget);
    expect(find.text('Goa plan'), findsOneWidget);
    expect(find.text('Fourth plan'), findsNothing);
    expect(find.byKey(TripsDiscoveryScreen.seeAllKey), findsOneWidget);
    expect(find.text(OutingStrings.planCardLineShort), findsOneWidget, reason: '0b draws the short lines (UIB-09)');
    expect(find.text(OutingStrings.eventCardLineShort), findsOneWidget);
    expect(find.text(OutingStrings.planCardLine), findsNothing);
    expect(find.text(OutingStrings.eventCardLine), findsNothing);
  });

  testWidgets('the start cards go through the limit gate, then the create route', (tester) async {
    _serve(const []);
    await pumpPhone(tester, _screen(), pages: _pages);
    await tester.pump();
    await tester.tap(find.byKey(TripsDiscoveryScreen.eventCardKey));
    await tester.pumpAndSettle();
    expect(log, ['gate event']);
    expect(find.text('create page'), findsOneWidget);
  });

  testWidgets('a reached limit keeps the user on the tab (the gate shows its sheet)', (tester) async {
    _serve(const []);
    stubSeams(log, canCreate: false);
    await pumpPhone(tester, _screen(), pages: _pages);
    await tester.pump();
    await tester.tap(find.byKey(TripsDiscoveryScreen.planCardKey));
    await tester.pumpAndSettle();
    expect(log, ['gate plan']);
    expect(find.text('create page'), findsNothing);
  });

  testWidgets('kept hub tiles below; where and buddy tiles are gone; groups opens the feed', (tester) async {
    _serve(const []);
    await pumpPhone(tester, _screen(), pages: _pages);
    await tester.pump();
    expect(HubTiles.all.map((c) => c.id), isNot(contains('where')));
    expect(HubTiles.all.map((c) => c.id), isNot(contains('buddy')));
    final groups = find.byKey(const ValueKey('hub-tile-groups'));
    await tester.scrollUntilVisible(groups, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(groups);
    await tester.pumpAndSettle();
    expect(find.text('feed page'), findsOneWidget);
  });

  testWidgets('tour targets are the two start cards (key tour_trips_seen_v2 by APP-7)', (tester) async {
    _serve(const []);
    await _pump(tester);
    expect(find.byKey(TourKeys.tripsPlanCard), findsOneWidget);
    expect(find.byKey(TourKeys.tripsEventCard), findsOneWidget);
  });

  testWidgets('load error with no snapshot: inline StateCard error', (tester) async {
    t.when('GET', OutingPaths.mine, (_) => throw refusal(OutingPaths.mine, 500, 'Boom'));
    await _pump(tester);
    expect(find.byKey(TripsDiscoveryScreen.errorKey), findsOneWidget);
  });

  group('sizes (0, 0b)', () {
    setUp(() => _serve([cardJson('a', title: 'Nainital trip'), cardJson('c', title: 'Goa plan', when: {'mode': 'rough', 'months': 2})]));
    testSevenSizes('Trips tab', _screen);
  });

  group('goldens', () {
    testWidgets('0', (tester) async {
      _serve(const []);
      await _pump(tester, size: const Size(392, 780));
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/0.png'));
    });
    testWidgets('0b', (tester) async {
      _serve([
        cardJson('a', title: 'Nainital trip'),
        cardJson('b', kind: 'event', title: 'Sunday lake clean-up', when: {'mode': 'at', 'eventAt': '2030-12-07T12:30:00Z'}),
        cardJson('c', title: 'Goa plan', when: {'mode': 'rough', 'months': 2}, visibility: 'private'),
      ]);
      await _pump(tester, size: const Size(392, 780));
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/0b.png'));
    });
  });

  test('OutingKind wire of the chips', () => expect(OutingKind.event.wire, 'event'));
}
