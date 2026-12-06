import 'package:bakhli/features/events/event_city_step.dart';
import 'package:bakhli/features/events/event_location_gate.dart';
import 'package:bakhli/features/outings/create/outing_create_screen.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_places.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/five_sizes.dart';
import '../outings/create/create_test_kit.dart';
import '../outings/data/fake_outing_transport.dart';

const bhimtal = TripCityModel(cityKey: 210000020, name: 'Bhimtal', districtName: 'Nainital', stateName: 'Uttarakhand', latitude: 29.34, longitude: 79.55);

Future<void> _search(WidgetTester tester, String q) async {
  await tester.enterText(find.byKey(EventCityStep.searchKey), q);
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump();
}

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  group('city search: names only, on the phone', () {
    test('a name matches; the district name alone matches no city', () {
      expect(EventCityStep.matches(const [nainital, haldwani], 'hal').map((c) => c.name), ['Haldwani']);
      // The plan search ranks the district tier first: its cached keys must not leak into the names-only search.
      expect(TripCitySearch.filter(const [haldwani], 'nainital'), isNotEmpty);
      expect(EventCityStep.matches(const [nainital, haldwani], 'nainital').map((c) => c.name), ['Nainital']);
      expect(EventCityStep.matches(const [haldwani], 'nainital'), isEmpty);
    });

    testWidgets('typing shows one Cities group, or the no-city line; no request is sent', (tester) async {
      final r = CreateRig(OutingKind.event);
      await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: r.controller()), const Size(360, 800));
      final sent = r.server.calls.length;
      await _search(tester, 'hal');
      expect(find.text(OutingStrings.cities), findsOneWidget);
      expect(find.byKey(EventCityStep.rowKey(haldwani.cityKey)), findsOneWidget);
      expect(find.byKey(EventCityStep.rowKey(nainital.cityKey)), findsNothing);
      expect(find.text(OutingStrings.popular), findsNothing);
      await _search(tester, 'zzzz');
      expect(find.text(OutingStrings.noCityTitle), findsOneWidget);
      expect(r.server.calls.length, sent);
    });

    testWidgets('a typing slip still finds the city under Did you mean', (tester) async {
      final server = fakeServer()
        ..when('POST', OutingPaths.districtCities, (_) => envelope({
              'district': 'Nainital',
              'items': [nainital.toJson(), bhimtal.toJson()],
            }));
      final r = CreateRig(OutingKind.event, server: server);
      await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: r.controller()), const Size(360, 800));
      await _search(tester, 'bheem');
      expect(find.text(OutingStrings.didYouMean), findsOneWidget);
      expect(find.byKey(EventCityStep.rowKey(bhimtal.cityKey)), findsOneWidget);
      expect(find.byKey(EventCityStep.rowKey(nainital.cityKey)), findsNothing);
      expect(find.text(OutingStrings.noCityTitle), findsNothing);
    });

    testWidgets('the letter strip shows with two or more letters and is gone while typing', (tester) async {
      final server = fakeServer()
        ..when('POST', OutingPaths.districtCities, (_) => envelope({
              'district': 'Nainital',
              'items': [nainital.toJson(), bhimtal.toJson()],
            }));
      final r = CreateRig(OutingKind.event, server: server);
      await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: r.controller()), const Size(360, 800));
      expect(find.byKey(EventCityStep.stripKey), findsOneWidget);
      await tester.tap(find.byKey(EventCityStep.letterKey('N')));
      await tester.pumpAndSettle();
      await _search(tester, 'nain');
      expect(find.byKey(EventCityStep.stripKey), findsNothing);
    });

    test('a city outside the own district is cleared from the draft by the gate', () async {
      final r = CreateRig(OutingKind.event);
      final c = await r.ready();
      c.pickVenue(jaipur);
      expect(c.draft.value.city?.key, jaipur.cityKey);
      await c.runGate(ask: false);
      expect(c.draft.value.city, isNull);
    });
  });

  group('E1 location gate: the five states', () {
    const inside = DistrictCities(district: 'Nainital', items: [haldwani]);
    EventLocationGate gate(FakeLocation l, {DistrictCities answer = inside, OutingFailure? fail}) => EventLocationGate(
          device: l,
          district: (_) async => fail != null ? OutingErr<DistrictCities>(fail) : OutingOk(answer),
        );

    test('first visit stops at the intro; Allow asks once and lists the district cities', () async {
      final l = FakeLocation(access0: LocationAccess.notAsked);
      expect((await gate(l).check(ask: false)).state, EventGateState.intro);
      expect(l.asked, 0);
      final out = await gate(l).check(ask: true);
      expect(l.asked, 1);
      expect(out.state, EventGateState.ready);
      expect(out.cities!.items.single.name, 'Haldwani');
      expect(out.point, isNotNull);
    });

    test('denied', () async {
      expect((await gate(FakeLocation(access0: LocationAccess.notAsked, afterAsk: LocationAccess.denied)).check(ask: true)).state, EventGateState.denied);
      expect((await gate(FakeLocation(access0: LocationAccess.denied)).check(ask: false)).state, EventGateState.denied);
    });

    test('service off', () async => expect((await gate(FakeLocation(service: false)).check(ask: false)).state, EventGateState.serviceOff));

    test('no fix', () async => expect((await gate(FakeLocation(point: null)).check(ask: false)).state, EventGateState.noFix));

    test('not open here: no district, or a district with no catalog city', () async {
      expect((await gate(FakeLocation(), answer: const DistrictCities()).check(ask: false)).state, EventGateState.notOpen);
      expect((await gate(FakeLocation(), answer: const DistrictCities(district: 'Nainital')).check(ask: false)).state, EventGateState.notOpen);
    });

    test('try again (503, offline)', () async {
      expect((await gate(FakeLocation(), fail: const OutingUnavailable(OutingErrorTypes.cityCatalogUnavailable, 503)).check(ask: false)).state,
          EventGateState.tryAgain);
      expect((await gate(FakeLocation(), fail: const OutingOffline()).check(ask: false)).state, EventGateState.tryAgain);
    });
  });
}
