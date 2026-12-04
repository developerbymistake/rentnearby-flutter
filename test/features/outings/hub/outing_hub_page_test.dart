import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/tone_segment_control.dart';
import 'package:bakhli/features/outings/controllers/my_outings_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/hub/outing_hub_page.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/page_routes.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/trip_strings_hub.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/real_phone.dart';
import '../page/outing_page_test_kit.dart';

late FakeOutingTransport t;
final log = <String>[];
final banners = <OutingKind>[];

Map<String, dynamic> _page(List<Map<String, dynamic>> items, {String? next}) => envelope({'items': items, 'nextCursor': next});

final _event = {'mode': 'at', 'eventAt': '2030-12-07T12:30:00Z'};

List<Map<String, dynamic>> get _mine => [
      cardJson('p1', title: 'Nainital trip'),
      cardJson('p2', title: 'Goa plan', when: {'mode': 'rough', 'months': 2}, visibility: 'private'),
      cardJson('e1', kind: 'event', title: 'Open mic night', when: _event),
      cardJson('e2', kind: 'event', title: 'Sunday lake clean-up', when: _event),
    ];

List<Map<String, dynamic>> get _joined => [
      cardJson('pj', title: 'Rishikesh rafting', myState: 'member'),
      cardJson('ej', kind: 'event', title: 'Sunrise hike', myState: 'member', when: _event),
    ];

List<Map<String, dynamic>> get _requested => [
      cardJson('pq', title: 'Kasol plan', myState: 'requested'),
      cardJson('eq', kind: 'event', title: 'Bhimtal kayak meet', myState: 'requested', when: _event),
    ];

List<Map<String, dynamic>> get _past => [
      cardJson('pp', title: 'Old Manali trip', status: 'completed', myState: 'member'),
      cardJson('ep', kind: 'event', title: 'Diwali meetup', status: 'completed', when: _event),
    ];

void _serve({
  List<Map<String, dynamic>>? mine,
  List<Map<String, dynamic>>? joined,
  List<Map<String, dynamic>>? requested,
  List<Map<String, dynamic>>? past,
}) {
  t.when('GET', OutingPaths.mine, (c) {
    final kind = c.params?['kind'];
    final list = switch (c.params?['tab']) {
      'joined' => joined ?? _joined,
      'past' => past ?? _past,
      OutingMineTab.requested => requested ?? _requested,
      _ => mine ?? _mine,
    };
    return _page([for (final i in list) if (kind == null || i['kind'] == kind) i]);
  });
}

void _serveEmpty() => _serve(mine: const [], joined: const [], requested: const [], past: const []);

Widget _hub(OutingKind kind) => OutingHubPage(kind: kind, controller: MyOutingsController(repository: OutingRepository.instance));

final _routes = [
  GetPage(name: OutingRouteNames.create, page: () => const Scaffold(body: Text('create page'))),
  GetPage(name: OutingRouteNames.page, page: () => const Scaffold(body: Text('outing page'))),
];

