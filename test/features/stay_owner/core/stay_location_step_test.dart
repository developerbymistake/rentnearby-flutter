import 'package:bakhli/config/app_theme.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/owner_core/data/owner_cache.dart';
import 'package:bakhli/features/owner_core/plan/plan_gate.dart';
import 'package:bakhli/features/stay/setup/stay_basic_details_screen.dart';
import 'package:bakhli/features/owner_core/onboarding/owner_city_search.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:bakhli/models/location_context.dart';
import 'package:bakhli/utils/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;

import '../../../support/owner_fakes.dart';
import 'stay_setup_fixtures.dart';

class _Loc extends FakeLocation {
  int resolves = 0;
  @override
  Future<LocationContext> resolveDistrictAt(double lat, double lng, {bool includeAddress = false}) async {
    resolves++;
    return LocationContext(
      district: DistrictModel(id: 'd1', name: 'Bageshwar', stateName: 'Uttarakhand', businessOnboardingEnabled: true),
      nearestCity: CityModel(id: 'c1', districtId: 'd1', name: 'Kausani'),
      address: 'Near Anasakti Ashram, Kausani, Bageshwar, Uttarakhand',
    );
  }

  @override
  Future<List<CityModel>> loadCitiesForDistrict(String districtId, {bool forceRefresh = false}) async => const [];
}

class _FlakyCatalog extends TripCityCatalog {
  bool fail = true;
  @override
  Future<List<TripCityModel>> load({bool force = false}) async {
    if (fail) throw Exception('offline');
    seedForTest(_cities);
    return _cities;
  }
}

const _cities = [
  TripCityModel(cityKey: 1, name: 'Kausani', districtName: 'Bageshwar', stateName: 'Uttarakhand', latitude: 29.84, longitude: 79.6),
  TripCityModel(cityKey: 2, name: 'Bageshwar', districtName: 'Bageshwar', stateName: 'Uttarakhand', latitude: 29.83, longitude: 79.77),
  TripCityModel(cityKey: 3, name: 'Kanda', districtName: 'Bageshwar', stateName: 'Uttarakhand', latitude: 29.8, longitude: 79.9, status: TripCityStatus.notReady),
];

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
}

void _mockMap() {
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(SystemChannels.platform_views, (call) async => call.method == 'create' ? 0 : null);
  for (var i = 0; i < 40; i++) {
    m.setMockMethodCallHandler(MethodChannel('plugins.flutter.io/maplibre_gl_$i'), (call) async => null);
  }
}

_Loc _setup() {
  setupFor(stayModel(draftJson(step1: true)));
  _mockMap();
  Get.delete<LocationController>(force: true);
  final loc = Get.put<LocationController>(_Loc()) as _Loc;
  loc.userLocation.value = const LatLng(29.83812, 79.62044);
  Get.put<TripCityCatalog>(TripCityCatalog()..seedForTest(_cities), permanent: true);
  return loc;
}

Future<void> _pumpApp(WidgetTester t, Widget home) async {
  final view = t.view;
  view.devicePixelRatio = 1;
  view.physicalSize = const Size(360, 1800);
  addTearDown(() {
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });
  await t.pumpWidget(GetMaterialApp(
    theme: AppTheme.theme,
    home: home,
    builder: (context, c) => Stack(fit: StackFit.expand, children: [Positioned.fill(child: c!), Overlay(key: AppToast.overlayKey)]),
  ));
  await _settle(t);
}

Future<void> _openLocation(WidgetTester t) async {
  await _pumpApp(t, const Scaffold(body: Text('below')));
  Get.to<void>(() => const StayBasicDetailsScreen(), arguments: {'section': 'location'});
  await _settle(t);
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(seconds: 15));
}

FormFooter _footer(WidgetTester t) => t.widget<FormFooter>(find.byType(FormFooter));

