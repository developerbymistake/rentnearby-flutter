import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/tone_segment_control.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/explore/search/search_plan_card.dart';
import 'package:bakhli/features/explore/widgets/rail_chevron.dart';
import 'package:bakhli/features/friends/friends_strings.dart';
import 'package:bakhli/features/outings/controllers/my_outings_controller.dart';
import 'package:bakhli/features/outings/controllers/outing_feed_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/feed/feed_card.dart';
import 'package:bakhli/features/outings/feed/outing_feed_screen.dart';
import 'package:bakhli/features/outings/hub/outing_hub_page.dart';
import 'package:bakhli/features/outings/list/my_outing_card.dart';
import 'package:bakhli/features/outings/list/outing_cover_card.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_places.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/outings/page/sections/outing_cover.dart';
import 'package:bakhli/features/rides/surf/ride_squads_rail.dart';
import 'package:bakhli/features/social/a/settings/settings_strings.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_art.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_tile.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_tile_config.dart';
import 'package:bakhli/features/happening/widgets/event_poster_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/real_phone.dart';
import '../../outings/page/outing_page_test_kit.dart';

late FakeOutingTransport t;
final log = <String>[];

const _at = {'mode': 'at', 'eventAt': '2030-12-20T00:30:00Z'};

Map<String, dynamic> _ride(String id, {String title = 'Nainital to Mukteshwar', String? meet = 'Tallital Boat Club', String myState = 'owner', String status = 'upcoming'}) =>
    {...cardJson(id, kind: 'ride', title: title, when: _at, myState: myState, status: status), 'meetName': meet};

Outing _outing(Map<String, dynamic> j) => Outing.parse(j);

class _MeApi extends SocialMeApi {
  const _MeApi();

  @override
  Future<BuddyResult<EventCityResult>> setEventCity(GeoPoint point) async =>
      const BuddyOk(EventCityResult(eventCity: EventCityRef(key: 210000001, name: 'Nainital'), available: true, withinGuard: true));
}

class _Feed extends OutingFeedController {
  _Feed({super.initial}) : super(repository: OutingRepository.instance, meApi: const _MeApi());

  @override
  EventCityRef? get homeCity => const EventCityRef(key: 210000001, name: 'Nainital');

  @override
  DistrictRef? get homeDistrict => const DistrictRef(id: 'd1', name: 'Nainital');
}

void _serveMine(List<Map<String, dynamic>> mine) {
  t.when('GET', OutingPaths.mine, (c) {
    final kind = c.params?['kind'];
    final list = c.params?['tab'] == null || c.params?['tab'] == 'mine' ? mine : const <Map<String, dynamic>>[];
    return envelope({'items': [for (final i in list) if (kind == null || i['kind'] == kind) i], 'nextCursor': null});
  });
}

void _serveFeed() {
  t.when('GET', OutingPaths.feed, (c) {
    final kind = c.params?['kind'];
    final event = cardJson('event0', kind: 'event', title: 'Sunday lake walk', myState: 'none', when: const {'mode': 'at', 'eventAt': '2030-12-07T12:30:00Z'});
    final plan = cardJson('plan0', title: 'Weekend in Nainital', myState: 'none');
    final items = switch (kind) {
      'event' => [event],
      'ride' => [_ride('ride0', myState: 'none')],
      // The server's newest-first order of these fixtures.
      'all' => [event, _ride('ride0', myState: 'none'), plan],
      _ => [plan],
    };
    return envelope({'items': items, 'nextCursor': null, if (kind == 'event' || kind == 'all') 'district': {'id': 'd1', 'name': 'Nainital'}});
  });
}

Finder _inTabs(String label) => find.descendant(of: find.byKey(OutingHubPage.tabsKey), matching: find.text(label));

