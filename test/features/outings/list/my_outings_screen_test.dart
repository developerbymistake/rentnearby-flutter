import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/tone_segment_control.dart';
import 'package:bakhli/features/buddy/shared/widgets/segment_tabs.dart';
import 'package:bakhli/features/outings/controllers/my_outings_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/list/my_outing_card.dart';
import 'package:bakhli/features/outings/list/my_outings_screen.dart';
import 'package:bakhli/features/outings/list/outing_cards.dart';
import 'package:bakhli/features/outings/list/outing_format.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_nav.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/page/sections/outing_cover.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_art.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/real_phone.dart';
import '../page/outing_page_test_kit.dart';

late FakeOutingTransport t;
final log = <String>[];

Map<String, dynamic> _page(List<Map<String, dynamic>> items, {String? next}) => envelope({'items': items, 'nextCursor': next});

List<Map<String, dynamic>> get _mine => [
      cardJson('p1', title: 'Nainital trip'),
      cardJson('e1', kind: 'event', title: 'Sunday lake clean-up', when: {'mode': 'at', 'eventAt': '2030-12-07T12:30:00Z'}),
      cardJson('r1', title: 'Goa plan', when: {'mode': 'rough', 'months': 2}, visibility: 'private'),
    ];

void _serve({
  List<Map<String, dynamic>>? mine,
  List<Map<String, dynamic>> joined = const [],
  List<Map<String, dynamic>> past = const [],
  List<Map<String, dynamic>> Function()? requested,
}) {
  t.when('GET', OutingPaths.mine, (c) {
    final tab = c.params?['tab'];
    final kind = c.params?['kind'];
    final list = switch (tab) {
      'joined' => joined,
      'past' => past,
      OutingMineTab.requested => requested?.call() ?? const <Map<String, dynamic>>[],
      _ => mine ?? _mine,
    };
    return _page([for (final i in list) if (kind == null || i['kind'] == kind) i]);
  });
}

Widget _screen({MyOutingsTab? tab, OutingKind? kind}) =>
    MyOutingsScreen(initialTab: tab, initialKind: kind, controller: MyOutingsController(repository: OutingRepository.instance));

