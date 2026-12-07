import 'dart:async';
import 'dart:convert';

import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/search/place_index_store.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/owner_core/data/owner_cache.dart';
import 'package:bakhli/features/trip/data/spot_gallery_loader.dart';
import 'package:bakhli/features/owner_core/onboarding/owner_city_search.dart';
import 'package:bakhli/features/owner_core/plan/plan_gate.dart';
import 'package:bakhli/features/stay/guest/stay_map_load_logic.dart';
import 'package:bakhli/features/stay/models/stay_detail_model.dart';
import 'package:bakhli/features/stay/models/stay_owner_model.dart';
import 'package:bakhli/features/stay/setup/stay_basic_details_screen.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:bakhli/models/location_context.dart';
import 'package:bakhli/services/api_service.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../support/owner_fakes.dart';
import 'stay_onboarding_v2_kit.dart';
import 'stay_setup_fixtures.dart';

// The map platform: records every camera move and the annotation sources so the pin can be read back.
class _FakeMap extends MapLibrePlatform {
  static final maps = <_FakeMap>[];

  final camera = <List<dynamic>>[];
  final sources = <String, Map<String, dynamic>>{};
  // Option updates and camera moves in the order the native map receives them.
  final events = <String>[];
  bool _created = false;

  @override
  Future<void> initPlatform(int id) async {}

  @override
  Widget buildView(Map<String, dynamic> creationParams, OnPlatformViewCreatedCallback onPlatformViewCreated, Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers) {
    if (!_created) {
      _created = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        onPlatformViewCreated(0);
        await Future<void>.delayed(Duration.zero);
        onMapStyleLoadedPlatform(null);
      });
    }
    return const SizedBox.expand();
  }

  @override
  Future<CameraPosition?> updateMapOptions(Map<String, dynamic> optionsUpdate) async {
    if (optionsUpdate.containsKey('cameraTargetBounds')) events.add('bounds');
    return null;
  }

  @override
  Future<bool?> animateCamera(CameraUpdate cameraUpdate, {Duration? duration}) async {
    camera.add(cameraUpdate.toJson() as List<dynamic>);
    events.add('fly');
    return true;
  }

  @override
  Future<bool?> moveCamera(CameraUpdate cameraUpdate) async {
    camera.add(cameraUpdate.toJson() as List<dynamic>);
    return true;
  }

  @override
  Future<void> addGeoJsonSource(String sourceId, Map<String, dynamic> geojson, {String? promoteId}) async => sources[sourceId] = geojson;

  @override
  Future<void> setGeoJsonSource(String sourceId, Map<String, dynamic> geojson) async => sources[sourceId] = geojson;

  @override
  // ignore: must_call_super
  void dispose() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();

  List<LatLng> get pins => [
        for (final s in sources.values)
          for (final f in (s['features'] as List? ?? const []))
            if ((f as Map)['properties']?['iconImage'] == 'location_pin')
              LatLng((f['geometry']['coordinates'][1] as num).toDouble(), (f['geometry']['coordinates'][0] as num).toDouble()),
      ];
}

class _Loc extends ObLocation {
  String address = 'Naina Devi Temple, Mall Road, Mallital, Nainital, Uttarakhand';

  @override
  Future<LocationContext> resolveDistrictAt(double lat, double lng, {bool includeAddress = false}) async {
    resolves++;
    return LocationContext(
      district: DistrictModel(id: 'd1', name: 'Nainital', stateName: 'Uttarakhand', businessOnboardingEnabled: true),
      nearestCity: CityModel(id: 'c1', districtId: 'd1', name: 'Nainital'),
      address: address,
    );
  }
}

// The pin bitmap is rasterised by the engine, which fake time never completes.
Future<void> _mapReady(WidgetTester t) async {
  await obSettle(t);
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
  await obSettle(t);
}

const _me = LatLng(29.3919, 79.4542);
const _inside = LatLng(29.3950, 79.4600);
const _outside = LatLng(30.3165, 78.0322);

// A square around Nainital; Dehradun is outside it.
const _boundary = {
  'type': 'FeatureCollection',
  'features': [
    {
      'type': 'Feature',
      'properties': <String, dynamic>{},
      'geometry': {
        'type': 'Polygon',
        'coordinates': [
          [
            [79.2, 29.2],
            [79.7, 29.2],
            [79.7, 29.6],
            [79.2, 29.6],
            [79.2, 29.2],
          ]
        ]
      }
    }
  ]
};

