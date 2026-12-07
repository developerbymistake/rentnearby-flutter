import 'package:bakhli/features/outings/controllers/outing_feed_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/feed/feed_card.dart';
import 'package:bakhli/features/outings/feed/outing_feed_screen.dart';
import 'package:bakhli/features/outings/feed/travel_mode_city_sheet.dart';
import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/outings/list/my_outing_card.dart';
import 'package:bakhli/features/outings/outing_look.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_places.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_art.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/tone_segment_control.dart';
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

const _nainital = EventCityRef(key: 210000001, name: 'Nainital');
const _district = DistrictRef(id: 'd1', name: 'Nainital');

class _StoredMeApi extends SocialMeApi {
  const _StoredMeApi();

  @override
  Future<BuddyResult<SocialMe>> me() async => const BuddyOk(SocialMe(eventCity: _nainital, eventDistrict: _district));

  @override
  Future<BuddyResult<EventCityResult>> setEventCity(GeoPoint point) async =>
      const BuddyOk(EventCityResult(eventCity: _nainital, available: true, withinGuard: true, district: DistrictRef(id: 'd2', name: 'Almora'), inDistrict: true));
}

/// The stored district d1, but the point now lies in no district.
class _NoDistrictMeApi extends _StoredMeApi {
  const _NoDistrictMeApi();

  @override
  Future<BuddyResult<EventCityResult>> setEventCity(GeoPoint point) async =>
      const BuddyOk(EventCityResult(eventCity: _nainital, available: true, withinGuard: true));
}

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
  _Feed({FeedChip initial = FeedChip.all, this.city, this.plus = false, this.ownDistrict})
      : super(repository: OutingRepository.instance, meApi: const _MeApi(), initial: initial);

  final EventCityRef? city;
  final bool plus;
  final DistrictRef? ownDistrict;

  @override
  EventCityRef? get homeCity => city;

  @override
  DistrictRef? get homeDistrict => ownDistrict;

  @override
  bool get travelModeOn => plus;
}

List<Map<String, dynamic>> _items(String kind, int n, {int from = 0}) =>
    [for (var i = from; i < from + n; i++) cardJson('$kind$i', kind: kind, title: '$kind title $i', myState: 'none', when: kind == 'event' ? {'mode': 'at', 'eventAt': '2030-12-07T12:30:00Z'} : null)];

/// kind=all answers one mixed page: here events, rides, then plans, the order the server's CreatedAt gives these fixtures.
void _serve({int plans = 2, int events = 1, int rides = 0, bool locationRequired = false, int pages = 1, String? district = 'Nainital'}) {
  t.when('GET', OutingPaths.feed, (c) {
    final kind = c.params?['kind'];
    if (kind == 'event' && locationRequired) throw refusal(OutingPaths.feed, 409, 'LocationRequired');
    final cursor = c.params?['cursor'];
    final page = cursor == null ? 0 : int.parse(cursor as String);
    final n = switch (kind) { 'event' => events, 'ride' => rides, _ => plans };
    final withEvents = kind == 'event' || (kind == 'all' && c.params?['cityKey'] != null && !locationRequired);
    return envelope({
      'items': kind == 'all'
          ? [
              if (withEvents) ..._items('event', events, from: page * events),
              ..._items('ride', rides, from: page * rides),
              ..._items('plan', plans, from: page * plans),
            ]
          : _items(kind as String, n, from: page * n),
      'nextCursor': page + 1 < pages ? '${page + 1}' : null,
      if (withEvents) 'district': district == null ? null : {'id': 'd-$district', 'name': district},
    });
  });
}

final _header = find.byKey(OutingFeedScreen.cityLineKey);

Finder _inHeader(String text) => find.descendant(of: _header, matching: find.textContaining(text, findRichText: true));