Future<void> _pump(WidgetTester tester, Widget w, {Size size = phoneSize, double scale = 1.0}) async {
  await pumpAtSize(tester, w, size, textScale: scale);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUp(() {
    log.clear();
    t = FakeOutingTransport();
    OutingRepository.instance = repoWith(t);
    stubSeams(log);
    Get.put<TripCityCatalog>(FakeCatalog());
    TripClock.clockUtc = () => DateTime.utc(2030, 12, 2, 6);
  });
  tearDown(() {
    TripClock.resetClock();
    Get.reset();
  });

  testWidgets('no kind is My Trips: plans only, tabs My Trips / Joined / Past, no All / Plans / Events chips', (tester) async {
    _serve();
    await _pump(tester, _screen());
    expect(tester.widget(find.byKey(MyOutingsScreen.tabsKey)), isA<ToneSegmentControl>(), reason: 'G8: the broad track of the Plans / Events pages');
    expect(find.byType(SegmentTabs), findsNothing, reason: 'G8: no old pill tabs');
    final track = tester.widget<ToneSegmentControl>(find.byKey(MyOutingsScreen.tabsKey));
    expect(track.selected, 0);
    expect(track.labels, [OutingStrings.tabMyTrips, OutingStrings.tabJoined, OutingStrings.tabPast]);
    expect(find.text(OutingStrings.tripsHeaderKicker), findsOneWidget);
    for (final chip in [OutingStrings.chipAll, OutingStrings.chipPlans, OutingStrings.chipEvents]) {
      expect(find.text(chip), findsNothing, reason: chip);
    }
    expect(find.text('Nainital trip'), findsOneWidget);
    expect(find.text('Sunday lake clean-up'), findsNothing, reason: 'events live on My Events');
    expect(t.calls.where((c) => c.path == OutingPaths.mine).every((c) => c.params?['kind'] == 'plan'), isTrue);
  });

  testWidgets('the route argument picks the page: an event kind opens My Events', (tester) async {
    _serve();
    await pumpPhone(tester, const SizedBox(), pages: [GetPage(name: '/my-outings', page: _screen)]);
    OutingNav.openMyOutings(kind: OutingKind.event);
    await tester.pumpAndSettle();
    expect(tester.widget<ToneSegmentControl>(find.byKey(MyOutingsScreen.tabsKey)).labels.first, OutingStrings.myEvents);
    expect(find.text('Sunday lake clean-up'), findsOneWidget);
    expect(find.text('Nainital trip'), findsNothing);
  });

  testWidgets('photo card: kind and tags on the photo, place, date text and going count', (tester) async {
    _serve(mine: [cardJson('p1', title: 'Nainital trip')]);
    await _pump(tester, _screen());
    final card = find.byKey(MyOutingsScreen.cardKey('p1'));
    expect(find.descendant(of: card, matching: find.byType(MyOutingCard)), findsOneWidget);
    expect(find.descendant(of: card, matching: find.byType(OutingCover)), findsOneWidget);
    for (final text in ['Plan', 'Public', 'Nainital trip', 'Nainital', 'In 4 days · Dec 6 – Dec 8', '3 going']) {
      expect(find.descendant(of: card, matching: find.text(text)), findsOneWidget, reason: text);
    }
  });

  testWidgets('G8: tapping a segment selects it and loads that tab', (tester) async {
    _serve(joined: [cardJson('j1', title: 'Joined trip', myState: 'member')]);
    await _pump(tester, _screen());
    await tester.tap(find.descendant(of: find.byKey(MyOutingsScreen.tabsKey), matching: find.text(OutingStrings.tabJoined)));
    await tester.pump();
    await tester.pump();
    expect(tester.widget<ToneSegmentControl>(find.byKey(MyOutingsScreen.tabsKey)).selected, 1);
    expect(find.text('Joined trip'), findsOneWidget);
    expect(find.text('Nainital trip'), findsNothing);
  });

  testWidgets('My Trips groups: "Dates set" (exact and events) and "Dates open" (rough), frame 15', (tester) async {
    _serve();
    await _pump(tester, _screen());
    expect(find.byKey(MyOutingsScreen.datesSetKey), findsOneWidget);
    expect(find.byKey(MyOutingsScreen.datesOpenKey), findsOneWidget);
    expect(find.text('Nainital trip'), findsOneWidget);
    expect(find.text('Goa plan'), findsOneWidget);
    expect(find.textContaining('In 4 days'), findsOneWidget);
    expect(find.textContaining('Within 2 months'), findsOneWidget);
  });

  testWidgets('My Events shows only events, with the place on the photo (E14)', (tester) async {
    _serve();
    await _pump(tester, _screen(kind: OutingKind.event));
    expect(find.text('Sunday lake clean-up'), findsOneWidget);
    expect(find.text('Tallital Boat Club'), findsOneWidget);
    expect(find.text('Nainital trip'), findsNothing);
    expect(t.calls.last.params?['kind'], 'event');
  });

  testWidgets('Past tab: muted cards with the Ended tag, no groups (15b)', (tester) async {
    _serve(past: [cardJson('x1', title: 'Manali weekend', status: 'completed', when: {'mode': 'exact', 'startDate': '2030-11-20', 'endDate': '2030-11-22'})]);
    await _pump(tester, _screen(tab: MyOutingsTab.past));
    expect(find.text('Manali weekend'), findsOneWidget);
    expect(find.text(OutingStrings.tagEnded), findsOneWidget);
    expect(find.byKey(MyOutingsScreen.datesSetKey), findsNothing);
  });

  void expectEmpty(WidgetTester tester, List<String> lines) {
    expect(find.byKey(MyOutingsScreen.emptyKey, skipOffstage: false), findsOneWidget);
    for (final line in lines) {
      expect(find.text(line), findsOneWidget);
    }
    expect(find.byType(OutingListCard), findsNothing);
    expect(find.byKey(MyOutingsScreen.tabsKey), findsOneWidget);
  }

  testWidgets('empty per tab and page: headings and tabs stay, Joined and Past show the art and one line', (tester) async {
    _serve(mine: const []);
    Future<void> tap(String label) async {
      await tester.tap(find.descendant(of: find.byKey(MyOutingsScreen.tabsKey), matching: find.text(label)));
      await tester.pump();
      await tester.pump();
    }

    for (final kind in [OutingKind.plan, OutingKind.event]) {
      final art = kind == OutingKind.event ? ListingArt.ferrisWheel : HubArt.travelingCouple;
      Finder emptyArt() => find.byWidgetPredicate((w) => w is Art3D && w.asset == art);
      await _pump(tester, _screen(tab: MyOutingsTab.past, kind: kind));
      expectEmpty(tester, [OutingStrings.pastEmpty(kind)]);
      expect(emptyArt(), findsOneWidget);
      await tap(OutingStrings.tabJoined);
      expectEmpty(tester, [OutingStrings.joinedEmpty(kind)]);
      expect(emptyArt(), findsOneWidget);
      await tap(kind == OutingKind.event ? OutingStrings.myEvents : OutingStrings.tabMyTrips);
      if (kind == OutingKind.event) {
        expectEmpty(tester, [OutingStrings.datesSet, OutingStrings.noDatedOnes]);
        expect(find.text(OutingStrings.datesOpen), findsNothing, reason: 'an event always has a time');
      } else {
        expectEmpty(tester, [OutingStrings.datesSet, OutingStrings.noDatedOnes, OutingStrings.datesOpen, OutingStrings.noOpenOnes]);
      }
    }
  });

  testWidgets('offline with only the warm-up snapshot of both kinds: the page paints its own kind', (tester) async {
    await OutingRepository.instance.cache.saveSnapshot('mine:mine:all', _page(_mine));
    t.when('GET', OutingPaths.mine, (_) => throw DioException(requestOptions: RequestOptions(path: OutingPaths.mine), type: DioExceptionType.connectionError));
    await _pump(tester, _screen(kind: OutingKind.event));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(find.text('Sunday lake clean-up'), findsOneWidget);
    expect(find.text('Nainital trip'), findsNothing);
    expect(find.byKey(MyOutingsScreen.offlineKey), findsOneWidget);
  });

  testWidgets('load error: StateCard error with Retry (ER1)', (tester) async {
    t.when('GET', OutingPaths.mine, (_) => throw refusal(OutingPaths.mine, 500, 'Boom'));
    await _pump(tester, _screen());
    expect(find.byKey(MyOutingsScreen.errorKey), findsOneWidget);
    expect(find.text(OutingStrings.retry), findsOneWidget);
  });

  testWidgets('snapshot first (LD2): no skeleton when the phone has the first page; offline keeps it with one line', (tester) async {
    await OutingRepository.instance.cache.saveSnapshot('mine:mine:plan', _page([_mine.first]));
    t.when('GET', OutingPaths.mine, (_) => throw DioException(requestOptions: RequestOptions(path: OutingPaths.mine), type: DioExceptionType.connectionError));
    await _pump(tester, _screen());
    expect(find.byKey(MyOutingsScreen.loadingKey), findsNothing);
    expect(find.text('Nainital trip'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(find.byKey(MyOutingsScreen.offlineKey), findsOneWidget);
  });

  testWidgets('locked owner card uses the APP-6 locked card (S7)', (tester) async {
    _serve(mine: [cardJson('l1', title: 'Locked trip', locked: true)]);
    await _pump(tester, _screen());
    expect(find.byKey(const ValueKey('stub_locked_card')), findsOneWidget);
  });

  test('keyset paging: next page appended once, no duplicates', () async {
    var n = 0;
    t.when('GET', OutingPaths.mine, (c) {
      n++;
      return c.params?['cursor'] == null ? _page([cardJson('a'), cardJson('b')], next: 'k2') : _page([cardJson('b'), cardJson('c')]);
    });
    final c = MyOutingsController(repository: OutingRepository.instance);
    await c.load(MyOutingsTab.mine, null);
    await c.loadMore(MyOutingsTab.mine, null);
    await c.loadMore(MyOutingsTab.mine, null);
    expect(c.mineAll.items.map((o) => o.tripId), ['a', 'b', 'c']);
    expect(n, 2);
  });

  test('G16: ensureMineAll loads the owned list of both kinds the map warm-up reads, once', () async {
    _serve();
    final c = MyOutingsController(repository: OutingRepository.instance);
    await c.ensureMineAll();
    await c.ensureMineAll();
    final calls = t.calls.where((x) => x.path == OutingPaths.mine).toList();
    expect(calls.length, 1);
    expect(calls.single.params?['tab'], 'mine');
    expect(calls.single.params?['kind'], isNull);
    expect(c.mineAll.items.map((o) => o.tripId), containsAll(['e1', 'r1']));
  });

  test('card text: countdown, event time and place, rough window', () {
    OutingFormat.today = () => DateTime(2030, 12, 2);
    addTearDown(() => OutingFormat.today = TripClock.today);
    expect(OutingFormat.cardLine(Outing.parse(cardJson('a'))), 'In 4 days · Dec 6 – Dec 8');
    expect(OutingFormat.cardLine(Outing.parse(cardJson('r', when: {'mode': 'rough', 'months': 2}, visibility: 'private'))), 'Within 2 months · Private');
    expect(OutingListCard.chipsOf(Outing.parse(cardJson('a'))), ['Plan', 'Public', '3 going']);
    expect(OutingListCard.lookOf(Outing.parse(cardJson('r', when: {'mode': 'rough', 'months': 2}))), OutingCardLook.plain);
  });

  group('sizes', () {
    setUp(_serve);
    testSevenSizes('My Trips (15)', _screen);
    testSevenSizes('My Events (E14)', () => _screen(kind: OutingKind.event));
    testSevenSizes('Joined empty', () => _screen(tab: MyOutingsTab.joined));
  });

  testWidgets('a card opens the page by route name', (tester) async {
    _serve();
    await pumpPhone(tester, _screen(), pages: [GetPage(name: '/outing', page: () => Text('page ${OutingNav.tripIdOf()}'))]);
    await tester.pump();
    await tester.scrollUntilVisible(find.text('Goa plan'), 120, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Goa plan'));
    await tester.pumpAndSettle();
    expect(find.text('page r1'), findsOneWidget);
  });

  testWidgets('Joined: every open request (10 Waiting) sits above the joined outings with Request pending, opens its page, '
      'and leaves the list once cancelled there (V-SUB-08)', (tester) async {
    var waiting = [for (var i = 0; i < 10; i++) cardJson('q$i', title: 'Request $i', myState: 'requested')];
    _serve(joined: [cardJson('j1', title: 'Joined trip', myState: 'member')], requested: () => waiting);
    await pumpPhone(tester, _screen(tab: MyOutingsTab.joined), pages: [GetPage(name: '/outing', page: () => Text('page ${OutingNav.tripIdOf()}'))]);
    await tester.pump();
    expect(t.calls.where((c) => c.params?['tab'] == OutingMineTab.requested), isNotEmpty);
    final list = find.byType(Scrollable).first;
    for (var i = 0; i < 10; i++) {
      final card = find.byKey(MyOutingsScreen.cardKey('q$i'));
      await tester.scrollUntilVisible(card, 120, scrollable: list);
      expect(find.descendant(of: card, matching: find.text(OutingStrings.requestPending)), findsOneWidget, reason: 'q$i');
    }
    await tester.scrollUntilVisible(find.byKey(MyOutingsScreen.cardKey('j1')), 120, scrollable: list);
    expect(tester.getTopLeft(find.byKey(MyOutingsScreen.cardKey('q9'))).dy, lessThan(tester.getTopLeft(find.byKey(MyOutingsScreen.cardKey('j1'))).dy));
    expect(find.descendant(of: find.byKey(MyOutingsScreen.cardKey('j1')), matching: find.text(OutingStrings.requestPending)), findsNothing);

    await tester.tap(find.text('Request 9'));
    await tester.pumpAndSettle();
    expect(find.text('page q9'), findsOneWidget);
    waiting = waiting.sublist(0, 9);
    OutingRepository.instance.cache.evictWhere((k) => k.contains(OutingPaths.mine));
    Navigator.of(tester.element(find.text('page q9'))).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(MyOutingsScreen.cardKey('q9')), findsNothing);
    expect(find.byKey(MyOutingsScreen.cardKey('j1')), findsOneWidget);
  });

  test('Joined paging: open requests page first, then the joined outings', () async {
    t.when('GET', OutingPaths.mine, (c) {
      final requested = c.params?['tab'] == OutingMineTab.requested;
      if (requested) return c.params?['cursor'] == null ? _page([cardJson('q1', myState: 'requested')], next: 'r2') : _page([cardJson('q2', myState: 'requested')]);
      return c.params?['cursor'] == null ? _page([cardJson('j1', myState: 'member')], next: 'j2') : _page([cardJson('j2', myState: 'member')]);
    });
    final c = MyOutingsController(repository: OutingRepository.instance);
    await c.load(MyOutingsTab.joined, null);
    await c.loadMore(MyOutingsTab.joined, null);
    expect(c.requested(null).items.map((o) => o.tripId), ['q1', 'q2']);
    expect(c.list(MyOutingsTab.joined, null).items.map((o) => o.tripId), ['j1']);
    await c.loadMore(MyOutingsTab.joined, null);
    expect(c.list(MyOutingsTab.joined, null).items.map((o) => o.tripId), ['j1', 'j2']);
  });

  group('goldens', () {
    for (final (frame, tab, kind) in [('15', MyOutingsTab.mine, null), ('E14', MyOutingsTab.mine, OutingKind.event), ('15b', MyOutingsTab.past, null), ('X4', MyOutingsTab.past, null)]) {
      testWidgets(frame, (tester) async {
        _serve(past: frame == '15b'
            ? [cardJson('x1', title: 'Manali weekend', status: 'completed', when: {'mode': 'exact', 'startDate': '2030-11-20', 'endDate': '2030-11-22'})]
            : const []);
        await _pump(tester, _screen(tab: tab, kind: kind), size: const Size(392, 780));
        await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/$frame.png'));
      });
    }
  });
}
