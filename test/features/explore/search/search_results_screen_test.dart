import 'dart:async';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/explore_nav.dart';
import 'package:bakhli/features/explore/explore_route_names.dart';
import 'package:bakhli/features/explore/search/city_plans_controller.dart';
import 'package:bakhli/features/explore/search/explore_search_controller.dart';
import 'package:bakhli/features/explore/search/plans_results_tab.dart';
import 'package:bakhli/features/explore/search/refine_plans_sheet.dart';
import 'package:bakhli/features/explore/search/search_results_screen.dart';
import 'package:bakhli/features/explore/search/search_strings.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/people/going/people_going_controller.dart';
import 'package:bakhli/features/people/going/refine_people_sheet.dart';
import 'package:bakhli/features/people/people_strings.dart';
import 'package:bakhli/services/screen_guard.dart';
import 'package:bakhli/services/system_settings_channel.dart';
import 'package:bakhli/services/top_route_observer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/real_phone.dart';
import 'search_test_kit.dart';

Map<String, dynamic> page(List<String> ids) => envelope({
      'items': [for (final id in ids) cardJson(id, title: 'Plan $id', myState: 'none')],
      'nextCursor': null,
    });

late FakeOutingTransport t;
late OutingRepository repo;
final peopleSeen = <String>[];

const _nainital = ExploreCityArg(cityKey: 210000001, name: 'Nainital');
final _dec = DateTimeRange(start: DateTime(2030, 12, 11), end: DateTime(2030, 12, 26));

Widget _peopleStub(ExploreCityArg city, DateTimeRange? range, Object filters) {
  peopleSeen.add('${city.cityKey} ${range?.start.day}-${range?.end.day}');
  return Center(child: Text('people ${city.name} ${range == null ? 'any' : '${range.start.day}-${range.end.day}'}'));
}

Future<void> _pump(WidgetTester tester, {DateTimeRange? range, Size size = phoneSize, double scale = 1}) async {
  final plans = CityPlansController(cityKey: _nainital.cityKey, from: range?.start, to: range?.end, repository: repo);
  await pumpPhone(
    tester,
    SearchResultsScreen(city: _nainital, range: range, plans: plans, peopleTab: _peopleStub),
    pages: [GetPage(name: ExploreRouteNames.place, page: () => const _PlacePop())],
    size: size,
    textScale: scale,
  );
  await tester.pump();
}

/// The screen as a named route under the real observer and guard; returns the `setSecure` values sent.
Future<List<bool>> _pumpGuarded(WidgetTester tester) async {
  final flags = <bool>[];
  const channel = MethodChannel(SystemSettingsChannel.channelName);
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'setSecure') flags.add((call.arguments as Map)['on'] as bool);
    return true;
  });
  TopRouteObserver.debugReset();
  ScreenGuard.instance = ScreenGuard()..start();
  addTearDown(() {
    ScreenGuard.instance.dispose();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });
  await loadRealFonts();
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = phoneSize * 3;
  addTearDown(tester.view.reset);
  final plans = CityPlansController(cityKey: _nainital.cityKey, repository: repo);
  await tester.pumpWidget(GetMaterialApp(
    navigatorObservers: [TopRouteObserver()],
    initialRoute: AppRoutes.main,
    getPages: [
      GetPage(name: AppRoutes.main, page: () => const Scaffold()),
      GetPage(name: ExploreRouteNames.results, page: () => SearchResultsScreen(city: _nainital, plans: plans, peopleTab: _peopleStub)),
      GetPage(name: ExploreRouteNames.place, page: () => const Scaffold(body: Text('place page'))),
      GetPage(name: AppRoutes.traveller, page: () => const Scaffold()),
      GetPage(name: '/outing', page: () => const Scaffold()),
    ],
  ));
  await tester.pump();
  unawaited(Get.toNamed<dynamic>(ExploreRouteNames.results));
  await tester.pumpAndSettle();
  return flags;
}

Future<void> _step(WidgetTester tester, Object? Function() action) async {
  action();
  await tester.pumpAndSettle();
}

Future<void> _tapAndSettle(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Stand-in place page: pops Rishikesh at once.
class _PlacePop extends StatefulWidget {
  const _PlacePop();

  @override
  State<_PlacePop> createState() => _PlacePopState();
}

class _PlacePopState extends State<_PlacePop> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Get.back(result: rishikesh));
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// The last call of the city's own list (not "Near `<City>`").
Map<String, dynamic>? _cityParams() => t.calls.lastWhere((c) => c.params?['around'] == null).params;

