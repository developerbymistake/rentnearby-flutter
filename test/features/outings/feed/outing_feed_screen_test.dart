import 'package:bakhli/features/outings/controllers/outing_feed_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/feed/feed_card.dart';
import 'package:bakhli/features/outings/feed/feed_row.dart';
import 'package:bakhli/features/outings/feed/outing_feed_screen.dart';
import 'package:bakhli/features/outings/feed/travel_mode_city_sheet.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_places.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_art.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/keyboard_probe.dart';
import '../../../support/real_phone.dart';
import '../page/outing_page_test_kit.dart';

late FakeOutingTransport t;
final log = <String>[];

int cityPuts = 0;

class _MeApi extends SocialMeApi {
  const _MeApi();

  @override
  Future<BuddyResult<EventCityResult>> setEventCity(GeoPoint point) async {
    cityPuts++;
    return const BuddyOk(EventCityResult(eventCity: EventCityRef(key: 210000001, name: 'Nainital'), available: true, withinGuard: true));
  }
}

/// Feed with an event city stored ([city]) and the Plus travel mode on or off.
class _Feed extends OutingFeedController {
  _Feed({FeedChip initial = FeedChip.all, this.city, this.plus = false})
      : super(repository: OutingRepository.instance, meApi: const _MeApi(), initial: initial);

  final EventCityRef? city;
  final bool plus;

  @override
  EventCityRef? get homeCity => city;

  @override
  bool get travelModeOn => plus;
}

List<Map<String, dynamic>> _items(String kind, int n, {int from = 0}) =>
    [for (var i = from; i < from + n; i++) cardJson('$kind$i', kind: kind, title: '$kind title $i', myState: 'none', when: kind == 'event' ? {'mode': 'at', 'eventAt': '2030-12-07T12:30:00Z'} : null)];

void _serve({int plans = 2, int events = 1, bool locationRequired = false, int pages = 1}) {
  t.when('GET', OutingPaths.feed, (c) {
    final kind = c.params?['kind'];
    if (kind == 'event' && locationRequired) throw refusal(OutingPaths.feed, 409, 'LocationRequired');
    final n = kind == 'event' ? events : plans;
    final cursor = c.params?['cursor'];
    final page = cursor == null ? 0 : int.parse(cursor as String);
    return envelope({'items': _items(kind as String, n, from: page * n), 'nextCursor': page + 1 < pages ? '${page + 1}' : null});
  });
}

Widget _screen(OutingFeedController c) {
  if (!Get.isRegistered<TripCityCatalog>()) Get.put<TripCityCatalog>(FakeCatalog(), permanent: true);
  return OutingFeedScreen(controller: c, point: const GeoPoint(latitude: 29.38, longitude: 79.45));
}

