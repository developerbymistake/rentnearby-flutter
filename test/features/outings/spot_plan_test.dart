import 'dart:convert';

import 'package:bakhli/features/explore/explore_route_names.dart';
import 'package:bakhli/features/explore/home/explore_plans_list_controller.dart';
import 'package:bakhli/features/explore/search/place_index_store.dart';
import 'package:bakhli/features/explore/search/search_strings.dart';
import 'package:bakhli/features/outings/controllers/outing_create_controller.dart';
import 'package:bakhli/features/outings/create/outing_create_screen.dart';
import 'package:bakhli/features/outings/create/outing_draft.dart';
import 'package:bakhli/features/outings/create/steps/city_step.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/feed/feed_card.dart';
import 'package:bakhli/features/outings/list/my_outing_card.dart';
import 'package:bakhli/features/outings/list/outing_cover_card.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_requests.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/requests/join_cta.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/feed/feed_row.dart';
import 'package:bakhli/features/outings/page/sections/outing_facts_card.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/five_sizes.dart';
import '../explore/home/explore_home_kit.dart';
import 'create/create_frames.dart';
import 'create/create_test_kit.dart';
import 'page/outing_page_test_kit.dart' show FakeCatalog, cardJson;

const _spot = {'spotId': 's-naina', 'name': 'Naina Devi Temple'};
const _photo = 'https://res.cloudinary.com/x/spot.jpg';

const _rows = [
  ['Naina Devi Temple', 210000001, 'temple', 's-naina'],
  ['Naina Peak', 210000001, 'viewpoint', 's-peak'],
  ['Naina Old Row', 210000001, 'lake'],
];

Outing _outing({String kind = 'plan', Map<String, Object?>? spot = _spot, String? coverUrl = _photo, String myState = 'none', int? waiting}) =>
    Outing.parse({...cardJson('t1', kind: kind, myState: myState), 'spot': ?spot, 'coverUrl': ?coverUrl, 'waitingRequests': ?waiting});

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(CityStep.searchKey), text);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

