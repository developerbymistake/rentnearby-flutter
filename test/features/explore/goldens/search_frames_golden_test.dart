import 'dart:convert';
import 'dart:io';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/explore_nav.dart';
import 'package:bakhli/features/explore/explore_route_names.dart';
import 'package:bakhli/features/explore/home/destinations_store.dart';
import 'package:bakhli/features/explore/search/city_plans_controller.dart';
import 'package:bakhli/features/explore/search/city_plans_screen.dart';
import 'package:bakhli/features/explore/search/explore_search_controller.dart';
import 'package:bakhli/features/explore/search/explore_search_screen.dart';
import 'package:bakhli/features/explore/search/place_search_page.dart';
import 'package:bakhli/features/explore/search/plans_results_tab.dart';
import 'package:bakhli/features/explore/search/refine_plans_sheet.dart';
import 'package:bakhli/features/explore/search/search_plan_card.dart';
import 'package:bakhli/features/explore/search/search_results_screen.dart';
import 'package:bakhli/features/explore/search/search_strings.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/page/outing_page_screen.dart';
import 'package:bakhli/features/outings/requests/join_cta.dart';
import 'package:bakhli/features/people/going/people_going_tab.dart';
import 'package:bakhli/features/people/going/refine_people_sheet.dart';
import 'package:bakhli/features/people/people_strings.dart';
import 'package:bakhli/features/people/widgets/locked_person_card.dart';
import 'package:bakhli/features/people/widgets/person_portrait_card.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/features/trip/widgets/auto_scroll_rail.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:cached_network_image/cached_network_image.dart';
// ignore: depend_on_referenced_packages
import 'package:file/local.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/keyboard_probe.dart';
import '../../../support/real_phone.dart';
import '../../outings/requests/requests_test_kit.dart' show drainToasts, forgetToasts, pumpToast;
import '../../plan_limits/plan_limits_kit.dart' show installMe;
import '../../social/shared/social_test_support.dart' show drain, initSocialTestStorage, putSeeker, settle;
import '../search/search_test_kit.dart';
import 'explore_golden_kit.dart';

// Search frames (explore_all_mock.html section A); fakes only under OutingRepository, the city catalog and /social/me.limits.

Map<String, dynamic> _x(String name) => clean(jsonDecode(File('test/features/explore/kit/samples/$name').readAsStringSync()) as Map<String, dynamic>);

const _nainital = ExploreCityArg(cityKey: 210000001, name: 'Nainital');
final _dec = DateTimeRange(start: DateTime(2026, 12, 11), end: DateTime(2026, 12, 26));

late FakeOutingTransport t;
late OutingRepository repo;

SeekerItemLimits _limits({required bool peopleSearch}) => SeekerItemLimits(
      plans: KindLimit.zero,
      events: KindLimit.zero,
      joinRequests: KindLimit.zero,
      planStateWire: peopleSearch ? 'Plus' : 'Free',
      peopleSearch: peopleSearch,
      canUpgrade: !peopleSearch,
    );

class _Opener extends StatelessWidget {
  const _Opener(this.page);

  final Widget page;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(onPressed: () => Navigator.of(context).push<TripCityModel>(MaterialPageRoute(builder: (_) => page)), child: const Text('open')),
        ),
      );
}

DestinationsStore _store() => DestinationsStore(repository: repo, clock: () => DateTime(2026, 12, 2, 10), userIdOf: () => 'user-1');

Future<void> _pumpSearch(WidgetTester tester, GoldenSize s, {ExploreSearchController? c}) async {
  await pumpPhone(
    tester,
    ExploreSearchScreen(controller: c ?? ExploreSearchController(), store: _store()),
    size: s.size,
    textScale: s.text,
    toastHost: true,
    pages: [probePage(ExploreRouteNames.results), probePage(ExploreRouteNames.cityPlans), probePage(ExploreRouteNames.place)],
  );
  await settle(tester);
}

