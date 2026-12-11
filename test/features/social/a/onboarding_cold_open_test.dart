import 'dart:async';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_steps.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:bakhli/screens/onboarding_screen.dart';
import 'package:bakhli/services/top_route_observer.dart';
import 'package:bakhli/design/extra/gate_kit.dart';
import 'package:bakhli/widgets/global_location_gates.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
// ignore: depend_on_referenced_packages
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/real_phone.dart';
import '../shared/social_test_support.dart';

// A reopened app: this is the first page, no role page ran and nothing registered the location.
class _GpsOff extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => false;

  @override
  Future<LocationPermission> checkPermission() async => LocationPermission.whileInUse;

  @override
  Stream<ServiceStatus> getServiceStatusStream() => const Stream.empty();
}

const _connectivity = ['dev.fluttercommunity.plus/connectivity', 'dev.fluttercommunity.plus/connectivity_status'];

Future<void> _open(WidgetTester t) async {
  await loadRealFonts();
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(392, 1400);
  addTearDown(t.view.reset);
  await t.pumpWidget(GetMaterialApp(
    initialRoute: AppRoutes.onboarding,
    getPages: [GetPage(name: AppRoutes.onboarding, page: () => const OnboardingScreen())],
    navigatorObservers: [TopRouteObserver()],
    builder: (_, child) => GlobalLocationGates(child: child!),
  ));
  await settle(t);
}

Future<void> _toHomeCity(WidgetTester t) async {
  await t.ensureVisible(find.byKey(ObHomeCity.homeKey));
  await t.tap(find.byKey(ObHomeCity.homeKey));
  await settle(t);
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);

  late GeolocatorPlatform real;

  setUp(() {
    Get.reset();
    TopRouteObserver.debugReset();
    putSeeker(profileCompleted: false);
    final server = installServer()..on('GET', '/users/me/photos', <Map<String, dynamic>>[]);
    server.on('GET', '/locations/districts', [
      {'id': 'd1', 'name': 'Nainital', 'stateName': 'Uttarakhand', 'isActive': true},
    ]);
    real = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = _GpsOff();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in _connectivity) {
      messenger.setMockMethodCallHandler(MethodChannel(c), (call) async => call.method == 'check' ? ['wifi'] : null);
    }
  });

  tearDown(() {
    GeolocatorPlatform.instance = real;
    Get.reset();
    TopRouteObserver.debugReset();
  });

  testWidgets('the screen registers the location itself and the home city sheet opens on the districts', (t) async {
    expect(Get.isRegistered<LocationController>(), isFalse);
    await _open(t);
    expect(t.takeException(), isNull);
    expect(Get.isRegistered<LocationController>(), isTrue);
    Get.find<LocationController>().gpsEnabled.value = true;
    await settle(t);
    await _toHomeCity(t);
    expect(t.takeException(), isNull);
    expect(find.text('Nainital'), findsOneWidget);
    await drain(t);
  });

  testWidgets('GPS off locks the page; outside our districts no gate covers the page or its sheet', (t) async {
    await _open(t);
    final loc = Get.find<LocationController>();
    expect(loc.gpsEnabled.value, isFalse);
    expect(find.byType(GateStatusPage), findsOneWidget);
    expect(find.text('Location Required'), findsOneWidget);
    loc.gpsEnabled.value = true;
    loc.districtUnavailable.value = true;
    await settle(t);
    expect(find.byType(GateStatusPage), findsNothing);
    await _toHomeCity(t);
    expect(find.byType(GateStatusPage), findsNothing);
    expect(find.text('Nainital'), findsOneWidget);
    await drain(t);
  });

  testWidgets('the located city fills Home city on a reopened app', (t) async {
    await _open(t);
    final loc = Get.find<LocationController>();
    loc.gpsEnabled.value = true;
    loc.selectedDistrict.value = DistrictModel(id: 'd1', name: 'Nainital', stateName: 'Uttarakhand');
    loc.autoCity.value = CityModel(id: 'c1', districtId: 'd1', name: 'Haldwani');
    await settle(t);
    expect(find.text('Haldwani'), findsOneWidget);
    expect(find.text('Uttarakhand'), findsOneWidget);
    await drain(t);
  });

  testWidgets('offline still blocks the page', (t) async {
    await _open(t);
    Get.find<LocationController>().gpsEnabled.value = true;
    Get.find<LocationController>().isOffline.value = true;
    await settle(t);
    expect(find.byType(GateStatusPage), findsOneWidget);
    await drain(t);
  });

  testWidgets('a district that arrives while the sheet is open is picked up', (t) async {
    await _open(t);
    Get.find<LocationController>().gpsEnabled.value = true;
    await settle(t);
    await _toHomeCity(t);
    expect(find.text('Search district'), findsOneWidget);
    Get.find<LocationController>().selectedDistrict.value = DistrictModel(id: 'd1', name: 'Nainital', stateName: 'Uttarakhand');
    await settle(t);
    expect(find.text('Search city'), findsOneWidget);
    expect(find.text(SocialStringsA.pickHomeTitle), findsOneWidget);
    await drain(t);
  });
}
