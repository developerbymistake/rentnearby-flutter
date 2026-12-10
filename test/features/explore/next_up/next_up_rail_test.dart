import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/explore/next_up/next_up_card.dart';
import 'package:bakhli/features/explore/next_up/next_up_controller.dart';
import 'package:bakhli/features/explore/next_up/next_up_rail.dart';
import 'package:bakhli/features/explore/next_up/next_up_rows.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/trip/travel_find.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../social/shared/social_test_support.dart' show drain, initSocialTestStorage, pumpSocial, putSeeker, settle;
import 'next_up_kit.dart';

final List<(String, Object?)> _opened = [];

final _routes = [
  for (final r in [
    OutingRouteNames.page,
    AppRoutes.tripReplies,
    AppRoutes.myEnquiries,
    AppRoutes.tripTaxiStatus,
    AppRoutes.stayBrowse,
    AppRoutes.taxiBrowse,
    AppRoutes.dmRoom,
    AppRoutes.tripExpenses,
    AppRoutes.tripSettle,
    AppRoutes.tripMoneySummary,
    AppRoutes.tripMyShare,
  ])
    GetPage<dynamic>(
      name: r,
      page: () {
        _opened.add((r, Get.arguments));
        return const Scaffold(body: SizedBox());
      },
    ),
];