Future<void> _pumpResults(WidgetTester tester, GoldenSize s) async {
  await pumpPhone(
    tester,
    SearchResultsScreen(city: _nainital, range: _dec, plans: CityPlansController(cityKey: _nainital.cityKey, from: _dec.start, to: _dec.end, repository: repo)),
    size: s.size,
    textScale: s.text,
    toastHost: true,
    pages: [probePage(ExploreRouteNames.place), probePage(ExploreRouteNames.cityPlans)],
  );
  await settle(tester);
}

Future<void> _openPeople(WidgetTester tester) async {
  await tester.tap(find.text(SearchStrings.people));
  await settle(tester);
}

Future<void> _openFilter(WidgetTester tester) async {
  await tester.tap(find.byKey(SearchResultsScreen.filterKey));
  await settle(tester);
}

Finder _day(int year, int month, int day) => find.descendant(of: find.byKey(TemplateCalendarGrid.monthKey(year, month)), matching: find.text('$day'));

Future<void> _tapDay(WidgetTester tester, int day) async {
  await tester.ensureVisible(_day(2026, 12, day));
  await tester.pump();
  await tester.tap(_day(2026, 12, day));
  await settle(tester);
}

Future<void> _pumpCalendar(WidgetTester tester, GoldenSize s) async {
  await pumpPhone(tester, SearchPickers.calendarPage(now: DateTime(2026, 12, 2, 10)), size: s.size, textScale: s.text);
  await settle(tester);
}

/// Answers every photo with the fixture picture.
class _PhotoCache implements BaseCacheManager {
  @override
  Stream<FileResponse> getFileStream(String url, {String? key, Map<String, String>? headers, bool withProgress = false}) => Stream.value(
        FileInfo(const LocalFileSystem().file(File('test/features/explore/goldens/fixtures/cover.png').absolute.path), FileSource.Cache, DateTime(2100), url),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);

  setUp(() {
    AutoScrollRail.debugDisabled = true;
    Get.reset();
    ArgsProbe.pushed.clear();
    t = FakeOutingTransport();
    repo = repoWith(t);
    OutingRepository.instance = repo;
    TripClock.clockUtc = () => DateTime.utc(2026, 12, 2, 6);
    putSeeker();
    t.when('GET', OutingPaths.destinations, (_) => envelope(_x('destinations.json')));
    t.when('GET', OutingPaths.feed, (_) => envelope(_x('feed_all_page.json')));
  });

  tearDown(() {
    AutoScrollRail.debugDisabled = false;
    forgetToasts();
    TripClock.resetClock();
    Get.reset();
  });