Completer<void>? _boundaryGate;

final _boundaryAnswer = InterceptorsWrapper(onRequest: (o, h) async {
  if (o.path.endsWith('/boundary')) {
    await _boundaryGate?.future;
    return h.resolve(Response(requestOptions: o, statusCode: 200, data: {'data': _boundary}));
  }
  h.next(o);
});

TripCityModel _city(int key, String name, LatLng at) =>
    TripCityModel(cityKey: key, name: name, districtName: 'Nainital', stateName: 'Uttarakhand', latitude: at.latitude, longitude: at.longitude);

void _seedCities() {
  Get.delete<TripCityCatalog>(force: true);
  Get.put<TripCityCatalog>(TripCityCatalog()..seedForTest([_city(1, 'Tallital Bus Stand', _inside), _city(2, 'Clock Tower', _outside)]), permanent: true);
}

_Loc _loc() {
  Get.delete<LocationController>(force: true);
  final loc = Get.put<LocationController>(_Loc()) as _Loc;
  loc.userLocation.value = _me;
  loc.selectedDistrict.value = DistrictModel(id: 'd1', name: 'Nainital', stateName: 'Uttarakhand', businessOnboardingEnabled: true);
  return loc;
}

double _zoom(WidgetTester t, double km) => StayMapRules.zoomForRadius(km, _me.latitude, MediaQuery.sizeOf(t.element(find.byType(MapLibreMap))).width);

dynamic _screen(WidgetTester t) => t.state(find.byType(StayBasicDetailsScreen));

TextEditingController _field(WidgetTester t, String key) =>
    t.widget<TextField>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(TextField))).controller!;

Future<_Loc> _openPin(WidgetTester t, {bool gps = true}) async {
  obSetup(null);
  _seedCities();
  final loc = _loc();
  if (!gps) loc.userLocation.value = null;
  await obOpen(t, size: const Size(360, 800), textScale: 1);
  await obFillAbout(t);
  await obTapCta(t);
  await obFillRegistration(t);
  await obTapCta(t);
  await _mapReady(t);
  return loc;
}

Future<void> _search(WidgetTester t, String name) async {
  await _mapReady(t);
  await t.tap(find.byType(StayCitySearchBar));
  await obSettle(t);
  await t.enterText(find.descendant(of: find.byType(StayCitySearchSheet), matching: find.byType(TextField)), name);
  await t.pump(const Duration(milliseconds: 600));
  await obSettle(t);
  await t.tap(find.descendant(of: find.byType(StayCitySearchSheet), matching: find.text(name)).last);
  await obSettle(t);
}