void main() {
  late ExploreRepoKit kit;

  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);

  setUp(() {
    Get.reset();
    _opened.clear();
    kit = ExploreRepoKit();
    OutingRepository.instance = kit.repo;
    TravelFind.allowed = (_) => true;
  });
  tearDown(() {
    TravelFind.reset();
    Get.reset();
  });

  int calls() => kit.transport.calls.where((c) => c.path == nextUpPath).length;

  Future<NextUpController> pump(WidgetTester t, List<Map<String, dynamic>> items, {Size size = const Size(392, 1400), double scale = 1.0}) async {
    putSeeker();
    kit.transport.when('GET', nextUpPath, (_) => envelope(feedJson(items)));
    final c = Get.put(NextUpController(repository: kit.repo, clock: nextUpNow, userIdOf: () => kit.user, tabs: () => (stays: true, taxi: true), box: MemoryOutingBox()));
    await pumpSocial(t, Scaffold(body: SingleChildScrollView(child: NextUpRail(controller: c))), size: size, textScale: scale, pages: _routes);
    await c.load();
    await settle(t);
    return c;
  }

  Future<void> tapPill(WidgetTester t, String id, NextUpRowKind kind) async {
    await t.tap(find.byKey(NextUpCard.pillKey(id, kind)));
    await settle(t);
  }

  // Taps, checks the screen and its args, goes back and checks the card asked again.
  Future<void> opens(WidgetTester t, Future<void> Function() tap, String route, Map<String, dynamic> args) async {
    _opened.clear();
    final before = calls();
    await tap();
    expect(_opened.last.$1, route);
    expect(_opened.last.$2, args);
    expect(calls(), before, reason: 'the reload waits for the route to return');
    Get.back<void>();
    await settle(t);
    expect(calls(), before + 1, reason: 'reload after $route returns');
  }

  testWidgets('no items: nothing at all', (t) async {
    await pump(t, []);
    expect(find.byKey(NextUpRail.railKey), findsNothing);
    expect(t.getSize(find.byType(NextUpRail)).height, 0);
    await drain(t);
  });

  testWidgets('one card: header tap opens the trip page; Review opens the requests', (t) async {
    await pump(t, [itemJson(more: {'stay': part('none'), 'taxi': part('none'), 'canRequestTaxi': true, 'joinRequests': 2})]);
    expect(find.text('Nainital with friends'), findsOneWidget);
    expect(find.text('In 15 days · Dec 12 – Dec 14'), findsOneWidget);
    expect(find.text('Stay in Nainital'), findsOneWidget);
    expect(find.text('0 of 2'), findsOneWidget);
    await opens(t, () async {
      await t.tap(find.text('Nainital with friends'));
      await settle(t);
    }, OutingRouteNames.page, {'tripId': ownerPlanId, 'openRequests': false});
    await opens(t, () => tapPill(t, ownerPlanId, NextUpRowKind.requests), OutingRouteNames.page, {'tripId': ownerPlanId, 'openRequests': true});
    await drain(t);
  });

  testWidgets('owner Find stay and Request go into the trip flows (they read the trip first)', (t) async {
    await pump(t, [itemJson(more: {'stay': part('none'), 'taxi': part('none'), 'canRequestTaxi': true})]);
    for (final kind in [NextUpRowKind.stay, NextUpRowKind.taxi]) {
      kit.transport.calls.clear();
      await tapPill(t, ownerPlanId, kind);
      expect(kit.transport.calls.map((c) => c.path), containsAllInOrder([OutingPaths.trip(ownerPlanId), nextUpPath]), reason: kind.name);
      await drain(t);
    }
  });

  testWidgets('owner waiting stay and booked taxi request', (t) async {
    await pump(t, [
      itemJson(more: {'stay': part('asked', source: 'enquiry', enquiryId: 'e1'), 'taxi': part('booked', source: 'request', request: requestId)}),
    ]);
    await opens(t, () => tapPill(t, ownerPlanId, NextUpRowKind.stay), AppRoutes.tripReplies, {'tripId': ownerPlanId, 'enquiryId': 'e1'});
    await opens(t, () => tapPill(t, ownerPlanId, NextUpRowKind.taxi), AppRoutes.tripTaxiStatus, {'tripId': ownerPlanId, 'requestId': requestId});
    await drain(t);
  });

  testWidgets('owner booked stay and old taxi enquiry open My Enquiries on that row', (t) async {
    await pump(t, [
      itemJson(more: {'stay': part('booked', source: 'enquiry', enquiryId: 'e1'), 'taxi': part('asked', source: 'enquiry', enquiryId: 'e2')}),
    ]);
    await opens(t, () => tapPill(t, ownerPlanId, NextUpRowKind.stay), AppRoutes.myEnquiries, {'enquiryId': 'e1'});
    await opens(t, () => tapPill(t, ownerPlanId, NextUpRowKind.taxi), AppRoutes.myEnquiries, {'enquiryId': 'e2'});
    await drain(t);
  });

  testWidgets('member Find opens the city lists; chat opens the trip one; no expenses before the start', (t) async {
    await pump(t, [itemJson(role: 'member')]);
    const city = {'cityName': 'Nainital', 'lat': 29.38, 'lng': 79.45};
    await opens(t, () => tapPill(t, ownerPlanId, NextUpRowKind.stay), AppRoutes.stayBrowse, city);
    await opens(t, () => tapPill(t, ownerPlanId, NextUpRowKind.taxi), AppRoutes.taxiBrowse, city);
    await opens(t, () => tapPill(t, ownerPlanId, NextUpRowKind.chat), AppRoutes.dmRoom, {'tripId': ownerPlanId});
    expect(find.byKey(NextUpCard.pillKey(ownerPlanId, NextUpRowKind.expenses)), findsNothing);
    await drain(t);
  });

  testWidgets('ended: Settle up; frozen: the money summary', (t) async {
    await pump(t, [itemJson(role: 'member', phase: 'ended', more: {'money': money('owe', name: 'Aman')})]);
    await opens(t, () => tapPill(t, ownerPlanId, NextUpRowKind.expenses), AppRoutes.tripSettle, {'tripId': ownerPlanId});
    await drain(t);
  });

  testWidgets('ended and frozen', (t) async {
    await pump(t, [itemJson(phase: 'ended', more: {'money': money('owed', frozen: true)})]);
    await opens(t, () => tapPill(t, ownerPlanId, NextUpRowKind.expenses), AppRoutes.tripMoneySummary, {'tripId': ownerPlanId});
    await drain(t);
  });

  testWidgets('running member: Expenses opens the trip expenses; no ring', (t) async {
    await pump(t, [itemJson(role: 'member', phase: 'running')]);
    expect(find.textContaining('%'), findsNothing);
    await opens(t, () => tapPill(t, ownerPlanId, NextUpRowKind.expenses), AppRoutes.tripExpenses, {'tripId': ownerPlanId});
    await drain(t);
  });

  testWidgets('former member: row and card open their share', (t) async {
    await pump(t, [itemJson(role: 'member', phase: 'ended', more: {'former': true, 'money': money('owe', name: 'Aman')})]);
    await opens(t, () => tapPill(t, ownerPlanId, NextUpRowKind.expenses), AppRoutes.tripMyShare, {'tripId': ownerPlanId});
    await opens(t, () async {
      await t.tap(find.text('Nainital with friends'));
      await settle(t);
    }, AppRoutes.tripMyShare, {'tripId': ownerPlanId});
    await drain(t);
  });

  testWidgets('two cards stacked: the second folded; the arrow only folds', (t) async {
    await pump(t, [
      itemJson(tripId: 'a', title: 'First', more: {'stay': part('none'), 'taxi': part('none')}),
      itemJson(tripId: 'b', title: 'Second', more: {'stay': part('booked'), 'taxi': part('none')}),
      itemJson(tripId: 'c', title: 'Third'),
    ]);
    final first = t.getRect(find.byKey(NextUpCard.cardKey('a')));
    final second = t.getRect(find.byKey(NextUpCard.cardKey('b')));
    expect(second.top, greaterThan(first.bottom));
    expect((second.left, second.width), (first.left, first.width));
    expect(find.byKey(NextUpCard.cardKey('c')), findsNothing);
    expect(find.byKey(NextUpCard.pillKey('b', NextUpRowKind.stay)), findsNothing);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('In 15 days · Next: Local taxi'), findsOneWidget);
    await t.tap(find.byKey(NextUpCard.foldKey('b')));
    await settle(t);
    expect(find.byKey(NextUpCard.pillKey('b', NextUpRowKind.stay)), findsOneWidget);
    await t.tap(find.byKey(NextUpCard.foldKey('a')));
    await settle(t);
    expect(find.byKey(NextUpCard.pillKey('a', NextUpRowKind.stay)), findsNothing);
    expect(_opened, isEmpty);
    await drain(t);
  });

  testWidgets('the fold arrow takes a 48 dp tap, open and folded, without opening the trip', (t) async {
    await pump(t, [itemJson(tripId: 'a'), itemJson(tripId: 'b')]);
    for (final id in ['a', 'b']) {
      final box = t.getRect(find.byKey(NextUpCard.foldKey(id)));
      expect(box.width, greaterThanOrEqualTo(48));
      expect(box.height, greaterThanOrEqualTo(48));
      final wasFolded = find.byKey(NextUpCard.pillKey(id, NextUpRowKind.stay)).evaluate().isEmpty;
      await t.tapAt(box.centerLeft + const Offset(2, 0));
      await settle(t);
      expect(find.byKey(NextUpCard.pillKey(id, NextUpRowKind.stay)).evaluate().isEmpty, !wasFolded);
    }
    expect(_opened, isEmpty);
    await drain(t);
  });

  Map<String, Map<String, dynamic>> states() => {
        'owner with a long name': itemJson(
            title: 'A very long plan name that will not fit on one line',
            more: {'stay': part('none'), 'taxi': part('none'), 'canRequestTaxi': true, 'joinRequests': 12}),
        'member': itemJson(role: 'member'),
        'big money': itemJson(role: 'member', phase: 'ended', more: {'money': money('owed', amount: 1250000, people: 11)}),
        'long driver name': itemJson(more: {'stay': part('booked', name: 'The Grand Himalayan Lake View Homestay'), 'taxi': part('offered', source: 'enquiry')}),
      };

  for (final (size, scale) in [(const Size(320, 1600), 1.0), (const Size(320, 2000), 1.3), (const Size(392, 2600), 2.0)]) {
    for (final name in ['owner with a long name', 'member', 'big money', 'long driver name']) {
      testWidgets('$name fits at ${size.width.toInt()} dp, text $scale', (t) async {
        await pump(t, [states()[name]!], size: size, scale: scale);
        expect(t.takeException(), isNull);
        await drain(t);
      });
    }

    testWidgets('two stacked cards fit at ${size.width.toInt()} dp, text $scale', (t) async {
      await pump(t, [for (final (i, s) in states().values.indexed) {...s, 'tripId': 'n$i'}], size: size, scale: scale);
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(NextUpCard.foldKey('n1')));
      await settle(t);
      expect(t.takeException(), isNull);
      await drain(t);
    });
  }
}
