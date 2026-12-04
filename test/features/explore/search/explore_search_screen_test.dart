import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/explore/explore_nav.dart';
import 'package:bakhli/features/explore/explore_route_names.dart';
import 'package:bakhli/features/explore/home/destinations_store.dart';
import 'package:bakhli/features/explore/search/explore_search_controller.dart';
import 'package:bakhli/features/explore/search/explore_search_screen.dart';
import 'package:bakhli/features/explore/search/place_search_logic.dart';
import 'package:bakhli/features/trip/widgets/auto_scroll_rail.dart';
import 'package:bakhli/features/explore/search/search_strings.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/real_phone.dart';
import 'search_test_kit.dart';

Map<String, dynamic> _x(String name) => jsonDecode(File('test/features/explore/kit/samples/$name').readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> _noPhotos(Map<String, dynamic> j) => {
      'items': [
        for (final d in (j['items'] as List)) {...(d as Map<String, dynamic>), 'imageUrl': null, 'coverUrl': null},
      ],
    };

late FakeOutingTransport t;
late DestinationsStore store;

final _pages = [probePage(ExploreRouteNames.results), probePage(ExploreRouteNames.cityPlans), probePage(ExploreRouteNames.place)];

Future<void> _pump(WidgetTester tester, {ExploreSearchController? c, Size size = phoneSize, double scale = 1}) async {
  await pumpPhone(tester, ExploreSearchScreen(controller: c, store: store), toastHost: true, pages: _pages, size: size, textScale: scale);
  await tester.pump();
}

Future<void> _drainToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
}