void main() {
  setUp(() {
    log.clear();
    t = FakeOutingTransport();
    OutingRepository.instance = repoWith(t);
    stubSeams(log);
  });
  tearDown(Get.reset);

  testWidgets('F1: header, chips All / Plans / Events without a city line; All = city events first, then plans', (tester) async {
    _serve();
    await pumpPhone(tester, _screen(_Feed(city: const EventCityRef(key: 210000001, name: 'Nainital'))));
    await tester.pump();
    expect(find.text(OutingStrings.feedTitle), findsOneWidget);
    expect(find.text(OutingStrings.feedSubtitle), findsOneWidget);
    expect(find.text(OutingStrings.chipAll), findsOneWidget);
    expect(find.byKey(OutingFeedScreen.cityLineKey), findsNothing);
    expect(find.descendant(of: find.byKey(OutingFeedScreen.chipsKey), matching: find.byType(Art3D)), findsNothing, reason: 'filter chips are text only');
    expect(find.byType(FeedRow), findsWidgets);
    expect(find.byType(FeedCard), findsNothing);
    expect(find.text(OutingStrings.going(3)), findsWidgets);
    expect(find.textContaining('⌄'), findsNothing, reason: 'no glyph outside Poppins');
    final ev = tester.getRect(find.byKey(OutingFeedScreen.cardKey('event0')));
    final pl = tester.getRect(find.byKey(OutingFeedScreen.cardKey('plan0')));
    expect(ev.top, lessThan(pl.top));
    final eventCall = t.calls.firstWhere((c) => c.params?['kind'] == 'event');
    expect(eventCall.params?['cityKey'], 210000001);
    expect(t.calls.firstWhere((c) => c.params?['kind'] == 'plan').params?['cityKey'], isNull);
  });

  testWidgets('Plans chip: no city line, no events request after the switch', (tester) async {
    _serve();
    await pumpPhone(tester, _screen(_Feed(initial: FeedChip.plans)));
    await tester.pump();
    expect(find.byKey(OutingFeedScreen.cityLineKey), findsNothing);
    expect(t.calls.where((c) => c.params?['kind'] == 'event'), isEmpty);
  });

  testWidgets('T1 free user: own city events, the locked other-cities card and one Plus banner -> PlusGate', (tester) async {
    _serve();
    await pumpPhone(tester, _screen(_Feed(initial: FeedChip.events, city: const EventCityRef(key: 210000001, name: 'Nainital'))));
    await tester.pump();
    expect(find.textContaining('${OutingStrings.eventsIn}Nainital'), findsOneWidget);
    expect(find.text(OutingStrings.changeCity), findsOneWidget);
    expect(find.text(OutingStrings.otherCities), findsOneWidget);
    expect(find.byKey(OutingFeedScreen.lockedKey), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(OutingFeedScreen.plusBannerKey), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(OutingFeedScreen.plusBannerKey));
    await tester.pump();
    expect(log, contains('plus travelMode'));
    await tester.scrollUntilVisible(find.byKey(OutingFeedScreen.cityLineKey), -200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(OutingFeedScreen.cityLineKey));
    await tester.pump();
    expect(log.where((l) => l == 'plus travelMode').length, 2);
  });

  testWidgets('Plus user: the city line opens P12 and a picked city reloads events for that city only', (tester) async {
    _serve();
    Get.put<TripCityCatalog>(FakeCatalog([TripCityModel.fromJson({'cityKey': 5, 'name': 'Goa', 'stateName': 'Goa', 'latitude': 15.5, 'longitude': 73.8, 'status': 'Ready', 'spotCount': 3})]), permanent: true);
    final c = _Feed(initial: FeedChip.events, city: const EventCityRef(key: 210000001, name: 'Nainital'), plus: true);
    await pumpPhone(tester, _screen(c));
    await tester.pump();
    expect(find.byKey(OutingFeedScreen.lockedKey), findsNothing);
    await tester.tap(find.byKey(OutingFeedScreen.cityLineKey));
    await tester.pumpAndSettle();
    expect(find.text(OutingStrings.eventsAnyCity), findsOneWidget);
    await tester.tap(find.byKey(TravelModeCitySheet.rowKey(5)));
    await tester.pumpAndSettle();
    expect(t.calls.last.params?['cityKey'], 5);
    expect(c.travelCity.value?.name, 'Goa');
  });

  testWidgets('no stored event city (LocationRequired): the E1 copy', (tester) async {
    _serve(locationRequired: true);
    await pumpPhone(tester, _screen(_Feed(initial: FeedChip.events, city: const EventCityRef(key: 1, name: 'X'))));
    await tester.pump();
    expect(find.byKey(OutingFeedScreen.locationKey), findsOneWidget);
    expect(find.text(OutingStrings.locationForEvents), findsOneWidget);
  });

  testWidgets('empty feed: buddies art and the empty text under the chips', (tester) async {
    _serve(plans: 0);
    await pumpPhone(tester, _screen(_Feed(initial: FeedChip.plans)));
    await tester.pump();
    expect(find.text(OutingStrings.feedTitle), findsOneWidget);
    expect(find.byKey(OutingFeedScreen.chipsKey), findsOneWidget);
    expect(find.byKey(OutingFeedScreen.emptyKey), findsOneWidget);
    expect(find.text(OutingStrings.feedEmpty(OutingKind.plan)), findsOneWidget);
    expect(find.byType(FeedRow), findsNothing);
    expect(find.byWidgetPredicate((w) => w is Art3D && w.asset == HubArt.buddies), findsOneWidget);
    expect(find.byType(StateCard), findsNothing);
    for (final k in [OutingFeedScreen.loadingKey, OutingFeedScreen.errorKey, OutingFeedScreen.locationKey]) {
      expect(find.byKey(k), findsNothing);
    }
  });

  testWidgets('load error: StateCard error with Retry (ER1)', (tester) async {
    t.when('GET', OutingPaths.feed, (_) => throw refusal(OutingPaths.feed, 500, 'Boom'));
    await pumpPhone(tester, _screen(_Feed(initial: FeedChip.plans)));
    await tester.pump();
    expect(find.byKey(OutingFeedScreen.errorKey), findsOneWidget);
  });

  testWidgets('200 items in the feed build fewer than 25 rows (lazy list)', (tester) async {
    _serve(plans: 200);
    await pumpPhone(tester, _screen(_Feed(initial: FeedChip.plans)));
    await tester.pump();
    expect(find.byType(FeedRow, skipOffstage: false).evaluate().length, lessThan(25));
  });

  testWidgets('paging: the next page comes near the end, once', (tester) async {
    _serve(plans: 10, pages: 3);
    final c = _Feed(initial: FeedChip.plans);
    await pumpPhone(tester, _screen(c));
    await tester.pump();
    await c.loadMore();
    await c.loadMore();
    await c.loadMore();
    expect(c.plans.items.length, 30);
    expect(c.hasMore, isFalse);
  });

  test('the GPS city is sent once per feed open and stored on the profile', () async {
    _serve();
    cityPuts = 0;
    final c = _Feed(city: null);
    await c.rememberCity(const GeoPoint(latitude: 1, longitude: 2));
    await c.rememberCity(const GeoPoint(latitude: 1, longitude: 2));
    expect(cityPuts, 1);
  });

  testWidgets('P12 search field keeps the sheet height and the list above the keyboard (KB1)', (tester) async {
    Get.put<TripCityCatalog>(FakeCatalog([TripCityModel.fromJson({'cityKey': 5, 'name': 'Goa', 'stateName': 'Goa', 'latitude': 15.5, 'longitude': 73.8, 'status': 'Ready', 'spotCount': 3})]), permanent: true);
    await pumpPhone(tester, Builder(builder: (context) => Scaffold(body: Center(child: TextButton(onPressed: () => TravelModeCitySheet.show(context, homeCity: 'Nainital'), child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.descendant(of: find.byKey(TravelModeCitySheet.searchKey), matching: find.byType(EditableText)));
    await probeKeyboard(tester, cta: find.byKey(TravelModeCitySheet.searchKey), sheet: find.byType(Sheet3D));
  });

  group('sizes', () {
    setUp(_serve);
    testSevenSizes('feed (F1)', () => _screen(_Feed(city: const EventCityRef(key: 210000001, name: 'Nainital'))));
    testSevenSizes('events free (T1)', () => _screen(_Feed(initial: FeedChip.events, city: const EventCityRef(key: 210000001, name: 'Nainital'))), scales: const [1.3]);
  });

  testWidgets('golden P12', (tester) async {
    Get.put<TripCityCatalog>(FakeCatalog([
      for (final (k, n, st) in [(5, 'Goa', 'Goa'), (6, 'Jaipur', 'Rajasthan'), (7, 'Manali', 'Himachal Pradesh')])
        TripCityModel.fromJson({'cityKey': k, 'name': n, 'stateName': st, 'latitude': 1.0, 'longitude': 2.0}),
    ]), permanent: true);
    await pumpAtSize(tester, Builder(builder: (context) => Scaffold(body: Center(child: TextButton(onPressed: () => TravelModeCitySheet.show(context, homeCity: 'Nainital'), child: const Text('open'))))), const Size(392, 780));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/P12.png'));
  });

  group('goldens', () {
    for (final (frame, chip) in [('F1', FeedChip.all), ('T1', FeedChip.events)]) {
      testWidgets(frame, (tester) async {
        _serve();
        await pumpAtSize(tester, _screen(_Feed(initial: chip, city: const EventCityRef(key: 210000001, name: 'Nainital'))), const Size(392, 780));
        await tester.pump();
        await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/$frame.png'));
      });
    }
  });
}