void main() {
  setUpAll(() => initTestStorage('stay_location_step_test'));
  setUp(OwnerCache.clearAll);
  tearDown(() {
    PlanGate.debugPlan = null;
    Get.delete<TripCityCatalog>(force: true);
    resetOwnerTestState();
  });

  testWidgets('map pin and address are one step; the district resolves on entry; Next goes to photos', (t) async {
    final loc = _setup();
    await _openLocation(t);
    expect(find.text('Step 1 of 3'), findsOneWidget);
    expect(find.text('Pin Your Location'), findsOneWidget);
    expect(find.text('District & City'), findsOneWidget);
    expect(find.text('Search city'), findsOneWidget);
    expect(loc.resolves, 1);
    expect(find.text('Bageshwar'), findsOneWidget);
    expect(find.text('Kausani'), findsOneWidget);
    expect(find.text('Near Anasakti Ashram, Kausani, Bageshwar'), findsOneWidget);
    expect(_footer(t).primaryLabel, 'Next: Photos');
    expect(_footer(t).onPrimary, isNotNull);
    expect(find.text('Next: Address'), findsNothing);

    await t.tap(find.text('Next: Photos'));
    await _settle(t);
    expect(find.text('Stay Photos'), findsOneWidget);
    expect(find.text('District & City'), findsNothing);
    expect(_footer(t).primaryLabel, 'Save');
    expect(loc.resolves, 1);

    await t.tap(find.text('Back'));
    await _settle(t);
    expect(find.text('District & City'), findsOneWidget);
    expect(loc.resolves, 1);
    await _close(t);
  });

  testWidgets('an empty address keeps Next disabled on the merged step', (t) async {
    _setup();
    await _openLocation(t);
    final field = find.byType(TextField).last;
    await t.enterText(field, '');
    await t.pump();
    expect(_footer(t).onPrimary, isNull);
    await t.enterText(field, 'Main road');
    await t.pump();
    expect(_footer(t).onPrimary, isNotNull);
    await _close(t);
  });

  testWidgets('city search over the map lists only ready cities and shows the pick', (t) async {
    _setup();
    await _openLocation(t);
    await t.tap(find.text('Search city'));
    await _settle(t);
    expect(find.text('Find your city'), findsOneWidget);
    expect(find.byKey(const ValueKey('stay_city_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('stay_city_2')), findsOneWidget);
    expect(find.byKey(const ValueKey('stay_city_3')), findsNothing);
    await t.enterText(find.descendant(of: find.byType(SheetSearchField), matching: find.byType(TextField)), 'kaus');
    await t.pump();
    expect(find.byKey(const ValueKey('stay_city_2')), findsNothing);
    await t.tap(find.byKey(const ValueKey('stay_city_1')));
    await _settle(t);
    expect(find.text('Find your city'), findsNothing);
    expect(find.text('Kausani'), findsNWidgets(2));
    expect(find.text('District & City'), findsOneWidget);
    await _close(t);
  });

  testWidgets('city search keeps only cities inside the pin area', (t) async {
    setupFor(null);
    final catalog = TripCityCatalog()..seedForTest(_cities);
    await _pumpApp(t, Scaffold(body: StayCitySearchSheet(catalog: catalog, allow: (c) => c.cityKey != 2)));
    expect(find.byKey(const ValueKey('stay_city_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('stay_city_2')), findsNothing);
    await _close(t);

    await _pumpApp(t, Scaffold(body: StayCitySearchSheet(catalog: catalog, allow: (_) => false)));
    expect(find.text('No cities in your district yet'), findsOneWidget);
    await _close(t);
  });

  testWidgets('the district filter runs before the search cap', (t) async {
    setupFor(null);
    final many = [
      for (var i = 0; i < TripCityCatalog.searchCap + 5; i++)
        TripCityModel(cityKey: 100 + i, name: 'Almora $i', districtName: 'Almora', stateName: 'Uttarakhand', latitude: 29.6, longitude: 79.6),
      const TripCityModel(cityKey: 999, name: 'Ayarpata', districtName: 'Bageshwar', stateName: 'Uttarakhand', latitude: 29.8, longitude: 79.7),
    ];
    final catalog = TripCityCatalog()..seedForTest(many);
    await _pumpApp(t, Scaffold(body: StayCitySearchSheet(catalog: catalog, allow: (c) => c.cityKey == 999)));
    await t.enterText(find.descendant(of: find.byType(SheetSearchField), matching: find.byType(TextField)), 'a');
    await t.pump();
    expect(find.byKey(const ValueKey('stay_city_999')), findsOneWidget);
    await _close(t);
  });

  testWidgets('merged step fits 300 wide at text scale 1.3', (t) async {
    _setup();
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await _pumpApp(t, const Scaffold(body: Text('below')));
    t.view.physicalSize = const Size(300, 1800);
    Get.to<void>(() => const StayBasicDetailsScreen(), arguments: {'section': 'location'});
    await _settle(t);
    expect(find.text('Search city'), findsOneWidget);
    expect(find.text('District & City'), findsOneWidget);
    expect(t.takeException(), isNull);
    await _close(t);
  });

  testWidgets('city search failure shows Could not load cities with Retry', (t) async {
    setupFor(null);
    final catalog = _FlakyCatalog();
    await _pumpApp(t, Scaffold(body: StayCitySearchSheet(catalog: catalog)));
    expect(find.text('Could not load cities'), findsOneWidget);
    catalog.fail = false;
    await t.tap(find.text('Retry'));
    await _settle(t);
    expect(find.text('Could not load cities'), findsNothing);
    expect(find.byKey(const ValueKey('stay_city_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('stay_city_3')), findsNothing);
    await _close(t);
  });
}