void main() {
  setUp(() {
    AutoScrollRail.debugDisabled = true;
    ArgsProbe.pushed.clear();
    t = FakeOutingTransport();
    t.when('GET', OutingPaths.destinations, (_) => envelope(_noPhotos(_x('destinations.json'))));
    store = DestinationsStore(repository: repoWith(t), userIdOf: () => 'user-1');
  });
  tearDown(() {
    AutoScrollRail.debugDisabled = false;
    Get.reset();
  });

  testWidgets('a place (spot) picked on the place page sets its city and opens the results with the dates', (tester) async {
    final c = ExploreSearchController()..setRange(DateTimeRange(start: DateTime(2030, 12, 11), end: DateTime(2030, 12, 26)));
    await pumpPhone(
      tester,
      ExploreSearchScreen(controller: c, store: store),
      toastHost: true,
      pages: [GetPage(name: ExploreRouteNames.place, page: () => const _SpotPop()), probePage(ExploreRouteNames.results)],
    );
    await tester.pump();
    await tester.tap(find.byKey(ExploreSearchScreen.locationKey));
    await tester.pumpAndSettle();
    expect(c.city.value?.cityKey, nainital.cityKey);
    final (name, args) = ArgsProbe.pushed.single;
    expect(name, ExploreRouteNames.results);
    expect(ExploreNav.cityOf(args)!.name, 'Nainital');
    expect(ExploreNav.fromOf(args), DateTime(2030, 12, 11));
  });

  testWidgets('the destinations rail of the search page moves by itself, Home\'s does not ask to', (tester) async {
    await _pump(tester);
    expect(find.byType(AutoScrollRail), findsOneWidget);
  });

  testWidgets('S2: title, line, Enter location, When / Any time, the destinations rail without a chevron, Search', (tester) async {
    await _pump(tester);
    expect(find.text(SearchStrings.title), findsOneWidget);
    expect(find.text(SearchStrings.sub), findsOneWidget);
    expect(find.text(SearchStrings.enterLocation), findsOneWidget);
    expect(find.text(SearchStrings.when), findsOneWidget);
    expect(find.text(SearchStrings.anyTime), findsOneWidget);
    expect(find.text(SearchStrings.popularDestinations), findsOneWidget);
    expect(find.text('See all'), findsNothing, reason: 'title only, no chevron and no See all');
    expect(find.byType(TextField), findsNothing, reason: 'no text field on this page');
    expect(find.byKey(ExploreSearchScreen.clearDatesKey), findsNothing);
    expect(t.calls.where((c) => c.path == OutingPaths.destinations).length, 1);
    expect(tester.widget<Scaffold>(find.byType(Scaffold).first).resizeToAvoidBottomInset, isFalse);
  });

  testWidgets('S6: Search with no place shows "Please select a location" and stays', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(ExploreSearchScreen.searchKey));
    await pumpToast(tester);
    expect(find.text(SearchStrings.selectLocation), findsOneWidget);
    expect(ArgsProbe.pushed, isEmpty);
    expect(find.text(SearchStrings.title), findsOneWidget);
    await _drainToast(tester);
  });

  testWidgets('S4: a place and Any time open the results without dates', (tester) async {
    final c = ExploreSearchController();
    await _pump(tester, c: c);
    c.pickCity(nainital);
    await tester.pump();
    expect(find.text('Nainital'), findsWidgets);
    await tester.tap(find.byKey(ExploreSearchScreen.searchKey));
    await tester.pumpAndSettle();
    final (name, args) = ArgsProbe.pushed.single;
    expect(name, ExploreRouteNames.results);
    expect(ExploreNav.cityOf(args)!.cityKey, nainital.cityKey);
    expect(ExploreNav.fromOf(args), isNull);
    expect(ExploreNav.toOf(args), isNull);
  });

  testWidgets('S5d: dates show on the When row, x clears back to Any time', (tester) async {
    final c = ExploreSearchController();
    await _pump(tester, c: c);
    c.setRange(DateTimeRange(start: DateTime(2030, 12, 11, 9), end: DateTime(2030, 12, 26)));
    await tester.pump();
    expect(find.text('Dec 11 – Dec 26'), findsOneWidget);
    expect(find.byKey(ExploreSearchScreen.clearDatesKey), findsOneWidget);
    await tester.tap(find.byKey(ExploreSearchScreen.clearDatesKey));
    await tester.pump();
    expect(c.range.value, isNull);
    expect(find.text(SearchStrings.anyTime), findsOneWidget);
  });

  testWidgets('place + dates open the results with the dates', (tester) async {
    final c = ExploreSearchController();
    await _pump(tester, c: c);
    c
      ..pickCity(nainital)
      ..setRange(DateTimeRange(start: DateTime(2030, 12, 11), end: DateTime(2030, 12, 26)));
    await tester.pump();
    await tester.tap(find.byKey(ExploreSearchScreen.searchKey));
    await tester.pumpAndSettle();
    final (_, args) = ArgsProbe.pushed.single;
    expect(ExploreNav.fromOf(args), DateTime(2030, 12, 11));
    expect(ExploreNav.toOf(args), DateTime(2030, 12, 26));
  });

  testWidgets('the Location row opens the place page', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(ExploreSearchScreen.locationKey));
    await tester.pumpAndSettle();
    expect(ArgsProbe.pushed.single.$1, ExploreRouteNames.place);
  });

  testWidgets('the place page pops a catalog city through the GetX named route; the Location row shows it', (tester) async {
    final c = ExploreSearchController();
    await pumpPhone(
      tester,
      ExploreSearchScreen(controller: c, store: store),
      toastHost: true,
      pages: [GetPage(name: ExploreRouteNames.place, page: () => const _PlacePop())],
    );
    await tester.pump();
    await tester.tap(find.byKey(ExploreSearchScreen.locationKey));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'an untyped push: no GetPageRoute<dynamic> cast error');
    expect(c.city.value?.cityKey, nainital.cityKey);
    expect(find.text('Nainital'), findsWidgets);
  });

  testWidgets('S7: a destination tile opens that city list with no dates (no tabs page)', (tester) async {
    await _pump(tester);
    final tile = find.byKey(const ValueKey('popular-210000001'));
    expect(tile, findsOneWidget);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    final (name, args) = ArgsProbe.pushed.single;
    expect(name, ExploreRouteNames.cityPlans);
    expect(ExploreNav.cityOf(args)!.name, 'Nainital');
    expect(ExploreNav.fromOf(args), isNull);
  });

  testWidgets('no destination with plans: the heading stays with the catalog popular cities, no plan count', (tester) async {
    Get.put<TripCityCatalog>(TripCityCatalog()..seedForTest(cities));
    t.when('GET', OutingPaths.destinations, (_) => envelope({'items': <Object>[]}));
    await _pump(tester);
    await tester.pump();
    expect(find.text(SearchStrings.popularDestinations), findsOneWidget);
    expect(find.byKey(ExploreSearchScreen.railKey), findsOneWidget);
    expect(find.textContaining('active plan'), findsNothing);
    expect(find.text('See all'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('popular-210000002')));
    await tester.pumpAndSettle();
    expect(ArgsProbe.pushed.single.$1, ExploreRouteNames.cityPlans);
  });

  for (final (size, scale) in [(const Size(320, 640), 1.3), (const Size(392, 800), 1.0), (const Size(800, 1280), 1.0)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} text $scale, with a place and dates', (tester) async {
      final c = ExploreSearchController()
        ..pickCity(nainital)
        ..setRange(DateTimeRange(start: DateTime(2030, 12, 11), end: DateTime(2030, 12, 26)));
      await _pump(tester, c: c, size: size, scale: scale);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byKey(ExploreSearchScreen.searchKey)).bottom, lessThanOrEqualTo(size.height));
    });
  }

  test('controller: Any time = no dates, dates are whole days, apply keeps the join rule unless given', () {
    final c = ExploreSearchController();
    expect(c.submit(), isFalse);
    c.setRange(DateTimeRange(start: DateTime(2030, 1, 2, 15), end: DateTime(2030, 1, 4, 1)));
    expect(c.from, DateTime(2030, 1, 2));
    expect(c.to, DateTime(2030, 1, 4));
    c.clearDates();
    expect(c.from, isNull);
    c.who.value = PlanWho.women;
    c.apply(city: const ExploreCityArg(cityKey: 1, name: 'A'));
    expect(c.who.value, PlanWho.women);
    expect(PlanWho.of('M'), PlanWho.men);
    expect(PlanWho.of(null), PlanWho.everyone);
    expect(PlanWho.everyone.wire, isNull);
  });

}

/// Stand-in place page: pops a spot of Nainital at once.
class _SpotPop extends StatefulWidget {
  const _SpotPop();

  @override
  State<_SpotPop> createState() => _SpotPopState();
}

class _SpotPopState extends State<_SpotPop> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Get.back(result: const SpotPick(city: nainital, name: 'Naini Lake')));
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// Stand-in place page: pops Nainital at once.
class _PlacePop extends StatefulWidget {
  const _PlacePop();

  @override
  State<_PlacePop> createState() => _PlacePopState();
}

class _PlacePopState extends State<_PlacePop> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Get.back(result: nainital));
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}