Finder _inCard(String id, String text) => find.descendant(of: find.byKey(OutingFeedScreen.cardKey(id)), matching: find.text(text));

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
    TripClock.clockUtc = () => DateTime.utc(2030, 12, 2, 6);
  });
  tearDown(() {
    TripClock.resetClock();
    Get.reset();
  });

  testWidgets('F1: Join a Trip, All / Trip Plans / Events / Bike Rides switch, district line, photo cards with Trip / Event pills; All = one newest-first stream', (tester) async {
    _serve();
    await pumpPhone(tester, _screen(_Feed(city: _nainital)));
    await tester.pump();
    expect(find.text('Join a Trip'), findsOneWidget);
    expect(find.text('Trips, events & bike rides'), findsOneWidget);
    final segment = tester.widget<ToneSegmentControl>(find.byKey(OutingFeedScreen.chipsKey));
    expect(segment.labels, ['All', 'Trip Plans', 'Events', 'Bike Rides']);
    expect(segment.selected, 0);
    expect(segment.tone, OutingLook.plan);
    expect(_inHeader('Events in Nainital district'), findsOneWidget);
    expect(find.descendant(of: _header, matching: find.text(OutingStrings.changeCity)), findsOneWidget);
    expect(find.byType(MyOutingCard), findsWidgets);
    expect(find.byType(FeedCard), findsNothing);
    expect(_inCard('event0', 'Event'), findsOneWidget);
    expect(_inCard('plan0', 'Trip'), findsOneWidget);
    expect(_inCard('plan0', 'Public'), findsOneWidget);
    expect(_inCard('plan0', OutingStrings.going(3)), findsOneWidget);
    expect(find.byKey(OutingFeedScreen.lockedKey), findsNothing, reason: 'the locked block belongs to the Events tab only');
    final ev = tester.getRect(find.byKey(OutingFeedScreen.cardKey('event0')));
    final pl = tester.getRect(find.byKey(OutingFeedScreen.cardKey('plan0')));
    expect(ev.top, lessThan(pl.top));
    final allCall = t.calls.firstWhere((c) => c.params?['kind'] == 'all');
    expect(allCall.params?['cityKey'], 210000001);
    expect(allCall.params?['sort'], 'new');
    expect(t.calls.where((c) => c.params?['kind'] != 'all'), isEmpty, reason: 'All asks one stream only');
  });

  testWidgets('Trip Plans tab: no district line, no locked block, no events request', (tester) async {
    _serve();
    await pumpPhone(tester, _screen(_Feed(initial: FeedChip.plans, city: _nainital)));
    await tester.pump();
    expect(_header, findsNothing);
    expect(find.byKey(OutingFeedScreen.lockedKey), findsNothing);
    expect(find.byKey(OutingFeedScreen.plusBannerKey), findsNothing);
    expect(t.calls.where((c) => c.params?['kind'] == 'event' || c.params?['kind'] == 'all'), isEmpty);
    await tester.tap(find.text('Events'));
    await tester.pumpAndSettle();
    expect(_inHeader('Events in Nainital district'), findsOneWidget);
  });

  testWidgets('T1 free user: district line, the locked other-districts card and one Plus banner -> PlusGate', (tester) async {
    _serve();
    await pumpPhone(tester, _screen(_Feed(initial: FeedChip.events, city: _nainital)));
    await tester.pump();
    expect(_inHeader('Events in Nainital district'), findsOneWidget);
    expect(find.text(OutingStrings.changeCity), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(OutingFeedScreen.plusBannerKey), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('OTHER DISTRICTS'), findsOneWidget);
    expect(find.byKey(OutingFeedScreen.lockedKey), findsOneWidget);
    expect(find.text('Events in other districts'), findsOneWidget);
    expect(find.text('Browse events in any district with Plus'), findsNWidgets(2));
    await tester.tap(find.byKey(OutingFeedScreen.plusBannerKey));
    await tester.pump();
    expect(log, contains('plus travelMode'));
    await tester.scrollUntilVisible(_header, -200, scrollable: find.byType(Scrollable).first);
    await tester.tap(_header);
    await tester.pump();
    expect(log.where((l) => l == 'plus travelMode').length, 2);
  });

  testWidgets('header: the page district wins; before it the own district; a page without district names the city', (tester) async {
    final before = _Feed(initial: FeedChip.events, city: _nainital, ownDistrict: _district);
    expect(before.eventsDistrict, 'Nainital', reason: 'no answer yet: the own district');
    before.travelCity.value = const EventCityRef(key: 5, name: 'Goa');
    expect(before.eventsDistrict, isNull, reason: 'never the home district for a Travel mode city');

    _serve(district: 'Almora');
    await pumpPhone(tester, _screen(_Feed(initial: FeedChip.events, city: _nainital, ownDistrict: _district)));
    await tester.pump();
    expect(_inHeader('Events in Almora district'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    OutingRepository.instance = repoWith(t);
    _serve(district: null);
    await pumpPhone(tester, _screen(_Feed(initial: FeedChip.events, city: _nainital, ownDistrict: _district)));
    await tester.pump();
    expect(_inHeader('Events in Nainital'), findsOneWidget);
    expect(_inHeader('district'), findsNothing);
  });

  testWidgets('Plus user: the city line opens P12 and a picked city reloads events for that city only', (tester) async {
    _serve();
    Get.put<TripCityCatalog>(FakeCatalog([TripCityModel.fromJson({'cityKey': 5, 'name': 'Goa', 'stateName': 'Goa', 'latitude': 15.5, 'longitude': 73.8, 'status': 'Ready', 'spotCount': 3})]), permanent: true);
    final c = _Feed(initial: FeedChip.events, city: const EventCityRef(key: 210000001, name: 'Nainital'), plus: true);
    await pumpPhone(tester, _screen(c));
    await tester.pump();
    expect(find.byKey(OutingFeedScreen.lockedKey), findsNothing);
    _serve(district: 'North Goa');
    await tester.tap(find.byKey(OutingFeedScreen.cityLineKey));
    await tester.pumpAndSettle();
    expect(find.text(OutingStrings.eventsAnyCity), findsOneWidget);
    await tester.tap(find.byKey(TravelModeCitySheet.rowKey(5)));
    await tester.pumpAndSettle();
    expect(t.calls.last.params?['cityKey'], 5);
    expect(c.travelCity.value?.name, 'Goa');
    expect(_inHeader('Events in North Goa district'), findsOneWidget);

    _serve(district: null);
    await c.pickTravelCity(const EventCityRef(key: 6, name: 'Jaipur'));
    await tester.pumpAndSettle();
    expect(_inHeader('Events in Jaipur'), findsOneWidget);
    expect(_inHeader('district'), findsNothing, reason: 'never the home district for a Travel mode city');
  });

  testWidgets('cards: Friends rough plan says Friends once; women only, spot place and request seats stay readable', (tester) async {
    final handle = tester.ensureSemantics();
    t.when('GET', OutingPaths.feed, (_) => envelope({
          'items': [
            {
              ...cardJson('rough', title: 'Someday trip', myState: 'none', visibility: 'friends', when: {'mode': 'rough', 'months': 2}),
              'joinGender': 'F',
              'spot': {'spotId': 's1', 'name': 'Naina Peak'},
            },
          ],
          'nextCursor': null,
        }));
    await pumpPhone(tester, _screen(_Feed(initial: FeedChip.plans)), pages: [GetPage(name: OutingRouteNames.page, page: () => const Scaffold(body: Text('trip page')))]);
    await tester.pump();
    expect(_inCard('rough', 'Friends'), findsOneWidget);
    expect(_inCard('rough', OutingStrings.whoLine(JoinGender.women)), findsOneWidget);
    expect(_inCard('rough', 'Naina Peak'), findsOneWidget);
    expect(_inCard('rough', OutingStrings.withinMonths(2)), findsOneWidget);
    expect(find.textContaining('· Friends'), findsNothing);
    expect(
      find.bySemanticsLabel('Trip. Someday trip. Naina Peak. ${OutingStrings.withinMonths(2)}. 3 going. Friends. ${OutingStrings.whoLine(JoinGender.women)}'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(OutingFeedScreen.cardKey('rough')));
    await tester.pumpAndSettle();
    expect(find.text('trip page'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('small phone, large text: long title and place with two tags do not overflow', (tester) async {
    t.when('GET', OutingPaths.feed, (c) => envelope({
          'items': [
            for (final kind in c.params?['kind'] == 'all' ? const ['event', 'ride', 'plan'] : [c.params!['kind'] as String])
              {
                ...cardJson('long$kind', kind: kind, title: 'A very long weekend ride to the lake and back again with everyone', myState: 'none', visibility: 'friends', when: kind == 'event' ? {'mode': 'at', 'eventAt': '2030-12-07T12:30:00Z'} : null),
                'joinGender': 'F',
                if (kind == 'event') 'placeName': 'The old boat club house near the big temple at Tallital',
              },
          ],
          'nextCursor': null,
          if (c.params?['kind'] == 'event' || c.params?['kind'] == 'all') 'district': {'id': 'd', 'name': 'Pauri Garhwal and the surrounding hills'},
        }));
    await pumpAtSize(tester, _screen(_Feed(city: _nainital)), const Size(320, 640), textScale: 1.3);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/F1_small.png'));
  });

  test('the GPS answer with another district stores it and reads the events again', () async {
    _serve();
    Get.put(SocialMeController(api: const _StoredMeApi()));
    await Future<void>.delayed(Duration.zero);
    final c = OutingFeedController(repository: OutingRepository.instance, meApi: const _StoredMeApi(), initial: FeedChip.events);
    expect(c.homeDistrict?.id, 'd1');
    await c.open();
    await c.rememberCity(const GeoPoint(latitude: 1, longitude: 2));
    expect(SocialMeController.to.eventDistrict?.id, 'd2');
    expect(t.calls.where((x) => x.params?['kind'] == 'event').length, 2);
  });

  test('the GPS answer without a district clears the stored one and reads the events past the cache', () async {
    _serve();
    Get.put(SocialMeController(api: const _StoredMeApi()));
    await Future<void>.delayed(Duration.zero);
    final c = OutingFeedController(repository: OutingRepository.instance, meApi: const _NoDistrictMeApi(), initial: FeedChip.events);
    await c.open();
    expect((c.homeDistrict?.id, c.eventsDistrict), ('d1', 'Nainital'));
    _serve(district: null);
    await c.rememberCity(const GeoPoint(latitude: 1, longitude: 2));
    expect(c.homeDistrict, isNull);
    expect(c.eventsDistrict, isNull);
    expect(t.calls.where((x) => x.params?['kind'] == 'event').length, 2);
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
    expect(find.byType(MyOutingCard), findsNothing);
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
    expect(find.byType(MyOutingCard, skipOffstage: false).evaluate().length, lessThan(25));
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

  testWidgets('paging: a short first page fills the screen without a scroll', (tester) async {
    _serve(plans: 1, pages: 3);
    final c = _Feed(initial: FeedChip.plans);
    await pumpPhone(tester, _screen(c));
    await tester.pumpAndSettle();
    expect(c.plans.items.length, 3);
    expect(c.hasMore, isFalse);
  });

  /// Page `n` of [pages] has [rows]`[n]` cards and a cursor while a page follows.
  void serveRows(Map<String, List<int>> rows) => t.when('GET', OutingPaths.feed, (c) {
        final kind = c.params?['kind'] as String;
        final pages = rows[kind]!;
        final page = int.parse((c.params?['cursor'] ?? '0') as String);
        return envelope({
          'items': _items(kind, pages[page], from: page * 10),
          'nextCursor': page + 1 < pages.length ? '${page + 1}' : null,
        });
      });

  test('paging: empty pages with a cursor are asked on at once, first and next', () async {
    serveRows({'plan': [0, 0, 2, 0, 1], 'event': [0]});
    final c = _Feed(initial: FeedChip.plans);
    await c.open();
    expect(c.plans.items.length, 2, reason: 'never the empty state while the server still has rows');
    expect(c.state, FeedLoad.ready);
    await c.loadMore();
    expect(c.plans.items.length, 3);
    expect(c.hasMore, isFalse);
  });

  test('paging on All: one stream, empty pages with a cursor are asked on, nothing repeats', () async {
    serveRows({'all': [1, 0, 2]});
    final c = _Feed(city: const EventCityRef(key: 210000001, name: 'Nainital'));
    await c.open();
    expect(c.items.length, 1);
    await c.loadMore();
    expect(c.items.length, 3);
    expect(c.items.map((o) => o.tripId).toSet().length, 3);
    expect(c.hasMore, isFalse);
    expect(t.calls.every((x) => x.params?['kind'] == 'all' && x.params?['sort'] == 'new'), isTrue);
  });

  test('All keeps the server order: kinds mixed by creation, newest first', () async {
    t.when('GET', OutingPaths.feed, (c) => envelope({
          'items': [
            cardJson('plan0', kind: 'plan', myState: 'none'),
            cardJson('event0', kind: 'event', myState: 'none', when: {'mode': 'at', 'eventAt': '2030-12-07T12:30:00Z'}),
            cardJson('ride0', kind: 'ride', myState: 'none'),
            cardJson('plan1', kind: 'plan', myState: 'none'),
          ],
          'nextCursor': null,
          'district': {'id': 'd1', 'name': 'Nainital'},
        }));
    final c = _Feed(city: _nainital);
    await c.open();
    expect(c.items.map((o) => o.tripId), ['plan0', 'event0', 'ride0', 'plan1']);
    expect(c.eventsDistrict, 'Nainital');
  });

  test('All without an event city still lists plans and rides (no cityKey sent)', () async {
    _serve(rides: 1);
    final c = _Feed(city: null);
    await c.open();
    expect(c.state, FeedLoad.ready);
    expect(c.items.map((o) => o.tripId), ['ride0', 'plan0', 'plan1']);
    expect(t.calls.single.params?['cityKey'], isNull);
  });

  test('a Travel mode city picked on All stays on All and reloads the mixed stream for that city', () async {
    _serve();
    final c = _Feed(city: _nainital, plus: true);
    await c.open();
    _serve(district: 'North Goa');
    await c.pickTravelCity(const EventCityRef(key: 5, name: 'Goa'));
    expect(c.chip.value, FeedChip.all);
    expect((t.calls.last.params?['kind'], t.calls.last.params?['cityKey']), ('all', 5));
    expect(c.eventsDistrict, 'North Goa');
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
        await pumpAtSize(tester, _screen(_Feed(initial: chip, city: _nainital)), const Size(392, 780));
        await tester.pump();
        await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/$frame.png'));
      });
    }
  });
}
