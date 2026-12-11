import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/app_theme.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/map_howto/pin_howto.dart';
import 'package:bakhli/features/owner_core/onboarding/owner_city_search.dart';
import 'package:bakhli/features/stay/setup/stay_onboarding_screen.dart';
import 'package:bakhli/features/taxi/setup/taxi_onboarding_screen.dart';
import 'package:bakhli/services/top_route_observer.dart';
import 'package:bakhli/utils/app_toast.dart';
import 'package:bakhli/widgets/global_location_gates.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
// ignore: depend_on_referenced_packages
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:get/get.dart';
import 'package:toastification/toastification.dart';

import '../../support/buddy_render.dart';
import '../../support/real_phone.dart';
import '../social/shared/social_test_support.dart';
import '../stay_owner/core/stay_setup_fixtures.dart' show draftJson;

// A reopened app: the owner wizard is the first page and only what main() registers exists.
class _Gps extends GeolocatorPlatform {
  int asked = 0;
  int fixes = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Stream<ServiceStatus> getServiceStatusStream() => const Stream.empty();
  @override
  Future<LocationPermission> checkPermission() async => asked == 0 ? LocationPermission.denied : LocationPermission.whileInUse;
  @override
  Future<LocationPermission> requestPermission() async {
    asked++;
    return LocationPermission.whileInUse;
  }

  @override
  Future<Position?> getLastKnownPosition({bool forceLocationManager = false}) async => null;
  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async {
    fixes++;
    return Position(latitude: 29.3919, longitude: 79.4542, timestamp: DateTime(2026), accuracy: 5, altitude: 0, altitudeAccuracy: 0, heading: 0, headingAccuracy: 0, speed: 0, speedAccuracy: 0);
  }
}

const _channels = ['dev.fluttercommunity.plus/connectivity', 'dev.fluttercommunity.plus/connectivity_status'];

late _Gps _gps;
late SocialFakeServer _server;

Map<String, dynamic> _taxiJson({bool step1 = false, bool identity = false, bool routes = false}) => {
      'id': 'o1',
      'status': 'Draft',
      'step1Done': step1,
      'routesDone': routes,
      if (step1) ...{'vehicleTypeId': 'v3', 'vehicleTypeName': 'Maruti Ertiga', 'seats': 6, 'numberPlate': 'UK04TA2231', 'contactPhone': '9876511223', 'latitude': 29.22, 'longitude': 79.51, 'cityName': 'Haldwani', 'districtName': 'Nainital'},
      'hasDrivingLicence': identity,
      'hasDateOfBirth': identity,
      if (routes) 'routes': [
        {'id': 'x', 'routeIndex': 0, 'fromName': 'Haldwani', 'fromLatitude': 29.22, 'fromLongitude': 79.51, 'toName': 'Almora', 'toLatitude': 29.6, 'toLongitude': 79.66, 'fare': 2500, 'tripType': 'OneWay'}
      ],
      'createdAt': '2026-11-01T10:00:00Z',
    };

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _open(WidgetTester t, String route) async {
  await loadRealFonts();
  DS.applyApproved();
  addTearDown(DS.debugReset);
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(392, 1600);
  addTearDown(t.view.reset);
  await t.pumpWidget(GetMaterialApp(
    theme: AppTheme.theme,
    initialRoute: route,
    getPages: [
      GetPage(name: AppRoutes.staySetup, page: () => const StayOnboardingScreen()),
      GetPage(name: AppRoutes.taxiSetup, page: () => const TaxiOnboardingScreen()),
    ],
    navigatorObservers: [TopRouteObserver()],
    builder: (_, child) => Stack(fit: StackFit.expand, children: [Positioned.fill(child: GlobalLocationGates(child: child!)), Overlay(key: AppToast.overlayKey)]),
  ));
  await _settle(t);
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(seconds: 30));
}

void _expectLocated(WidgetTester t) {
  expect(t.takeException(), isNull);
  final loc = Get.find<LocationController>();
  expect(_gps.asked, 1);
  expect(_gps.fixes, greaterThan(0));
  expect(loc.userLocation.value?.latitude, 29.3919);
  expect(find.byType(GateStatusPage), findsNothing);
}