Future<void> _pump(WidgetTester tester, Widget w, {Size size = phoneSize, double scale = 1.0}) async {
  await pumpAtSize(tester, w, size, textScale: scale);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Finder _inTabs(String label) => find.descendant(of: find.byKey(OutingHubPage.tabsKey), matching: find.text(label));

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.ensureVisible(_inTabs(label));
  await tester.tap(_inTabs(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUp(() {
    log.clear();
    banners.clear();
    t = FakeOutingTransport();
    OutingRepository.instance = repoWith(t);
    stubSeams(log);
    Get.put<TripCityCatalog>(FakeCatalog());
    OutingHubPage.lockedBanner = (k) {
      banners.add(k);
      return SizedBox(key: ValueKey('stub_locked_${k.wire}'), height: 10);
    };
    TripClock.clockUtc = () => DateTime.utc(2030, 12, 2, 6);
  });
  tearDown(() {
    TripClock.resetClock();
    Get.reset();
  });

  group('section 2: Plans page', () {
    testWidgets('frame P/M: Plan a trip card only, strip and the plans banner under it, "Your trips" = plans only', (tester) async {
      _serve();
      await _pump(tester, _hub(OutingKind.plan));
      expect(find.byKey(OutingHubPage.startCardKey), findsOneWidget);
      expect(find.text(OutingStrings.planCardTitle), findsOneWidget);
      expect(find.text(OutingStrings.eventCardTitle), findsNothing);
      expect(find.text(OutingStrings.planCardLineShort), findsOneWidget, reason: 'the list is not empty');
      expect(find.byKey(const ValueKey('stub_plan_strip')), findsOneWidget);
      expect(find.byKey(const ValueKey('stub_locked_plan')), findsOneWidget);
      expect(banners.toSet(), {OutingKind.plan}, reason: 'the banner counts plans only');
      final card = tester.getRect(find.byKey(OutingHubPage.startCardKey));
      final strip = tester.getRect(find.byKey(const ValueKey('stub_plan_strip')));
      expect(strip.top, greaterThanOrEqualTo(card.bottom));
      expect(find.text(OutingStrings.yourTrips), findsOneWidget);
      expect(find.text(TripStringsHub.yourEvents), findsNothing);
      expect(find.text('Nainital trip'), findsOneWidget);
      expect(find.text('Goa plan'), findsOneWidget);
      expect(find.text('Open mic night'), findsNothing);
      expect(find.byKey(OutingHubPage.datesSetKey), findsOneWidget);
      expect(find.byKey(OutingHubPage.datesOpenKey), findsOneWidget);
      expect(find.textContaining(OutingStrings.seeAll), findsNothing);
    });

    testWidgets('every list call carries kind=plan (GET /trips/mine?tab=..&kind=plan), all three tabs + requests', (tester) async {
      _serve();
      await _pump(tester, _hub(OutingKind.plan));
      final calls = t.calls.where((c) => c.path == OutingPaths.mine).toList();
      expect(calls, isNotEmpty);
      expect(calls.every((c) => c.params?['kind'] == 'plan'), isTrue);
      expect(calls.map((c) => c.params?['tab']).toSet(), {'mine', 'joined', 'past', OutingMineTab.requested});
    });

    testWidgets('broad segmented control: ONE track (the create-flow ToneSegmentControl) with My Trips / Joined / Past', (tester) async {
      _serve();
      await _pump(tester, _hub(OutingKind.plan));
      final seg = tester.widget<ToneSegmentControl>(find.byKey(OutingHubPage.tabsKey));
      expect(seg.labels, [OutingStrings.tabMyTrips, OutingStrings.tabJoined, OutingStrings.tabPast]);
      expect(seg.selected, 0);
    });

    testWidgets('frame MJ: Joined = my open plan request first with Request pending, then the joined plan', (tester) async {
      _serve();
      await _pump(tester, _hub(OutingKind.plan));
      await _tapTab(tester, OutingStrings.tabJoined);
      expect(tester.widget<ToneSegmentControl>(find.byKey(OutingHubPage.tabsKey)).selected, 1);
      final req = find.byKey(OutingHubPage.cardKey('pq'));
      final joined = find.byKey(OutingHubPage.cardKey('pj'));
      expect(req, findsOneWidget);
      expect(joined, findsOneWidget);
      expect(tester.getRect(req).top, lessThan(tester.getRect(joined).top));
      expect(find.descendant(of: req, matching: find.text(OutingStrings.requestPending)), findsOneWidget);
      expect(find.descendant(of: joined, matching: find.text(OutingStrings.requestPending)), findsNothing);
      expect(find.text('Kasol plan'), findsOneWidget);
      expect(find.text('Bhimtal kayak meet'), findsNothing);
      expect(find.byKey(OutingHubPage.datesSetKey), findsNothing, reason: 'no date groups on Joined');
    });

    testWidgets('Past tab: finished plans only', (tester) async {
      _serve();
      await _pump(tester, _hub(OutingKind.plan));
      await _tapTab(tester, OutingStrings.tabPast);
      expect(find.text('Old Manali trip'), findsOneWidget);
      expect(find.text('Diwali meetup'), findsNothing);
      expect(find.text('Nainital trip'), findsNothing);
    });

    testWidgets('an empty tab stays: no created plans -> all three tabs, Joined selected first', (tester) async {
      _serve(mine: const []);
      await _pump(tester, _hub(OutingKind.plan));
      final seg = tester.widget<ToneSegmentControl>(find.byKey(OutingHubPage.tabsKey));
      expect(seg.labels, [OutingStrings.tabMyTrips, OutingStrings.tabJoined, OutingStrings.tabPast]);
      expect(seg.selected, 1);
      expect(find.text('Kasol plan'), findsOneWidget);
      await _tapTab(tester, OutingStrings.tabMyTrips);
      expect(find.text(OutingStrings.noDatedOnes), findsOneWidget);
      expect(find.text(OutingStrings.noOpenOnes), findsOneWidget);
    });

    testWidgets('all three empty: title, tabs and both groups stay with one line each', (tester) async {
      _serveEmpty();
      await _pump(tester, _hub(OutingKind.plan));
      expect(find.byKey(OutingHubPage.blockKey), findsOneWidget);
      expect(find.byKey(OutingHubPage.tabsKey), findsOneWidget);
      expect(find.text(OutingStrings.yourTrips), findsOneWidget);
      expect(find.text(OutingStrings.noDatedOnes), findsOneWidget);
      expect(find.text(OutingStrings.noOpenOnes), findsOneWidget);
      expect(find.byKey(OutingHubPage.loadingKey), findsNothing);
      expect(find.byKey(OutingHubPage.errorKey), findsNothing);
      expect(find.text(OutingStrings.planCardLine), findsOneWidget);
      await _tapTab(tester, OutingStrings.tabPast);
      expect(find.text(OutingStrings.pastEmpty(OutingKind.plan)), findsOneWidget);
    });

    testWidgets('loading: skeleton while the first page is on its way', (tester) async {
      final gate = Completer<Object?>();
      t.when('GET', OutingPaths.mine, (_) => gate.future);
      await _pump(tester, _hub(OutingKind.plan));
      expect(find.byKey(OutingHubPage.loadingKey), findsOneWidget);
      gate.complete(_page(const []));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(OutingHubPage.loadingKey), findsNothing);
    });

    testWidgets('error with no snapshot: StateCard error, Retry loads again', (tester) async {
      var fail = true;
      t.when('GET', OutingPaths.mine, (c) {
        if (fail) throw refusal(OutingPaths.mine, 500, 'Boom');
        return _page([cardJson('p1', title: 'Nainital trip')]);
      });
      await _pump(tester, _hub(OutingKind.plan));
      expect(find.byKey(OutingHubPage.errorKey), findsOneWidget);
      fail = false;
      await tester.tap(find.text(OutingStrings.retry));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(OutingHubPage.errorKey), findsNothing);
      expect(find.text('Nainital trip'), findsWidgets);
    });

    testWidgets('offline with the saved first page: cards stay, one offline line', (tester) async {
      await OutingRepository.instance.cache.saveSnapshot('mine:mine:plan', _page([cardJson('p1', title: 'Nainital trip')]));
      t.when('GET', OutingPaths.mine, (_) => throw DioException(requestOptions: RequestOptions(path: OutingPaths.mine), type: DioExceptionType.connectionError));
      await _pump(tester, _hub(OutingKind.plan));
      expect(find.byKey(OutingHubPage.loadingKey), findsNothing);
      expect(find.text('Nainital trip'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(find.byKey(OutingHubPage.offlineKey), findsOneWidget);
    });

    testWidgets('full list, no first-3 cut: the next page loads on scroll (existing paging)', (tester) async {
      final first = [for (var i = 0; i < 5; i++) cardJson('a$i', title: 'Plan $i')];
      t.when('GET', OutingPaths.mine, (c) {
        if (c.params?['tab'] != 'mine') return _page(const []);
        return c.params?['cursor'] == null ? _page(first, next: 'k2') : _page([cardJson('z9', title: 'Plan from page two')]);
      });
      await _pump(tester, _hub(OutingKind.plan));
      // Rows are built lazily, so scroll down to the 4th card.
      await tester.scrollUntilVisible(find.byKey(OutingHubPage.cardKey('a3')), 150, scrollable: find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first);
      expect(find.byKey(OutingHubPage.cardKey('a3')), findsOneWidget);
      for (var i = 0; i < 8 && find.text('Plan from page two').evaluate().isEmpty; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('Plan from page two'), findsOneWidget);
      expect(t.calls.where((c) => c.params?['cursor'] == 'k2' && c.params?['kind'] == 'plan'), hasLength(1));
    });

    testWidgets('locked owner card uses the locked card', (tester) async {
      _serve(mine: [cardJson('l1', title: 'Locked trip', locked: true)], joined: const [], requested: const [], past: const []);
      await _pump(tester, _hub(OutingKind.plan));
      expect(find.byKey(const ValueKey('stub_locked_card')), findsOneWidget);
    });

    testWidgets('Start goes through the limit gate (plan), then the create route; a card opens its page', (tester) async {
      _serve();
      await pumpPhone(tester, _hub(OutingKind.plan), pages: _routes);
      await tester.pump();
      await tester.tap(find.byKey(OutingHubPage.startCardKey));
      await tester.pumpAndSettle();
      expect(log, ['gate plan']);
      expect(find.text('create page'), findsOneWidget);
    });

    testWidgets('a reached limit keeps the user on the page (the gate shows its sheet)', (tester) async {
      _serve();
      stubSeams(log, canCreate: false);
      await pumpPhone(tester, _hub(OutingKind.plan), pages: _routes);
      await tester.pump();
      await tester.tap(find.byKey(OutingHubPage.startCardKey));
      await tester.pumpAndSettle();
      expect(log, ['gate plan']);
      expect(find.text('create page'), findsNothing);
    });

    testWidgets('a card opens the plan page', (tester) async {
      _serve();
      await pumpPhone(tester, _hub(OutingKind.plan), pages: _routes);
      await tester.pump();
      await tester.tap(find.text('Nainital trip'));
      await tester.pumpAndSettle();
      expect(find.text('outing page'), findsOneWidget);
    });

    testWidgets('pushed page shows the back circle and Back pops', (tester) async {
      _serve();
      await pumpPhone(
        tester,
        Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => _hub(OutingKind.plan))), child: const Text('open')))),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(OutingHubPage.startCardKey), findsOneWidget);
      await tester.tap(find.byKey(FlowHeader.backKey));
      await tester.pumpAndSettle();
      expect(find.byKey(OutingHubPage.startCardKey), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  });

  group('section 3: Events page', () {
    testWidgets('frame E: Create an event card only, the events banner, "Your events" = events only', (tester) async {
      _serve();
      await _pump(tester, _hub(OutingKind.event));
      expect(find.text(OutingStrings.eventCardTitle), findsOneWidget);
      expect(find.text(OutingStrings.planCardTitle), findsNothing);
      expect(find.text(OutingStrings.eventCardLineShort), findsOneWidget);
      expect(find.byKey(const ValueKey('stub_locked_event')), findsOneWidget);
      expect(banners.toSet(), {OutingKind.event});
      expect(find.text(TripStringsHub.yourEvents), findsOneWidget);
      expect(find.text(OutingStrings.yourTrips), findsNothing);
      expect(find.text('Open mic night'), findsOneWidget);
      expect(find.text('Sunday lake clean-up'), findsOneWidget);
      expect(find.text('Nainital trip'), findsNothing);
      expect(t.calls.where((c) => c.path == OutingPaths.mine).every((c) => c.params?['kind'] == 'event'), isTrue);
    });

    testWidgets('frame EJ: Joined = the request "Bhimtal kayak meet" (Request pending) first, then "Sunrise hike"', (tester) async {
      _serve();
      await _pump(tester, _hub(OutingKind.event));
      await _tapTab(tester, OutingStrings.tabJoined);
      final req = find.byKey(OutingHubPage.cardKey('eq'));
      final joined = find.byKey(OutingHubPage.cardKey('ej'));
      expect(tester.getRect(req).top, lessThan(tester.getRect(joined).top));
      expect(find.descendant(of: req, matching: find.text(OutingStrings.requestPending)), findsOneWidget);
      expect(find.text('Kasol plan'), findsNothing);
    });

    testWidgets('Start goes through the limit gate with the event kind', (tester) async {
      _serve();
      await pumpPhone(tester, _hub(OutingKind.event), pages: _routes);
      await tester.pump();
      await tester.tap(find.byKey(OutingHubPage.startCardKey));
      await tester.pumpAndSettle();
      expect(log, ['gate event']);
      expect(find.text('create page'), findsOneWidget);
    });

    testWidgets('no events at all: title and Dates set stay with one line, no open-dates group', (tester) async {
      _serveEmpty();
      await _pump(tester, _hub(OutingKind.event));
      expect(find.byKey(OutingHubPage.blockKey), findsOneWidget);
      expect(find.text(TripStringsHub.yourEvents), findsOneWidget);
      expect(find.text(OutingStrings.noDatedOnes), findsOneWidget);
      expect(find.byKey(OutingHubPage.datesOpenKey), findsNothing);
      expect(find.text(OutingStrings.eventCardLine), findsOneWidget);
    });
  });

  group('sizes (sections 2 and 3)', () {
    setUp(_serve);
    testSevenSizes('Plans page', () => _hub(OutingKind.plan));
    testSevenSizes('Events page', () => _hub(OutingKind.event));
  });

  testWidgets('card: a rough plan shows the window as its line and the visibility as a tag', (tester) async {
    _serve();
    await _pump(tester, _hub(OutingKind.plan), size: const Size(392, 1400));
    final rough = find.byKey(OutingHubPage.cardKey('p2'));
    expect(find.descendant(of: rough, matching: find.text(OutingStrings.withinMonths(2))), findsOneWidget);
    expect(find.descendant(of: rough, matching: find.text(OutingStrings.visibilityTag(OutingVisibility.private))), findsOneWidget);
  });

  testWidgets('320x640 at text 1.3, Joined tab: no overflow', (tester) async {
    _serve();
    await _pump(tester, _hub(OutingKind.plan), size: const Size(320, 640), scale: 1.3);
    await _tapTab(tester, OutingStrings.tabJoined);
    expect(tester.takeException(), isNull);
  });

  group('goldens', () {
    testWidgets('P plans page, My Trips', (tester) async {
      _serve();
      await _pump(tester, _hub(OutingKind.plan), size: const Size(392, 800));
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/P_392x800.png'));
    });
    testWidgets('MJ plans page, Joined', (tester) async {
      _serve();
      await _pump(tester, _hub(OutingKind.plan), size: const Size(392, 800));
      await _tapTab(tester, OutingStrings.tabJoined);
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/MJ_392x800.png'));
    });
    testWidgets('E events page, My Trips', (tester) async {
      _serve();
      await _pump(tester, _hub(OutingKind.event), size: const Size(392, 800));
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/E_392x800.png'));
    });
    testWidgets('EJ events page, Joined', (tester) async {
      _serve();
      await _pump(tester, _hub(OutingKind.event), size: const Size(392, 800));
      await _tapTab(tester, OutingStrings.tabJoined);
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/EJ_392x800.png'));
    });
    testWidgets('P0 plans page, nothing yet', (tester) async {
      _serveEmpty();
      await _pump(tester, _hub(OutingKind.plan), size: const Size(392, 800));
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/P0_392x800.png'));
    });
  });

  test('the two pages are registered, traveller-only and in the push/offline route list', () {
    expect(outingPagePages.map((p) => p.name), containsAll([OutingRouteNames.plansHub, OutingRouteNames.eventsHub]));
    expect(OutingRouteNames.travellerOnly, containsAll([OutingRouteNames.plansHub, OutingRouteNames.eventsHub]));
    expect(OutingRouteNames.all, containsAll([OutingRouteNames.plansHub, OutingRouteNames.eventsHub]));
  });
}