void main() {
  setUp(() {
    log.clear();
    t = FakeOutingTransport();
    OutingRepository.instance = repoWith(t);
    stubSeams(log);
    Get.put<TripCityCatalog>(FakeCatalog());
    OutingHubPage.lockedBanner = (k) => SizedBox(key: ValueKey('stub_locked_${k.wire}'), height: 1);
    TripClock.clockUtc = () => DateTime.utc(2030, 12, 2, 6);
  });
  tearDown(() {
    TripClock.resetClock();
    Get.reset();
  });

  group('card text and art (OWNER_POINTS 29, 34)', () {
    test('a ride reads "Meet at" its meeting place under the title, one date and a start time, never a range', () {
      final o = _outing(_ride('r1'));
      expect(o.isRide, isTrue);
      expect(FeedCard.placeOf(o), 'Meet at Tallital Boat Club');
      expect(MyOutingCard.placeOf(o), 'Meet at Tallital Boat Club');
      expect(MyOutingCard.dateOf(o), contains(' · '));
      expect(MyOutingCard.dateOf(o), isNot(contains('–')));
      expect(FeedCard.artOf(o), HubArt.motorcycle);
      expect(OutingCardCover.gradientOf(o), ListingPalette.coral.gradient);
    });

    test('a ride without a meeting name falls back to its destination; plans and events keep their lines and art', () {
      expect(FeedCard.placeOf(_outing(_ride('r2', meet: null))), 'Nainital');
      final plan = _outing(cardJson('p1'));
      final event = _outing(cardJson('e1', kind: 'event', when: const {'mode': 'at', 'eventAt': '2030-12-07T12:30:00Z'}));
      expect(FeedCard.placeOf(plan), 'Nainital');
      expect(FeedCard.placeOf(event), 'Tallital Boat Club');
      expect(FeedCard.artOf(plan), ListingArt.mountain);
      expect(FeedCard.artOf(event), ListingArt.ferrisWheel);
    });

    test('Plus copy lists rides next to plans and events', () {
      expect(SettingsStrings.plusFreeLine(6, 6, 6), '6 plans, 6 events, 6 rides, women-only plans');
      expect(SettingsStrings.plusFreeLine(6, 6), '6 plans, 6 events, women-only plans');
      expect(SettingsStrings.plusFreeLine(null, null), 'More plans, events and rides, women-only plans');
      expect(FriendsStrings.rowPlans(6, 6, 6), '6 plans, 6 events and 6 rides');
      expect(FriendsStrings.rowPlans(6, 6), '6 plans and 6 events');
    });
  });

  group('Rides page (OWNER_POINTS 29)', () {
    Widget hub() => OutingHubPage(kind: OutingKind.ride, controller: MyOutingsController(repository: OutingRepository.instance));

    testWidgets('header Rides, banner, Your Bike Rides, tabs My Rides / Joined / Past, Dates set only, ride card', (tester) async {
      _serveMine([_ride('r1')]);
      await pumpAtSize(tester, hub(), const Size(392, 800));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Rides'), findsOneWidget);
      expect(find.text('Trips'), findsNothing);
      expect(find.text('Your journeys'), findsOneWidget);
      expect(find.text('Create a Bike Ride'), findsOneWidget);
      expect(find.text('Pick a route and ride together.'), findsOneWidget);
      expect(find.text('Your Bike Rides'), findsOneWidget);
      for (final l in ['My Rides', 'Joined', 'Past']) {
        expect(_inTabs(l), findsOneWidget);
      }
      expect(tester.widget<ToneSegmentControl>(find.byKey(OutingHubPage.tabsKey)).tone, ListingTone.indigo);
      expect(find.byKey(OutingHubPage.datesSetKey), findsOneWidget);
      expect(find.byKey(OutingHubPage.datesOpenKey), findsNothing);
      expect(find.text('Dates open'), findsNothing);
      final card = find.byKey(OutingHubPage.cardKey('r1'));
      expect(find.descendant(of: card, matching: find.text('Bike Ride')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('Nainital to Mukteshwar')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.textContaining('Dec 20')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.textContaining('–')), findsNothing);
      final asked = t.calls.where((c) => c.path == OutingPaths.mine).map((c) => c.params?['kind']).toSet();
      expect(asked, {'ride'});
      stubSeams(log, canCreate: false);
      await tester.tap(find.byKey(OutingHubPage.startCardKey));
      await tester.pumpAndSettle();
      expect(log, contains('gate ride'), reason: 'Start goes through the limit gate with the ride kind');
    });

    testWidgets('empty: the Dates set heading stays with its line', (tester) async {
      _serveMine(const []);
      await pumpAtSize(tester, hub(), const Size(392, 800));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Dates set'), findsOneWidget);
      expect(find.text('Nothing with set dates yet.'), findsOneWidget);
      expect(find.text('Dates open'), findsNothing);
    });

    for (final size in const [Size(320, 640), Size(360, 800), Size(411, 891)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} @$scale', (tester) async {
          _serveMine([_ride('r1'), _ride('r2', title: 'A very long ride name that runs on to two lines at least')]);
          await pumpAtSize(tester, hub(), size, textScale: scale);
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('render R_P0 and R_P (looked at against P0 / P)', (tester) async {
      _serveMine(const []);
      await pumpAtSize(tester, hub(), const Size(392, 800));
      await tester.pump(const Duration(milliseconds: 50));
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/R_P0_392x800.png'));
      t = FakeOutingTransport();
      OutingRepository.instance = repoWith(t);
      _serveMine([_ride('r1')]);
      await pumpAtSize(tester, hub(), const Size(392, 800));
      await tester.pump(const Duration(milliseconds: 50));
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/R_P_392x800.png'));
    });
  });

  group('Join a Trip (OWNER_POINTS 26)', () {
    Widget screen(OutingFeedController c) => OutingFeedScreen(controller: c, point: const GeoPoint(latitude: 29.38, longitude: 79.45));

    testWidgets('Bike Rides chip after Events; All = one server stream in its order; ride pill and Meet at line', (tester) async {
      _serveFeed();
      await pumpPhone(tester, screen(_Feed()), size: const Size(392, 1000));
      await tester.pump();
      final seg = tester.widget<ToneSegmentControl>(find.byKey(OutingFeedScreen.chipsKey));
      expect(seg.labels, ['All', 'Trip Plans', 'Events', 'Bike Rides']);
      final top = {for (final id in ['event0', 'ride0', 'plan0']) id: tester.getRect(find.byKey(OutingFeedScreen.cardKey(id))).top};
      expect(top['event0']!, lessThan(top['ride0']!));
      expect(top['ride0']!, lessThan(top['plan0']!));
      final ride = find.byKey(OutingFeedScreen.cardKey('ride0'));
      expect(find.descendant(of: ride, matching: find.text('Bike Ride')), findsOneWidget);
      expect(find.descendant(of: ride, matching: find.text('Meet at Tallital Boat Club')), findsOneWidget);
      final allCall = t.calls.firstWhere((c) => c.path == OutingPaths.feed);
      expect(t.calls.where((c) => c.path == OutingPaths.feed && c.params?['kind'] != 'all'), isEmpty);
      expect((allCall.params?['kind'], allCall.params?['sort'], allCall.params?['cityKey']), ('all', 'new', 210000001));
    });

    testWidgets('the Bike Rides chip shows rides only, no district line, no event or plan request', (tester) async {
      _serveFeed();
      await pumpPhone(tester, screen(_Feed(initial: FeedChip.rides)), size: const Size(392, 1000));
      await tester.pump();
      expect(find.byKey(OutingFeedScreen.cityLineKey), findsNothing);
      expect(find.byKey(OutingFeedScreen.cardKey('ride0')), findsOneWidget);
      expect(find.byKey(OutingFeedScreen.cardKey('plan0')), findsNothing);
      expect(find.byKey(OutingFeedScreen.cardKey('event0')), findsNothing);
      expect(t.calls.where((c) => c.path == OutingPaths.feed && c.params?['kind'] != 'ride'), isEmpty);
    });

    testWidgets('tapping Bike Rides loads rides once', (tester) async {
      _serveFeed();
      await pumpPhone(tester, screen(_Feed(initial: FeedChip.plans)), size: const Size(392, 1000));
      await tester.pump();
      expect(t.calls.where((c) => c.params?['kind'] == 'ride'), isEmpty);
      await tester.tap(find.descendant(of: find.byKey(OutingFeedScreen.chipsKey), matching: find.text('Bike Rides')));
      await tester.pumpAndSettle();
      expect(t.calls.where((c) => c.params?['kind'] == 'ride'), hasLength(1));
      expect(find.byKey(OutingFeedScreen.cardKey('ride0')), findsOneWidget);
    });

    for (final (width, scale) in const [(320.0, 1.0), (320.0, 1.3), (360.0, 1.0), (360.0, 1.3), (392.0, 1.3), (411.0, 1.3)]) {
      testWidgets('four chips show their whole label at $width @$scale', (tester) async {
        _serveFeed();
        await pumpPhone(tester, screen(_Feed()), size: Size(width, 800), textScale: scale);
        await tester.pump();
        expect(tester.takeException(), isNull);
        final chips = find.byKey(OutingFeedScreen.chipsKey);
        final labels = ['All', 'Trip Plans', 'Events', 'Bike Rides'];
        for (var i = 0; i < labels.length; i++) {
          final text = find.descendant(of: chips, matching: find.text(labels[i]));
          final p = tester.renderObject<RenderParagraph>(text);
          expect(p.didExceedMaxLines, isFalse, reason: '${labels[i]} is cut');
          expect(p.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(p.size.width + 0.5), reason: '${labels[i]} is cut');
          final cell = tester.getRect(find.descendant(of: chips, matching: find.byKey(ValueKey('segment-$i'))));
          final r = tester.getRect(text);
          expect(r.left >= cell.left - 0.5 && r.right <= cell.right + 0.5, isTrue, reason: '${labels[i]} leaves its cell');
          expect(r.height, greaterThan(cell.height * 0.3), reason: '${labels[i]} is scaled too small');
        }
      });
    }

    testWidgets('render R_J (looked at against join.png)', (tester) async {
      _serveFeed();
      await pumpPhone(tester, screen(_Feed()), size: const Size(392, 800));
      await tester.pump();
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/R_J_392x800.png'));
    });
  });

  group('Home Ride Squads Near You (OWNER_POINTS 25, 34)', () {
    Future<void> pumpRail(WidgetTester tester, List<Outing> rides, {Size size = const Size(392, 420), double scale = 1.0}) =>
        pumpPhone(tester, Scaffold(body: SingleChildScrollView(child: RideSquadsRail(rides: rides))), size: size, textScale: scale);

    testWidgets('heading, poster per ride with the meeting place, going count, the bike only as the fallback art', (tester) async {
      await pumpRail(tester, [_outing(_ride('r1')), _outing(_ride('r2', title: 'Shimla to Kufri', meet: 'Mall Road'))]);
      expect(find.text('Ride Squads Near You'), findsOneWidget);
      expect(find.byType(RidePosterTile), findsNWidgets(2));
      expect(find.text('Tallital Boat Club'), findsOneWidget);
      expect(find.text('Mall Road'), findsOneWidget);
      expect(find.text('3 going'), findsNWidgets(2));
      expect(find.byKey(RidePosterTile.artKey), findsNWidgets(2), reason: 'no destination photo in the test: the bike is drawn');
      expect(find.byType(RailChevron), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty: the heading stays with one line', (tester) async {
      await pumpRail(tester, const []);
      expect(find.text('Ride Squads Near You'), findsOneWidget);
      expect(find.text('No bike rides near you yet'), findsOneWidget);
      expect(find.byType(RidePosterTile), findsNothing);
    });

    testWidgets('a ride with a destination photo puts the photo over the drawing', (tester) async {
      final j = {..._ride('r1'), 'coverUrl': 'https://img.example/x.jpg'};
      await pumpRail(tester, [_outing(j)]);
      final cover = tester.widget<OutingCover>(find.byType(OutingCover).first);
      expect(cover.photoUrl, 'https://img.example/x.jpg');
    });

    for (final width in const [320.0, 411.0]) {
      testWidgets('no overflow at $width @1.3', (tester) async {
        await pumpRail(tester, [_outing(_ride('r1', title: 'A long ride name over two lines here'))], size: Size(width, 480), scale: 1.3);
        expect(tester.takeException(), isNull);
      });
    }

    for (final (width, scale) in const [(320.0, 1.3), (320.0, 1.0), (392.0, 1.0), (411.0, 1.3)]) {
      testWidgets('the bike never sits over the date chip at $width @$scale', (tester) async {
        await pumpRail(tester, [_outing(_ride('r1'))], size: Size(width, 480), scale: scale);
        final chip = tester.getRect(find.byKey(EventPosterTile.dateKey));
        final bike = tester.getRect(find.byKey(RidePosterTile.artKey));
        expect(chip.overlaps(bike), isFalse, reason: 'chip $chip, bike $bike');
      });
    }

    testWidgets('render R_H (looked at against home.png)', (tester) async {
      await pumpRail(tester, [_outing(_ride('r1', title: 'Shimla to Kufri', meet: 'Shimla')), _outing(_ride('r2', meet: 'Nainital'))]);
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/R_H_392.png'));
    });
  });

  group('Destination page card (OWNER_POINTS 28)', () {
    testWidgets('ride card: pill Bike Ride, Meet at line, one date and time, bike art', (tester) async {
      await pumpPhone(
        tester,
        Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: SearchPlanCard(outing: _outing(_ride('r1')), onTap: () {}))),
        size: const Size(392, 420),
      );
      expect(find.text('Bike Ride'), findsOneWidget);
      expect(find.text('Meet at Tallital Boat Club'), findsOneWidget);
      expect(find.textContaining('Dec 20'), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is Art3D && w.asset == HubArt.motorcycle), findsOneWidget);
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/R_C_392.png'));
    });
  });

  testWidgets('render R_T: every Trips tile, the ride third and the later ones flipped (looked at against trips.png)', (tester) async {
    await pumpPhone(
      tester,
      Scaffold(
        body: ListView(
          padding: EdgeInsets.only(top: DS.s(40)),
          children: [
            for (final c in HubTiles.all) Padding(padding: EdgeInsets.fromLTRB(DS.s(16), DS.gv(34), DS.s(16), 0), child: HubTile(config: c, onTap: () {})),
          ],
        ),
      ),
      size: const Size(392, 1800),
    );
    final ctx = tester.element(find.byType(ListView));
    await tester.runAsync(() => Future.wait([for (final c in HubTiles.all) for (final a in c.art) precacheImage(AssetImage(a.asset), ctx)]));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/R_T_392.png'));
  });

  test('ride hub route is registered for the tile', () {
    expect(OutingRouteNames.all, contains(OutingRouteNames.ridesHub));
  });
}