Future<void> _tapText(WidgetTester t, String text) async {
  final f = find.textContaining(text).last;
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f, warnIfMissed: false);
  await _settle(t);
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);

  late GeolocatorPlatform real;

  void boot(String role, String path, Map<String, dynamic>? mine) {
    putSeeker(role: role, profileCompleted: false);
    _server = installServer()
      ..on('GET', path, mine)
      ..on('GET', '/stays/types', [
        {'id': 'st1', 'name': 'Homestay', 'sortOrder': 1}
      ])
      ..on('GET', '/stays/registration-types', [
        {'id': 'rt1', 'code': 'UK_HOMESTAY', 'name': 'Uttarakhand Homestay registration', 'sortOrder': 1, 'requiresOtherName': false}
      ])
      ..on('GET', '/locations/districts', [
        {'id': 'd1', 'name': 'Nainital', 'stateName': 'Uttarakhand', 'isActive': true}
      ])
      ..on('GET', '/locations/cities', [
        {'id': 'c1', 'districtId': 'd1', 'name': 'Nainital'}
      ])
      ..on('GET', '/locations/context', {
        'district': {'id': 'd1', 'name': 'Nainital', 'stateName': 'Uttarakhand', 'businessOnboardingEnabled': true},
        'cities': [
          {'id': 'c1', 'districtId': 'd1', 'name': 'Nainital'}
        ],
        'nearestCityId': 'c1',
        'cityResolved': true,
        'address': 'Mallital, Nainital, Uttarakhand',
      });
  }

  setUp(() {
    Get.reset();
    TopRouteObserver.debugReset();
    real = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = _gps = _Gps();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in _channels) {
      m.setMockMethodCallHandler(MethodChannel(c), (call) async => call.method == 'check' ? ['wifi'] : null);
    }
    m.setMockMethodCallHandler(SystemChannels.platform_views, (call) async => call.method == 'create' ? 0 : null);
    for (var i = 0; i < 40; i++) {
      m.setMockMethodCallHandler(MethodChannel('plugins.flutter.io/maplibre_gl_$i'), (call) async => null);
    }
  });

  tearDown(() {
    GeolocatorPlatform.instance = real;
    Get.reset();
    TopRouteObserver.debugReset();
  });

  final stayStages = <String, Map<String, dynamic>?>{
    'new': null,
    'details saved': draftJson(step1: true, photos: 0)..addAll({'latitude': 29.39, 'longitude': 79.45}),
    'rooms saved': draftJson(step1: true, rooms: true)..addAll({'latitude': 29.39, 'longitude': 79.45}),
    'rules saved': draftJson(step1: true, rooms: true, rules: true)..addAll({'latitude': 29.39, 'longitude': 79.45}),
  };

  for (final e in stayStages.entries) {
    testWidgets('stay reopen, ${e.key}: opens, GPS is asked and applied', (t) async {
      boot(UserRoleKeys.stayOwner, '/stays/me', e.value);
      expect(Get.isRegistered<LocationController>(), isFalse);
      await _open(t, AppRoutes.staySetup);
      _expectLocated(t);
      await _close(t);
    });
  }

  testWidgets('stay reopen, new: About, Registration, map with the GPS pin, city search, district resolved', (t) async {
    boot(UserRoleKeys.stayOwner, '/stays/me', null);
    await _open(t, AppRoutes.staySetup);
    await t.enterText(find.byType(TextField).first, 'Himalayan Home');
    await _tapText(t, 'Homestay');
    await t.tap(find.byKey(OnbBottom.buttonKey));
    await _settle(t);
    await _tapText(t, 'Select type');
    await _tapText(t, 'Uttarakhand Homestay registration');
    await t.enterText(find.byType(TextField).first, 'UK/HS/2025/0142');
    await t.tap(find.byKey(OnbBottom.buttonKey));
    await _settle(t);
    expect(find.textContaining('tap inside your district'), findsWidgets);
    expect(find.textContaining('Getting your location'), findsNothing);
    if (find.byType(PinHowTo).evaluate().isNotEmpty) await _tapText(t, PinHowTo.ok);
    toastification.dismissAll(delayForAnimation: false);
    await _settle(t);
    await t.tap(find.byType(StayCitySearchBar).last);
    await _settle(t);
    expect(t.takeException(), isNull);
    expect(find.byType(StayCitySearchSheet), findsOneWidget);
    Get.key.currentState!.pop();
    await _settle(t);
    await t.tap(find.byKey(OnbBottom.buttonKey));
    await _settle(t);
    expect(_server.calls('GET', '/locations/context'), isNotEmpty);
    expect(find.textContaining('Nainital'), findsWidgets);
    expect(find.textContaining('Mallital'), findsWidgets);
    expect(t.takeException(), isNull);
    await _close(t);
  });

  final taxiStages = <String, Map<String, dynamic>?>{
    'new': null,
    'vehicle saved': _taxiJson(step1: true),
    'driver saved': _taxiJson(step1: true, identity: true),
    'route saved': _taxiJson(step1: true, identity: true, routes: true),
  };

  for (final e in taxiStages.entries) {
    testWidgets('taxi reopen, ${e.key}: opens, GPS is asked and applied', (t) async {
      boot(UserRoleKeys.taxiDriver, '/taxis/me', e.value);
      expect(Get.isRegistered<LocationController>(), isFalse);
      await _open(t, AppRoutes.taxiSetup);
      _expectLocated(t);
      await _close(t);
    });
  }

  testWidgets('taxi reopen, driver saved: back to the base map, city search opens', (t) async {
    boot(UserRoleKeys.taxiDriver, '/taxis/me', _taxiJson(step1: true, identity: true));
    await _open(t, AppRoutes.taxiSetup);
    await t.tap(find.byIcon(Icons.chevron_left_rounded).first);
    await _settle(t);
    expect(find.textContaining('Getting your location'), findsNothing);
    if (find.byType(PinHowTo).evaluate().isNotEmpty) await _tapText(t, PinHowTo.ok);
    toastification.dismissAll(delayForAnimation: false);
    await _settle(t);
    await t.tap(find.byType(StayCitySearchBar).last);
    await _settle(t);
    expect(t.takeException(), isNull);
    expect(find.byType(StayCitySearchSheet), findsOneWidget);
    Get.key.currentState!.pop();
    await _settle(t);
    toastification.dismissAll(delayForAnimation: false);
    await _settle(t);
    await t.tap(find.byKey(OnbBottom.buttonKey));
    await _settle(t);
    expect(_server.calls('GET', '/locations/context'), isNotEmpty);
    expect(t.takeException(), isNull);
    await _close(t);
  });
}