void main() {
  setUp(() {
    peopleSeen.clear();
    t = FakeOutingTransport();
    repo = repoWith(t);
    t.when('GET', OutingPaths.feed, (_) => page(['a']));
  });
  tearDown(Get.reset);

  testWidgets('S8: "Plans for Nainital", Plans | People, the filter icon, plan cards', (tester) async {
    await _pump(tester, range: _dec);
    expect(find.text(SearchStrings.plansFor('Nainital')), findsOneWidget);
    expect(find.text(SearchStrings.plans), findsOneWidget);
    expect(find.text(SearchStrings.people), findsOneWidget);
    expect(find.byKey(SearchResultsScreen.filterKey), findsOneWidget);
    expect(find.byKey(PlansResultsTab.cardKey('a')), findsOneWidget);
    expect(_cityParams(), {'kind': 'all', 'cityKey': 210000001, 'limit': 20, 'from': '2030-12-11', 'to': '2030-12-26'});
    expect(t.calls.length, 2, reason: 'the short city list, then Near');
    expect(t.calls.last.params!['around'], true);
    expect(peopleSeen, isEmpty, reason: 'the People tab is built only when opened');
  });

  testWidgets('the tabs keep the place and the dates; the title follows the tab', (tester) async {
    await _pump(tester, range: _dec);
    final asked = t.calls.length;
    await tester.tap(find.text(SearchStrings.people));
    await tester.pump();
    expect(find.text(PeopleStrings.goingTo('Nainital')), findsOneWidget);
    expect(find.text('people Nainital 11-26'), findsOneWidget);
    await tester.tap(find.text(SearchStrings.plans));
    await tester.pump();
    expect(find.text(SearchStrings.plansFor('Nainital')), findsOneWidget);
    expect(find.byKey(PlansResultsTab.cardKey('a')), findsOneWidget);
    expect(t.calls.length, asked, reason: 'switching tabs does not reload the plans');
  });

  testWidgets('S11: the Plans filter opens Refine Search; Women only maps to who=F; dates kept', (tester) async {
    await _pump(tester, range: _dec);
    await tester.tap(find.byKey(SearchResultsScreen.filterKey));
    await tester.pumpAndSettle();
    expect(find.text(PeopleStrings.refineSearch), findsOneWidget);
    expect(find.text(SearchStrings.genderPreference), findsOneWidget);
    expect(find.text(PeopleStrings.advancedFilters), findsNothing, reason: 'no Plus block on the Plans sheet');
    final everyone = tester.widget<ChoicePill>(find.byKey(RefinePlansSheet.chipKey(PlanWho.everyone)));
    expect(everyone.selected, isTrue, reason: 'Everyone is preselected');
    await tester.tap(find.byKey(RefinePlansSheet.chipKey(PlanWho.women)));
    await tester.pump();
    await tester.tap(find.byKey(RefinePlansSheet.applyKey));
    await tester.pumpAndSettle();
    expect(_cityParams(), {'kind': 'all', 'cityKey': 210000001, 'who': 'F', 'limit': 20, 'from': '2030-12-11', 'to': '2030-12-26'});
  });

  testWidgets('S11: Men only maps to who=M; Reset brings Everyone and Any time back', (tester) async {
    await _pump(tester, range: _dec);
    await tester.tap(find.byKey(SearchResultsScreen.filterKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(RefinePlansSheet.chipKey(PlanWho.men)));
    await tester.pump();
    await tester.tap(find.byKey(RefinePlansSheet.applyKey));
    await tester.pumpAndSettle();
    expect(t.calls.last.params!['who'], 'M');
    await tester.tap(find.byKey(SearchResultsScreen.filterKey));
    await tester.pumpAndSettle();
    expect(tester.widget<ChoicePill>(find.byKey(RefinePlansSheet.chipKey(PlanWho.men))).selected, isTrue, reason: 'the sheet opens on the applied rule');
    await tester.tap(find.byKey(RefinePlansSheet.resetKey));
    await tester.pump();
    expect(tester.widget<ChoicePill>(find.byKey(RefinePlansSheet.chipKey(PlanWho.everyone))).selected, isTrue);
    expect(find.text(SearchStrings.anyTime), findsOneWidget);
    await tester.tap(find.byKey(RefinePlansSheet.applyKey));
    await tester.pumpAndSettle();
    expect(_cityParams(), {'kind': 'all', 'cityKey': 210000001, 'limit': 20});
  });

  testWidgets('the Date x in the sheet clears to Any time; Apply reaches the People tab too', (tester) async {
    await _pump(tester, range: _dec);
    await tester.tap(find.text(SearchStrings.people));
    await tester.pump();
    await tester.tap(find.text(SearchStrings.plans));
    await tester.pump();
    await tester.tap(find.byKey(SearchResultsScreen.filterKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(RefinePlansSheet.clearDatesKey));
    await tester.pump();
    await tester.tap(find.byKey(RefinePlansSheet.applyKey));
    await tester.pumpAndSettle();
    expect(t.calls.last.params!.containsKey('from'), isFalse);
    await tester.tap(find.text(SearchStrings.people));
    await tester.pump();
    expect(find.text('people Nainital any'), findsOneWidget);
  });

  testWidgets('a new place from the sheet updates the title and both tabs', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(SearchResultsScreen.filterKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(RefinePlansSheet.locationKey));
    await tester.pumpAndSettle();
    expect(find.text('Rishikesh'), findsOneWidget, reason: 'the sheet shows the picked place');
    await tester.tap(find.byKey(RefinePlansSheet.applyKey));
    await tester.pumpAndSettle();
    expect(find.text(SearchStrings.plansFor('Rishikesh')), findsOneWidget);
    expect(t.calls.last.params!['cityKey'], rishikesh.cityKey);
    await tester.tap(find.text(SearchStrings.people));
    await tester.pump();
    expect(find.text('people Rishikesh any'), findsOneWidget);
  });

  testWidgets('S10: on People the filter opens the People sheet; its place and dates reach the Plans tab', (tester) async {
    await _pump(tester, range: _dec);
    await tester.tap(find.text(SearchStrings.people));
    await tester.pump();
    await tester.tap(find.byKey(SearchResultsScreen.filterKey));
    await tester.pumpAndSettle();
    expect(find.text(PeopleStrings.advancedFilters), findsOneWidget);
    expect(find.text(SearchStrings.genderPreference), findsNothing);
    await tester.tap(find.byKey(RefinePeopleSheet.clearDatesKey));
    await tester.pump();
    await tester.tap(find.byKey(RefinePeopleSheet.applyKey));
    await tester.pumpAndSettle();
    expect(find.text('people Nainital any'), findsOneWidget);
    expect(t.calls.last.params!.containsKey('from'), isFalse, reason: 'the Plans tab got the same dates');
  });

  testWidgets('empty result: one card under the header and tabs (dates / any time)', (tester) async {
    t.when('GET', OutingPaths.feed, (_) => page([]));
    await _pump(tester, range: _dec);
    expect(find.byKey(PlansResultsTab.emptyKey), findsOneWidget);
    expect(find.byKey(PlansResultsTab.errorKey), findsNothing);
    expect(find.text(SearchStrings.noPlans), findsOneWidget);
    expect(find.byKey(SearchResultsScreen.filterKey), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _pump(tester);
    expect(find.text(SearchStrings.noPlans), findsOneWidget);
  });

  testWidgets('People tab with no result: one card under the header and tabs', (tester) async {
    t.when('GET', OutingPaths.people, (_) => envelope({'items': <Object>[], 'lockedCount': 0}));
    final plans = CityPlansController(cityKey: _nainital.cityKey, repository: repo);
    final going = PeopleGoingController(repository: repo, switchOn: () => false);
    await pumpPhone(tester, SearchResultsScreen(city: _nainital, plans: plans, going: going));
    await tester.pump();
    expect(find.byKey(SearchResultsScreen.peopleEmptyKey), findsNothing);
    await tester.tap(find.text(SearchStrings.people));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(SearchResultsScreen.peopleEmptyKey), findsOneWidget);
    expect(find.text(SearchStrings.noPeople), findsOneWidget);
    expect(find.text(PeopleStrings.noneFound), findsNothing, reason: 'one empty line, never two on top of each other');
    expect(find.byKey(SearchResultsScreen.filterKey), findsOneWidget);
  });

  for (final (size, scale) in [(const Size(320, 640), 1.3), (const Size(392, 800), 1.0), (const Size(800, 1280), 1.0)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} text $scale (header, tabs, filter)', (tester) async {
      await _pump(tester, range: _dec, size: size, scale: scale);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(SearchResultsScreen.filterKey));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('19-b: only the People tab blocks screenshots; the kept-alive tab releases it', (tester) async {
    final flags = await _pumpGuarded(tester);
    expect(flags, isEmpty, reason: 'the Plans tab is open');
    await _tapAndSettle(tester, find.text(SearchStrings.people));
    expect(flags, [true]);
    await _tapAndSettle(tester, find.text(SearchStrings.plans));
    expect(flags, [true, false]);
    expect(find.text('people Nainital any', skipOffstage: false), findsOneWidget, reason: 'still mounted behind Plans');
    await _tapAndSettle(tester, find.text(SearchStrings.people));
    expect(flags, [true, false, true]);
    await _step(tester, () => Get.key.currentState!.pop());
    expect(flags, [true, false, true, false]);
  });

  testWidgets('19-d: on the People tab the filter sheet keeps it on, other pages turn it off until back', (tester) async {
    final flags = await _pumpGuarded(tester);
    await _tapAndSettle(tester, find.text(SearchStrings.people));
    await _tapAndSettle(tester, find.byKey(SearchResultsScreen.filterKey));
    expect(find.byKey(RefinePeopleSheet.applyKey), findsOneWidget);
    expect(flags, [true]);

    await _tapAndSettle(tester, find.byKey(RefinePeopleSheet.dateKey));
    expect(flags, [true, false], reason: 'the date calendar is a full page');
    await _step(tester, () => Get.key.currentState!.pop());
    expect(flags, [true, false, true]);
    await _step(tester, () => Get.key.currentState!.pop());

    await _step(tester, () => Get.toNamed<dynamic>(AppRoutes.traveller));
    expect(flags, [true, false, true], reason: 'a profile is protected too');
    await _step(tester, () => Get.key.currentState!.pop());
    await _step(tester, () => Get.toNamed<dynamic>('/outing'));
    expect(flags, [true, false, true, false], reason: 'a push tap opens the trip page over People');
    await _step(tester, () => Get.key.currentState!.pop());
    expect(flags, [true, false, true, false, true]);
  });
}