  group('S2 search page', () {
    for (final s in scrollSizes) {
      testWidgets('S2 at $s', (tester) async {
        await _pumpSearch(tester, s);
        expect(find.text(SearchStrings.title), findsOneWidget);
        expect(find.text(SearchStrings.enterLocation), findsOneWidget);
        expect(find.text(SearchStrings.anyTime), findsOneWidget);
        expect(find.text(SearchStrings.popularDestinations), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        expect(find.byKey(ExploreSearchScreen.clearDatesKey), findsNothing);
        expectNoSeeAll();
        expect(tester.widget<Scaffold>(find.byType(Scaffold).first).resizeToAvoidBottomInset, isFalse);
        await frameShot(tester, 'S2', s);
        await drain(tester);
      });
    }
  });

  group('S3 place search', () {
    for (final s in scrollSizes) {
      testWidgets('S3 and S3 with the keyboard at $s', (tester) async {
        final catalog = FakeCatalog([
          ...cities,
          for (var i = 0; i < 12; i++) TripCityModel(cityKey: 300000000 + i, name: 'Naini Village $i', stateName: 'Uttarakhand', latitude: 30, longitude: 79),
        ]);
        await pumpPhone(tester, _Opener(PlaceSearchPage(catalog: catalog, index: memoryIndex(spots: spotRows))), size: s.size, textScale: s.text);
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(PlaceSearchPage.fieldKey), 'nai');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(find.byKey(PlaceSearchPage.fieldKey)).controller!.text, 'nai', reason: 'the typed text stays in the field');
        expect(find.byKey(PlaceSearchPage.rowKey(nainital.cityKey)), findsOneWidget);
        expect(find.byKey(PlaceSearchPage.citiesKey), findsOneWidget);
        expect(find.byKey(PlaceSearchPage.rowKey(closed.cityKey)), findsNothing, reason: 'a not Ready city never shows');
        final header = tester.getRect(find.byKey(PlaceSearchPage.headerKey));
        final field = tester.getRect(find.byKey(PlaceSearchPage.fieldKey));
        await frameShot(tester, 'S3', s);
        await setKeyboardInset(tester, probeInset);
        expect(tester.getRect(find.byKey(PlaceSearchPage.headerKey)), header, reason: 'the header never moves with the keyboard');
        expect(tester.getRect(find.byKey(PlaceSearchPage.fieldKey)), field, reason: 'the field never moves with the keyboard');
        await frameShot(tester, 'S3', s, extra: 'kb');
        await setKeyboardInset(tester, 0);
        await tester.pumpAndSettle();
      });
    }
  });

  group('S3 groups, one of them empty', () {
    for (final s in scrollSizes) {
      testWidgets('S3 groups at $s', (tester) async {
        await pumpPhone(tester, _Opener(PlaceSearchPage(catalog: FakeCatalog(cities), index: memoryIndex(spots: spotRows))), size: s.size, textScale: s.text);
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        for (final (typed, frame, line) in [('lake', 'no_city', PlaceSearchPage.noCitiesKey), ('manali', 'no_place', PlaceSearchPage.noPlacesKey)]) {
          await tester.enterText(find.byKey(PlaceSearchPage.fieldKey), typed);
          await tester.pump(const Duration(milliseconds: 350));
          await tester.pumpAndSettle();
          expect(find.byKey(PlaceSearchPage.citiesKey), findsOneWidget);
          expect(find.byKey(PlaceSearchPage.placesKey), findsOneWidget);
          expect(find.byKey(line), findsOneWidget);
          // The row art is decoded before the shot, whatever ran before.
          await tester.runAsync(() async {
            for (final e in find.byType(Image).evaluate().toList()) {
              await precacheImage((e.widget as Image).image, e);
            }
          });
          await tester.pumpAndSettle();
          await frameShot(tester, 'S3', s, extra: frame);
        }
      });
    }
  });

  group('S8 a card with a photo', () {
    for (final s in scrollSizes) {
      testWidgets('S8 photo at $s', (tester) async {
        final before = CachedNetworkImageProvider.defaultCacheManager;
        CachedNetworkImageProvider.defaultCacheManager = _PhotoCache();
        addTearDown(() => CachedNetworkImageProvider.defaultCacheManager = before);
        final first = (_x('feed_all_page.json')['items'] as List).first as Map<String, dynamic>;
        t.when('GET', OutingPaths.feed, (call) => envelope({
              'items': [
                if (call.params!['around'] == null) {...first, 'coverUrl': 'https://res.cloudinary.com/demo/image/upload/c_fill,w_480,h_360/place.jpg'},
              ],
              'nextCursor': null,
            }));
        await _pumpResults(tester, s);
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
          await tester.pump(const Duration(milliseconds: 400));
        }
        expect(find.byKey(SearchPlanCard.photoKey), findsOneWidget);
        await frameShot(tester, 'S8', s, extra: 'photo');
        await drain(tester);
      });
    }
  });

  group('S4 place chosen', () {
    for (final s in scrollSizes) {
      testWidgets('S4 at $s', (tester) async {
        final c = ExploreSearchController()..pickCity(nainital);
        await _pumpSearch(tester, s, c: c);
        expect(find.text('Nainital'), findsWidgets);
        expect(find.text(SearchStrings.enterLocation), findsNothing);
        expect(find.text(SearchStrings.anyTime), findsOneWidget);
        await frameShot(tester, 'S4', s);
        await drain(tester);
      });
    }
  });

  group('S5a S5b S5c calendar', () {
    for (final s in scrollSizes) {
      testWidgets('S5a S5b S5c at $s', (tester) async {
        await _pumpCalendar(tester, s);
        expect(find.text(SearchStrings.startEnd), findsOneWidget);
        expect(find.text('Mon'), findsOneWidget, reason: 'one weekday row for every month');
        expect(find.byKey(TemplateCalendarGrid.monthKey(2026, 12)), findsOneWidget);
        expect(find.byIcon(Icons.chevron_left_rounded), findsNothing, reason: 'no month arrows in the stacked mode');
        expect(tester.widget<Tap3D>(find.byKey(RangeCalendarPage.saveKey)).onTap, isNull);
        await frameShot(tester, 'S5a', s);
        await _tapDay(tester, 11);
        expect(find.textContaining('End Date'), findsOneWidget);
        expect(tester.widget<Tap3D>(find.byKey(RangeCalendarPage.saveKey)).onTap, isNull);
        await frameShot(tester, 'S5b', s);
        await _tapDay(tester, 26);
        expect(find.textContaining('End Date'), findsNothing);
        expect(find.byKey(RangeCalendarPage.noteKey), findsNothing, reason: 'no night cap in search');
        expect(tester.widget<Tap3D>(find.byKey(RangeCalendarPage.saveKey)).onTap, isNotNull);
        await frameShot(tester, 'S5c', s);
      });
    }
  });

  group('S5d page with dates', () {
    for (final s in scrollSizes) {
      testWidgets('S5d at $s', (tester) async {
        final c = ExploreSearchController()
          ..pickCity(nainital)
          ..setRange(_dec);
        await _pumpSearch(tester, s, c: c);
        expect(find.text('Dec 11 – Dec 26'), findsOneWidget);
        expect(find.byKey(ExploreSearchScreen.clearDatesKey), findsOneWidget);
        expect(tester.getRect(find.byKey(ExploreSearchScreen.searchKey)).bottom, lessThanOrEqualTo(s.size.height));
        await frameShot(tester, 'S5d', s);
        await drain(tester);
      });
    }
  });

  group('S6 no location chosen', () {
    for (final s in scrollSizes) {
      testWidgets('S6 at $s', (tester) async {
        await _pumpSearch(tester, s);
        await tester.tap(find.byKey(ExploreSearchScreen.searchKey));
        await pumpToast(tester);
        expect(find.text(SearchStrings.selectLocation), findsOneWidget, reason: 'the toast is visible');
        expect(ArgsProbe.pushed, isEmpty);
        expect(find.text(SearchStrings.title), findsOneWidget);
        await frameShot(tester, 'S6', s);
        await drainToasts(tester);
        await drain(tester);
      });
    }
  });

  group('S7 city plans', () {
    for (final s in scrollSizes) {
      testWidgets('S7 at $s', (tester) async {
        final c = CityPlansController(cityKey: 210000002, repository: repo);
        await pumpPhone(tester, CityPlansScreen(city: const ExploreCityArg(cityKey: 210000002, name: 'Rishikesh'), controller: c), size: s.size, textScale: s.text, toastHost: true);
        await settle(tester);
        expect(find.text(SearchStrings.cityPlans('Rishikesh')), findsOneWidget);
        expect(find.byKey(CityPlansScreen.headerKey), findsOneWidget);
        expect(find.text(SearchStrings.plans), findsNothing, reason: 'no Plans | People tabs');
        expect(find.byIcon(Icons.tune_rounded), findsNothing, reason: 'no filter');
        expect(t.calls.where((x) => x.path == OutingPaths.feed && x.params!['around'] == null).first.params!['cityKey'], 210000002);
        expectNoSeeAll();
        await frameShot(tester, 'S7', s);
        await drain(tester);
      });
    }
  });

  group('S7b plan page, full', () {
    for (final s in scrollSizes) {
      testWidgets('S7b at $s', (tester) async {
        HubLink.instance = FakeHub();
        installMe(_limits(peopleSearch: false));
        final raw = pageJson('outing_page_visitor_not_open.json');
        final o = Outing.parse(raw);
        final v = OutingViewer.fromJson(Map<String, dynamic>.from(raw['viewer'] as Map));
        expect(JoinCtaRules.of(o, v), JoinCtaState.full);
        t.when('GET', OutingPaths.trip(tripId), (_) => envelope(raw));
        t.when('GET', OutingPaths.places(tripId), (_) => envelope(pageJson('outing_places.json')));
        await pumpPhone(tester, const OutingPageScreen(tripId: tripId, mapBuilder: fakeMap), size: s.size, textScale: s.text, toastHost: true);
        await settle(tester);
        await tester.scrollUntilVisible(
          find.byKey(JoinCta.buttonKey),
          200,
          scrollable: find.descendant(of: find.byKey(OutingPageScreen.scrollKey), matching: find.byType(Scrollable)).first,
        );
        await settle(tester);
        expect(find.text(OutingStrings.full), findsOneWidget);
        expect(find.text(OutingStrings.noSeatsLeft(o.kind)), findsOneWidget);
        expect(tester.widget<GradientPillButton>(find.byKey(JoinCta.buttonKey)).enabled, isFalse);
        await frameShot(tester, 'S7b', s);
        await tester.pumpWidget(const SizedBox());
        SocialLive.forgetTrip(tripId);
        await drain(tester);
      });
    }
  });

  group('S8 results: Plans', () {
    for (final s in scrollSizes) {
      testWidgets('S8 at $s', (tester) async {
        await _pumpResults(tester, s);
        expect(find.text(SearchStrings.plansFor('Nainital')), findsOneWidget);
        expect(find.text(SearchStrings.plans), findsOneWidget);
        expect(find.text(SearchStrings.people), findsOneWidget);
        expect(find.byKey(SearchResultsScreen.filterKey), findsOneWidget);
        expect(find.byKey(PlansResultsTab.cardKey((_x('feed_all_page.json')['items'] as List).first['tripId'] as String)), findsOneWidget);
        expect(t.calls.where((x) => x.path == OutingPaths.people), isEmpty, reason: 'People is built only when opened');
        expectNoSeeAll();
        await frameShot(tester, 'S8', s);
        await drain(tester);
      });
    }
  });

  for (final on in [false, true]) {
    final label = on ? 'on' : null;
    group('S9 results: People, switch ${on ? 'on' : 'off'}', () {
      for (final s in scrollSizes) {
        testWidgets('S9 ${on ? 'on' : 'off'} at $s', (tester) async {
          installMe(_limits(peopleSearch: on));
          final body = _x(on ? 'people_going_open.json' : 'people_going_free.json');
          t.when('GET', OutingPaths.people, (_) => envelope(body));
          await _pumpResults(tester, s);
          await _openPeople(tester);
          expect(find.text(PeopleStrings.goingTo('Nainital')), findsOneWidget);
          expect(find.byKey(PeopleGoingTab.gridKey), findsOneWidget);
          expect(find.byType(PersonPortraitCard), findsWidgets);
          expectNameOnlyPeopleCards(agesOf(body['items'] as List));
          if (on) {
            expect(find.byType(LockedPersonCard), findsNothing);
          } else {
            if (s == phone392) expect(find.byType(PersonPortraitCard), findsNWidgets(2), reason: '2 open cards then the locked ones');
            expect(find.byType(LockedPersonCard), findsWidgets);
            expectLockedCardsNameless();
          }
          await frameShot(tester, 'S9', s, extra: label);
          await drain(tester);
        });
      }
    });

    group('S10 Refine Search on People, switch ${on ? 'on' : 'off'}', () {
      for (final s in scrollSizes) {
        testWidgets('S10 ${on ? 'on' : 'off'} at $s', (tester) async {
          installMe(_limits(peopleSearch: on));
          t.when('GET', OutingPaths.people, (_) => envelope(_x(on ? 'people_going_open.json' : 'people_going_free.json')));
          await _pumpResults(tester, s);
          await _openPeople(tester);
          await _openFilter(tester);
          expect(find.text(PeopleStrings.refineSearch), findsOneWidget);
          expect(find.text(SearchStrings.genderPreference), findsNothing, reason: 'the People sheet, not the Plans sheet');
          expect(find.byKey(RefinePeopleSheet.locationKey), findsOneWidget);
          expect(find.byKey(RefinePeopleSheet.dateKey), findsOneWidget);
          if (on) {
            expect(find.byKey(RefinePeopleSheet.advancedKey), findsOneWidget);
            expect(find.byKey(RefinePeopleSheet.lockedKey), findsNothing);
          } else {
            expect(find.byKey(RefinePeopleSheet.lockedKey), findsOneWidget);
            expect(find.byKey(RefinePeopleSheet.advancedKey), findsNothing);
          }
          await frameShot(tester, 'S10', s, extra: label);
          await drain(tester);
        });
      }
    });
  }

  group('S11 Refine Search on Plans', () {
    for (final s in scrollSizes) {
      testWidgets('S11 at $s', (tester) async {
        await _pumpResults(tester, s);
        await _openFilter(tester);
        expect(find.text(PeopleStrings.refineSearch), findsOneWidget);
        expect(find.text(SearchStrings.genderPreference), findsOneWidget);
        expect(find.text(PeopleStrings.advancedFilters), findsNothing, reason: 'no Plus block on the Plans sheet');
        expect(tester.widget<ChoicePill>(find.byKey(RefinePlansSheet.chipKey(PlanWho.everyone))).selected, isTrue);
        expect(find.text('Dec 11 – Dec 26'), findsWidgets, reason: 'the sheet opens on the applied dates');
        await frameShot(tester, 'S11', s);
        await drain(tester);
      });
    }
  });

  group('S8 near: a card of a city around, under the city\'s own', () {
    for (final s in scrollSizes) {
      testWidgets('S8 near at $s', (tester) async {
        final first = (_x('feed_all_page.json')['items'] as List).first as Map<String, dynamic>;
        t.when('GET', OutingPaths.feed, (call) {
          final near = call.params!['around'] == true;
          return envelope({
            'items': [
              {...first, 'tripId': near ? 'near-1' : first['tripId'], 'title': near ? 'Bhimtal music night' : first['title']},
            ],
            'nextCursor': null,
          });
        });
        await _pumpResults(tester, s);
        await tester.scrollUntilVisible(find.byKey(PlansResultsTab.cardKey('near-1')), 120);
        await settle(tester);
        expect(find.text(SearchStrings.nearCity('Nainital')), findsOneWidget);
        await frameShot(tester, 'S8', s, extra: 'near');
        await drain(tester);
      });
    }
  });

  group('S9 / S10 per subscription state (switch mirrored, no golden)', () {
    for (final (state, on) in const [
      ('never', false),
      ('active', true),
      ('cancelled before the end date', true),
      ('grace', true),
      ('on hold', false),
      ('paused', false),
      ('expired', false),
      ('payment off', false),
    ]) {
      testWidgets('$state: ${on ? 'open cards + advanced filters' : 'locked cards + locked advanced block'}', (tester) async {
        installMe(_limits(peopleSearch: on));
        t.when('GET', OutingPaths.people, (_) => envelope(_x(on ? 'people_going_open.json' : 'people_going_free.json')));
        await _pumpResults(tester, phone392);
        await _openPeople(tester);
        expect(find.byType(LockedPersonCard), on ? findsNothing : findsWidgets);
        await _openFilter(tester);
        expect(find.byKey(RefinePeopleSheet.advancedKey), on ? findsOneWidget : findsNothing);
        expect(find.byKey(RefinePeopleSheet.lockedKey), on ? findsNothing : findsOneWidget);
        expect(tester.takeException(), isNull);
        await drain(tester);
      });
    }
  });
}