void main() {
  late MapLibrePlatform Function() realMap;

  setUpAll(() async {
    await initTestStorage('stay_pin_search_test');
    realMap = MapLibrePlatform.createInstance;
    ApiService.init();
  });
  setUp(() {
    OwnerCache.clearAll();
    _boundaryGate = null;
    _FakeMap.maps.clear();
    MapLibrePlatform.createInstance = () {
      final m = _FakeMap();
      _FakeMap.maps.add(m);
      return m;
    };
    ApiService.dio.interceptors.insert(0, _boundaryAnswer);
    PlaceIndexStore.instance = PlaceIndexStore(box: MemoryOutingBox(), fetch: (_) async => const PlaceIndexAnswer(status: 200));
  });
  tearDown(() {
    MapLibrePlatform.createInstance = realMap;
    ApiService.dio.interceptors.remove(_boundaryAnswer);
    PlanGate.debugPlan = null;
    Get.delete<TripCityCatalog>(force: true);
    obTearDown();
    resetOwnerTestState();
  });

  testWidgets('the map opens on the pin at about 1 km, stops at about 5 km and never fits the whole district', (t) async {
    await _openPin(t);
    final map = t.widget<MapLibreMap>(find.byType(MapLibreMap));
    expect(map.initialCameraPosition!.target, _me);
    expect(map.initialCameraPosition!.zoom, closeTo(_zoom(t, 1), 0.001));
    expect(map.minMaxZoomPreference.minZoom, closeTo(_zoom(t, 5), 0.001));
    expect(_zoom(t, 1) - _zoom(t, 5), closeTo(2.32, 0.01));
    final fake = _FakeMap.maps.single;
    expect(fake.sources.keys, contains('district-boundary-source'));
    expect(fake.camera.where((c) => c.first == 'newLatLngBounds'), isEmpty);
    for (final c in fake.camera) {
      expect(c, ['newLatLngZoom', _me.toJson(), _zoom(t, 1)]);
    }
    await obClose(t);
  });

  testWidgets('a searched place takes the pin and the camera there and is resolved again', (t) async {
    final loc = await _openPin(t);
    final fake = _FakeMap.maps.single;
    final before = loc.resolves;
    fake.camera.clear();
    loc.address = 'Tallital Bus Stand, Tallital, Nainital, Uttarakhand';
    await _search(t, 'Tallital Bus Stand');
    final pin = _screen(t).selectedLocation as LatLng;
    expect(pin.latitude, closeTo(_inside.latitude, 1e-6));
    expect(pin.longitude, closeTo(_inside.longitude, 1e-6));
    expect(fake.pins.single.latitude, closeTo(_inside.latitude, 1e-6));
    expect(fake.camera.last.first, 'newLatLngZoom');
    expect((fake.camera.last[1] as List).first, closeTo(_inside.latitude, 1e-6));
    expect(fake.camera.last[2], closeTo(_zoom(t, 1), 0.001));
    expect(loc.resolves, before + 1);
    expect(find.text('Tallital Bus Stand'), findsOneWidget);
    expect(find.text('Tallital Bus Stand, Tallital, Nainital'), findsOneWidget);
    await obClose(t);
  });

  // The native map answers a bounds update by jumping, which ends a running flight and still reports success.
  testWidgets('a pick never sends the unchanged district bounds again', (t) async {
    final loc = await _openPin(t);
    final fake = _FakeMap.maps.single;
    expect(fake.events, contains('bounds'));
    fake.events.clear();
    loc.address = 'Tallital Bus Stand, Tallital, Nainital, Uttarakhand';
    await _search(t, 'Tallital Bus Stand');
    expect(fake.events, contains('fly'));
    expect(fake.events, isNot(contains('bounds')));
    await obClose(t);
  });

  testWidgets('district bounds that arrive after a pick are followed by the flight to the pick again', (t) async {
    _boundaryGate = Completer<void>();
    await _openPin(t);
    final fake = _FakeMap.maps.single;
    await _search(t, 'Tallital Bus Stand');
    expect(fake.events, isNot(contains('bounds')));
    fake.events.clear();
    fake.camera.clear();
    _boundaryGate!.complete();
    await _mapReady(t);
    expect(fake.events, contains('bounds'));
    expect(fake.events.lastIndexOf('fly'), greaterThan(fake.events.lastIndexOf('bounds')));
    expect((fake.camera.last[1] as List).first, closeTo(_inside.latitude, 1e-6));
    await obClose(t);
  });

  testWidgets('a search before the first GPS fix: the map appears once GPS arrives, on the picked place', (t) async {
    final loc = await _openPin(t, gps: false);
    expect(find.byType(MapLibreMap), findsNothing);
    await _search(t, 'Tallital Bus Stand');
    loc.userLocation.value = _me;
    await _mapReady(t);
    expect(find.byType(MapLibreMap), findsOneWidget);
    expect((_screen(t).selectedLocation as LatLng).latitude, closeTo(_inside.latitude, 1e-6));
    final fake = _FakeMap.maps.single;
    expect((fake.camera.last[1] as List).first, closeTo(_inside.latitude, 1e-6));
    await obClose(t);
  });

  testWidgets('a place picked before the district was known is dropped when the district turns out not to hold it', (t) async {
    obSetup(null);
    _seedCities();
    final loc = _loc();
    loc.userLocation.value = null;
    loc.selectedDistrict.value = null;
    await obOpen(t, size: const Size(360, 800), textScale: 1);
    await obFillAbout(t);
    await obTapCta(t);
    await obFillRegistration(t);
    await obTapCta(t);
    await _mapReady(t);
    await _search(t, 'Clock Tower');
    expect(_screen(t).selectedLocation, _outside);
    loc.userLocation.value = _me;
    loc.selectedDistrict.value = DistrictModel(id: 'd1', name: 'Nainital', stateName: 'Uttarakhand', businessOnboardingEnabled: true);
    await _mapReady(t);
    expect(find.text('You can only pin within Nainital district'), findsOneWidget);
    expect(_screen(t).selectedLocation, _me);
    final fake = _FakeMap.maps.single;
    expect(fake.pins.single.latitude, closeTo(_me.latitude, 1e-6));
    expect((fake.camera.last[1] as List).first, closeTo(_me.latitude, 1e-6));
    expect(find.text('Search city or place'), findsOneWidget);
    expect(find.text('Clock Tower'), findsNothing);
    await obClose(t);
  });

  testWidgets('a far place picked while the boundary is still loading is dropped when it arrives', (t) async {
    _boundaryGate = Completer<void>();
    await _openPin(t);
    await _search(t, 'Clock Tower');
    expect(_screen(t).selectedLocation, _outside);
    _boundaryGate!.complete();
    await _mapReady(t);
    expect(find.text('You can only pin within Nainital district'), findsOneWidget);
    expect(_screen(t).selectedLocation, _me);
    expect(find.text('Search city or place'), findsOneWidget);
    await obClose(t);
  });

  testWidgets('coming back to the app moves only an untouched pin, and says so only then', (t) async {
    const notice = 'Your location may have changed — please recheck your pin.';
    Future<void> toastGone() async {
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(seconds: 1));
      }
    }

    final loc = await _openPin(t);
    const moved = LatLng(29.3800, 79.4400);
    loc.userLocation.value = moved;
    loc.resumeLocationRefreshedTrigger.value++;
    await obSettle(t);
    expect(_screen(t).selectedLocation, moved);
    expect(find.text(notice), findsOneWidget);
    await toastGone();

    await _search(t, 'Tallital Bus Stand');
    await obTapCta(t);
    expect(find.text('Landmark *'), findsOneWidget);
    loc.userLocation.value = _me;
    loc.resumeLocationRefreshedTrigger.value++;
    await obSettle(t);
    expect((_screen(t).selectedLocation as LatLng).latitude, closeTo(_inside.latitude, 1e-6));
    expect(find.text(notice), findsNothing);
    expect(find.text('Landmark *'), findsOneWidget, reason: 'the owner stays on the page they were on');
    await obClose(t);
  });

  testWidgets('the city search lists only the cities of the district', (t) async {
    await _openPin(t);
    await _mapReady(t);
    await t.tap(find.byType(StayCitySearchBar));
    await obSettle(t);
    final sheet = find.byType(StayCitySearchSheet);
    expect(find.descendant(of: sheet, matching: find.text('Tallital Bus Stand')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Clock Tower')), findsNothing);
    await t.enterText(find.descendant(of: sheet, matching: find.byType(TextField)), 'Clock');
    await obSettle(t);
    expect(find.descendant(of: sheet, matching: find.text(StayCitySearchStrings.noCityMatch('Clock'))), findsOneWidget);
    await obClose(t);
  });

  testWidgets('a place of a district city is found and takes the pin to the place itself', (t) async {
    const spot = LatLng(29.3990, 79.4610);
    PlaceIndexStore.instance = PlaceIndexStore(
        box: MemoryOutingBox(),
        fetch: (_) async => PlaceIndexAnswer(status: 200, bytes: utf8.encode('{"version":"t","spots":[["Snow View Point",1,"Viewpoint","s1"]]}')));
    StayCitySearchSheet.spotDetail = (cityKey, spotId) async => SpotDetail.fromJson({'id': spotId, 'name': 'Snow View Point', 'latitude': spot.latitude, 'longitude': spot.longitude});
    await _openPin(t);
    await _search(t, 'Snow View Point');
    expect((_screen(t).selectedLocation as LatLng).latitude, closeTo(spot.latitude, 1e-6));
    expect(find.text('Snow View Point'), findsOneWidget);
    await obClose(t);
  });

  testWidgets('Landmark and Address fill from the pin; typed text stays, an emptied field fills again', (t) async {
    final loc = await _openPin(t);
    await obTapCta(t);
    expect(find.text('Landmark *'), findsOneWidget);
    expect(t.getTopLeft(find.text('Landmark *')).dy, lessThan(t.getTopLeft(find.text('Address *')).dy));
    expect(_field(t, 'stay-ob-landmark').text, 'Naina Devi Temple');
    expect(_field(t, 'stay-ob-address').text, 'Naina Devi Temple, Mall Road, Mallital');

    await t.enterText(find.byKey(const ValueKey('stay-ob-landmark')), 'Behind the post office');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.tap(find.byIcon(Icons.chevron_left_rounded));
    await obSettle(t);
    loc.address = '12, Tallital Bus Stand, Tallital, Nainital';
    await _search(t, 'Tallital Bus Stand');
    await obTapCta(t);
    expect(_field(t, 'stay-ob-landmark').text, 'Behind the post office');
    expect(_field(t, 'stay-ob-address').text, '12, Tallital Bus Stand, Tallital', reason: 'an untouched address follows the pin');

    await t.enterText(find.byKey(const ValueKey('stay-ob-landmark')), '');
    await t.enterText(find.byKey(const ValueKey('stay-ob-address')), 'House 4, upper lane');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.tap(find.byIcon(Icons.chevron_left_rounded));
    await obSettle(t);
    await _search(t, 'Tallital Bus Stand');
    await obTapCta(t);
    expect(_field(t, 'stay-ob-landmark').text, 'Tallital Bus Stand', reason: 'a bare house number is not a landmark');
    expect(_field(t, 'stay-ob-address').text, 'House 4, upper lane');
    await obClose(t);
  });

  testWidgets('Landmark is required: empty disables Next, one letter and a phone number are refused', (t) async {
    await _openPin(t);
    await obTapCta(t);
    await t.enterText(find.byKey(const ValueKey('stay-ob-landmark')), '  ');
    await t.pump();
    expect(obCtaButton(t).enabled, isFalse);
    await t.enterText(find.byKey(const ValueKey('stay-ob-landmark')), 'A');
    await t.pump();
    await obTapCta(t);
    await obToastShown(t, 'Landmark must be 2 to 120 characters');
    await t.enterText(find.byKey(const ValueKey('stay-ob-landmark')), 'Call 9876543210');
    await t.pump();
    await obTapCta(t);
    await obToastShown(t, 'Do not add phone numbers.');
    expect(find.text('Stay address'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('stay-ob-landmark')), 'Near the lake');
    await t.pump();
    await obTapCta(t);
    expect(find.text('Stay photos'), findsOneWidget);
    await obClose(t);
  });

  testWidgets('a saved stay keeps its landmark and address and saves them', (t) async {
    final json = draftJson(step1: true)
      ..['latitude'] = _me.latitude
      ..['longitude'] = _me.longitude
      ..['address'] = 'Saved address'
      ..['landmark'] = 'Saved landmark';
    setupFor(StayOwnerModel.fromJson(json));
    obSetup(StayOwnerModel.fromJson(json));
    _loc();
    DS.applyApproved();
    addTearDown(DS.debugReset);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 1800);
    addTearDown(t.view.reset);
    await t.pumpWidget(const GetMaterialApp(home: Scaffold(body: Text('below'))));
    Get.to<void>(() => const StayBasicDetailsScreen(), arguments: {'section': 'location'});
    await obSettle(t);
    expect(find.text('Saved landmark'), findsOneWidget);
    expect(find.text('Saved address'), findsOneWidget);
    await t.tap(find.text('Next: Photos'));
    await obSettle(t);
    await t.tap(find.text('Save'));
    await obSettle(t);
    expect(FakeStayRepo.last!.lastBasic!['landmark'], 'Saved landmark');
    expect(FakeStayRepo.last!.lastBasic!['address'], 'Saved address');
    await obClose(t);
  });

  test('landmark is read for the owner and the traveller; an old server without it reads null', () {
    expect(StayOwnerModel.fromJson(draftJson(step1: true)..['landmark'] = 'Near the lake').landmark, 'Near the lake');
    expect(StayOwnerModel.fromJson(draftJson(step1: true)).landmark, isNull);
    expect(StayDetailModel.fromJson({'id': 's1', 'landmark': 'Near the lake'}).landmark, 'Near the lake');
    expect(StayDetailModel.fromJson({'id': 's1'}).landmark, isNull);
  });
}