bool _nextEnabled(WidgetTester tester) => tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled;

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
    PlaceIndexStore.instance = spotIndex(_rows);
  });
  tearDown(Get.reset);

  group('wire', () {
    test('place index row[3] is the spot id; old three-column rows have none', () {
      final body = decodePlaceIndex(utf8.encode(jsonEncode({'spots': _rows})))!;
      expect(body.places.map((p) => p.spotId), ['s-naina', 's-peak', null]);
    });

    test('a spot plan: spot, "<spot>, <city>" line, server photo and waiting count', () {
      final o = _outing(waiting: 2);
      expect(o.spot!.spotId, 's-naina');
      expect(o.cityLine, 'Naina Devi Temple, Nainital');
      expect(o.spotPhotoUrl, _photo);
      expect(o.waitingRequests, 2);
      expect(FeedCard.placeOf(o), 'Naina Devi Temple');
      expect(MyOutingCard.placeOf(o), 'Naina Devi Temple, Nainital');
      expect(OutingCardCover.photoOf(o), _photo);
    });

    test('a city plan, an older server and a broken spot keep the city and its own photo', () {
      for (final spot in [null, <String, Object?>{}, <String, Object?>{'name': 'X'}]) {
        final o = _outing(spot: spot);
        expect(o.spot, isNull);
        expect(o.spotPhotoUrl, isNull);
        expect(o.waitingRequests, isNull);
        expect(FeedCard.placeOf(o), 'Nainital');
        expect(MyOutingCard.placeOf(o), 'Nainital');
      }
    });

    test('an event never takes a spot', () {
      final o = _outing(kind: 'event');
      expect(o.spot, isNull);
      expect(FeedCard.placeOf(o), 'Tallital Boat Club');
    });

    test('the create body sends spotId for a spot plan only', () {
      const city = CreateOutingBody.plan(clientTripId: 'c', title: 't', about: '', seats: 4, joinGender: JoinGender.anyone, visibility: OutingVisibility.public, cityKey: 1, when: OutingRough(months: 1));
      const spot = CreateOutingBody.plan(clientTripId: 'c', title: 't', about: '', seats: 4, joinGender: JoinGender.anyone, visibility: OutingVisibility.public, cityKey: 1, when: OutingRough(months: 1), spotId: 's1');
      expect(city.toJson().containsKey('spotId'), isFalse);
      expect(spot.toJson()['spotId'], 's1');
    });

    test('the draft keeps the spot across a restart; an event draft and a new city drop it', () {
      final d = OutingDraft.fresh(OutingKind.plan).copyWith(city: const OutingCity(key: 1, name: 'Nainital'), spot: const OutingSpot(spotId: 's1', name: 'Temple'));
      expect(OutingDraft.fromStore(d.toStore(), OutingKind.plan)!.spot!.name, 'Temple');
      expect(d.copyWith(step: 2).spot, isNotNull);
      expect(d.copyWith(clearSpot: true).spot, isNull);
      expect(d.copyWith(clearCity: true).spot, isNull);
      final event = {...d.toStore(), 'kind': 'event'};
      expect(OutingDraft.fromStore(event, OutingKind.event)!.spot, isNull);
    });
  });

  group('create, city step', () {
    testWidgets('typing offers cities and spots with an id; a spot pick enables Next, a city pick drops the spot', (tester) async {
      final rig = frame('1').rig();
      final c = rig.controller();
      await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.plan, controller: c), const Size(360, 800));
      expect(find.text(OutingStrings.whereSub), findsOneWidget);
      expect(find.text(OutingStrings.searchCityOrPlace), findsOneWidget);
      expect(find.text(OutingStrings.popular), findsOneWidget);

      await _type(tester, 'nain');
      expect(find.text(SearchStrings.cities), findsOneWidget);
      expect(find.byKey(CityStep.rowKey(nainital.cityKey)), findsOneWidget);
      expect(find.text(SearchStrings.places), findsOneWidget);
      expect(find.byKey(CityStep.spotKey('s-naina')), findsOneWidget);
      expect(find.text('Naina Old Row'), findsNothing);
      expect(find.text('Nainital · Uttarakhand'), findsNWidgets(2));
      expect(_nextEnabled(tester), isFalse);
      bool selected(Key key) => tester.widget<TallRow>(find.byKey(key)).selected;

      await tester.tap(find.byKey(CityStep.spotKey('s-naina')));
      await tester.pump();
      expect(c.draft.value.spot!.spotId, 's-naina');
      expect(c.draft.value.city!.key, nainital.cityKey);
      expect(selected(CityStep.spotKey('s-naina')), isTrue);
      expect(selected(CityStep.spotKey('s-peak')), isFalse);
      expect(selected(CityStep.rowKey(nainital.cityKey)), isFalse);
      expect(_nextEnabled(tester), isTrue);

      await tester.ensureVisible(find.byKey(CityStep.rowKey(nainital.cityKey)));
      await tester.tap(find.byKey(CityStep.rowKey(nainital.cityKey)));
      await tester.pump();
      expect(c.draft.value.spot, isNull);
      expect(selected(CityStep.rowKey(nainital.cityKey)), isTrue);
      expect(selected(CityStep.spotKey('s-naina')), isFalse);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a spot match without a city match is still offered; no match at all shows the one calm line', (tester) async {
      await pumpAtSize(tester, frame('1').screen(), const Size(320, 568), textScale: 1.3);
      await _type(tester, 'peak');
      expect(find.byKey(CityStep.spotKey('s-peak')), findsOneWidget);
      expect(find.text(OutingStrings.noCityTitle), findsOneWidget);
      await _type(tester, 'zzzz');
      expect(find.byKey(CityStep.spotKey('s-peak')), findsNothing);
      expect(find.text(OutingStrings.noCityTitle), findsOneWidget);
      expect(find.text(SearchStrings.places), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an index without ids (older server) keeps the city search only', (tester) async {
      PlaceIndexStore.instance = spotIndex(const [
        ['Naina Peak', 210000001, 'viewpoint'],
      ]);
      await pumpAtSize(tester, frame('1').screen(), const Size(360, 800));
      await _type(tester, 'nain');
      expect(find.byKey(CityStep.rowKey(nainital.cityKey)), findsOneWidget);
      expect(find.text(SearchStrings.places), findsNothing);
    });

    test('submit sends spotId; a refused spot goes back to the first step to pick again', () async {
      final rig = CreateRig(OutingKind.plan);
      final c = await rig.ready();
      c.pickSpot(nainital, const OutingSpot(spotId: 's-naina', name: 'Naina Devi Temple'));
      c.nameText.text = 'Nainital trip';
      c.commitText();
      c.setMonths(2);
      c.setVisibility(OutingVisibility.public);
      rig.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 400, 'InvalidPlan', {'field': 'spotId'}));
      c.goTo(OutingStepId.about);

      final r = await c.submit();

      expect(r, isA<OutingCreateRefused>());
      expect(rig.server.calls.last.body!['spotId'], 's-naina');
      expect(c.stepId, OutingStepId.city);
      expect(c.draft.value.city, isNull);
      expect(c.draft.value.spot, isNull);
      expect(c.canContinue(OutingStepId.city), isFalse);
    });
  });

  group('cards', () {
    testWidgets('a spot plan draws the server photo and the spot line; a city plan keeps its own cover', (tester) async {
      Get.put<TripCityCatalog>(FakeCatalog());
      List<String> photos() => [for (final i in tester.widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))) i.imageUrl];
      for (final spotPlan in [true, false]) {
        final o = _outing(spot: spotPlan ? _spot : null);
        await pumpAtSize(tester, Scaffold(body: ListView(children: [FeedRow(outing: o, onTap: () {}), MyOutingCard(outing: o)])), const Size(360, 800));
        expect(photos(), spotPlan ? [_photo, _photo] : isEmpty);
        expect(find.textContaining('Naina Devi Temple'), spotPlan ? findsNWidgets(2) : findsNothing);

        await pumpAtSize(tester, Scaffold(body: OutingFactsCard(page: OutingPage(card: o, viewer: const OutingViewer(role: OutingViewerRole.visitor), version: 0))), const Size(360, 800));
        expect(find.text(spotPlan ? 'Naina Devi Temple, Nainital' : 'Nainital'), findsOneWidget);
      }
    });
  });

  group('home', () {
    test('Upcoming asks 20 days on every page, Trending never', () async {
      for (final mode in ExplorePlansMode.values) {
        final kit = ExploreRepoKit();
        kit.transport.when('GET', OutingPaths.feed, (call) => envelope(feedPageJson([call.params?['cursor'] == null ? 'a' : 'b'], next: call.params?['cursor'] == null ? 'c2' : null)));
        final c = ExplorePlansListController(mode, repository: kit.repo);
        await c.open();
        await c.loadMore();
        expect(kit.transport.calls.length, 2, reason: mode.name);
        for (final call in kit.transport.calls) {
          expect(call.params!['days'], mode == ExplorePlansMode.upcoming ? 20 : null, reason: mode.name);
        }
        c.close();
      }
    });

    test('my own card opens a page with no Join', () {
      final own = _outing(myState: 'owner');
      expect(JoinCtaRules.of(own, null), JoinCtaState.hidden);
      expect(JoinCtaRules.of(own, const OutingViewer(role: OutingViewerRole.owner, canRequest: true, canJoin: true)), JoinCtaState.hidden);
    });
  });
}
