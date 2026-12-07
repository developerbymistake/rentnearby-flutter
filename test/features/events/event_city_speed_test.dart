import 'package:bakhli/features/events/event_city_step.dart';
import 'package:bakhli/features/events/event_location_gate.dart';
import 'package:bakhli/features/outings/create/outing_create_screen.dart';
import 'package:bakhli/features/outings/create/steps/city_step.dart';
import 'package:bakhli/features/outings/create/steps/name_step.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
// ignore: depend_on_referenced_packages
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:get/get.dart';

import '../../support/five_sizes.dart';
import '../outings/create/create_test_kit.dart';
import '../outings/data/fake_outing_transport.dart';

Position _pos({required Duration age, double accuracy = 20, double lat = 29.39}) => Position(
      latitude: lat,
      longitude: 79.45,
      timestamp: DateTime.now().toUtc().subtract(age),
      accuracy: accuracy,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

class _Geo extends GeolocatorPlatform {
  _Geo({this.known, this.knownThrows = false});

  final Position? known;
  final bool knownThrows;
  int fresh = 0;

  @override
  Future<Position?> getLastKnownPosition({bool forceLocationManager = false}) async => knownThrows ? throw Exception('unsupported') : known;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async {
    fresh++;
    return _pos(age: Duration.zero, lat: 30);
  }
}

List<TripCityModel> _district(int n, {String? longName}) => [
      for (var i = 0; i < n; i++)
        TripCityModel(cityKey: 1000 + i, name: '${String.fromCharCode(65 + i % 26)}village $i', stateName: 'Uttarakhand', latitude: 29 + i / 1000, longitude: 79.4),
      if (longName != null) TripCityModel(cityKey: 9999, name: longName, stateName: 'Uttarakhand', latitude: 31, longitude: 79.4),
    ];

CreateRig _rig(List<TripCityModel> cities, {String district = 'Nainital'}) => CreateRig(
      OutingKind.event,
      server: fakeServer()..when('POST', OutingPaths.districtCities, (_) => envelope({'district': district, 'items': [for (final c in cities) c.toJson()]})),
    );

Widget _screen(CreateRig r) => OutingCreateScreen(kind: OutingKind.event, controller: r.controller());

Finder get _list => find.descendant(of: find.byKey(EventCityStep.listKey), matching: find.byType(Scrollable)).first;

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  group('the fix the phone already holds is used before a new one', () {
    late GeolocatorPlatform real;
    setUp(() => real = GeolocatorPlatform.instance);
    tearDown(() => GeolocatorPlatform.instance = real);

    Future<(GeoPoint?, int)> read(_Geo geo) async {
      GeolocatorPlatform.instance = geo;
      final p = await const GeolocatorLocation().currentPoint(EventLocationGate.fixTimeout);
      return (p, geo.fresh);
    }

    test('a recent fix answers at once, no new fix is asked', () async {
      final (p, fresh) = await read(_Geo(known: _pos(age: const Duration(minutes: 2))));
      expect(p!.latitude, 29.39);
      expect(fresh, 0);
    });

    test('an old, a loose, a missing or an unreadable one waits for a new fix', () async {
      for (final geo in [
        _Geo(known: _pos(age: const Duration(minutes: 6))),
        _Geo(known: _pos(age: Duration.zero, accuracy: 900)),
        _Geo(),
        _Geo(knownThrows: true),
      ]) {
        final (p, fresh) = await read(geo);
        expect(p!.latitude, 30);
        expect(fresh, 1);
      }
    });

    test('limits: 5 minutes either way of the clock, 500 m', () {
      final now = DateTime.now();
      bool ok(Duration age, [double acc = 20]) => GeolocatorLocation.usableKnown(_pos(age: age, accuracy: acc), now);
      expect(ok(const Duration(minutes: 4)), isTrue);
      expect(ok(const Duration(minutes: -4)), isTrue);
      expect(ok(const Duration(minutes: -6)), isFalse);
      expect(ok(Duration.zero, 500), isTrue);
      expect(ok(Duration.zero, 501), isFalse);
      expect(GeolocatorLocation.usableKnown(null, now), isFalse);
    });
  });

  group('a big district list', () {
    testWidgets('only the rows near the screen are built', (tester) async {
      await pumpAtSize(tester, _screen(_rig(_district(300))), const Size(360, 800));
      final built = find.byType(CityRow, skipOffstage: false).evaluate().length;
      expect(built, lessThan(60), reason: '303 rows in the list, built $built');
      expect(find.byKey(EventCityStep.rowKey(1000 + 25)), findsNothing);
    });

    testWidgets('a letter far down is reached in one tap, again back up, and its city can be picked', (tester) async {
      await pumpAtSize(tester, _screen(_rig(_district(300))), const Size(360, 800));
      Future<void> jump(String l) async {
        await tester.tap(find.byKey(EventCityStep.letterKey(l)));
        await tester.pumpAndSettle();
      }

      void atTop(String l) {
        final view = tester.getRect(find.byKey(EventCityStep.listKey));
        final y = tester.getRect(find.descendant(of: find.byKey(EventCityStep.listKey), matching: find.text(l))).top;
        expect(y - view.top, inInclusiveRange(0, view.height * 0.1), reason: 'letter $l at the top');
      }

      await jump('T');
      atTop('T');
      await jump('C');
      atTop('C');
      await jump('T');
      atTop('T');
      final first = find.byKey(EventCityStep.rowKey(1000 + 123));
      expect(first, findsOneWidget, reason: 'Tvillage 123 is the first T');
      await tester.tap(first);
      await tester.pumpAndSettle();
      expect(find.byKey(NameStep.fieldKey), findsOneWidget);
    });

    testWidgets('a long name makes only its own row taller', (tester) async {
      final cities = _district(30, longName: 'Avillage Mahadev Talla Ramgarh Malla Khurd');
      await pumpAtSize(tester, _screen(_rig(cities)), const Size(360, 800));
      final normal = tester.getSize(find.byKey(EventCityStep.nearKey(1029))).height;
      await tester.tap(find.byKey(EventCityStep.letterKey('A')));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(EventCityStep.rowKey(1000))).height, normal);
      expect(tester.getSize(find.byKey(EventCityStep.rowKey(9999))).height, greaterThan(normal));
    });

    testWidgets('the jump still lands with wrapped names on the way, small phone and big text', (tester) async {
      final cities = [
        ..._district(150),
        for (var i = 0; i < 26; i += 2)
          TripCityModel(cityKey: 5000 + i, name: '${String.fromCharCode(65 + i)} Mahadev Talla Ramgarh Malla Khurd', stateName: 'Uttarakhand', latitude: 31, longitude: 79.4),
      ];
      await pumpAtSize(tester, _screen(_rig(cities)), const Size(320, 640), textScale: 1.3);
      for (final l in ['T', 'C', 'Z', 'A', 'M']) {
        await tester.tap(find.byKey(EventCityStep.letterKey(l)));
        await tester.pumpAndSettle();
        final view = tester.getRect(find.byKey(EventCityStep.listKey));
        final y = tester.getRect(find.descendant(of: find.byKey(EventCityStep.listKey), matching: find.text(l))).top;
        final end = tester.state<ScrollableState>(_list).position;
        if (end.pixels < end.maxScrollExtent - 1) expect(y - view.top, inInclusiveRange(0, view.height * 0.1), reason: 'letter $l at the top');
        expect(tester.takeException(), isNull);
      }
    });

    for (final size in const [Size(320, 568), Size(360, 800), Size(411, 891)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('a long name and a long district never clip, top to bottom, at ${sizeLabel(size)} @$scale', (tester) async {
          final r = _rig(_district(40, longName: 'Bhimeshwar Mahadev Talla Ramgarh Malla Khurd'), district: 'Udham Singh Nagar');
          await pumpAtSize(tester, _screen(r), size, textScale: scale);
          expect(tester.takeException(), isNull);
          await tester.scrollUntilVisible(find.byKey(EventCityStep.rowKey(9999)), 200, scrollable: _list);
          expect(tester.takeException(), isNull);
          for (var i = 0; i < 40; i++) {
            await tester.drag(_list, const Offset(0, -300));
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
        });
      }
    }

    testWidgets('typing keeps the same search box and its focus; results are lazy too', (tester) async {
      await pumpAtSize(tester, _screen(_rig(_district(300))), const Size(360, 800));
      await tester.showKeyboard(find.byKey(EventCityStep.searchKey));
      final box = tester.element(find.byKey(EventCityStep.searchKey));
      tester.testTextInput.enterText('village');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(find.text(OutingStrings.cities), findsOneWidget);
      expect(tester.element(find.byKey(EventCityStep.searchKey)), same(box));
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(find.byType(CityRow, skipOffstage: false).evaluate().length, lessThan(20));
    });
  });
}
