import 'dart:async';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/services/deep_link_service.dart';
import 'package:bakhli/features/stay_owner/ring/stay_ring_screen.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:bakhli/services/system_settings_channel.dart';
import 'package:bakhli/services/taxi_ring_service.dart';
import 'package:bakhli/services/storage_service.dart';
import 'package:bakhli/services/top_route_observer.dart';
import 'package:bakhli/widgets/global_location_gates.dart';
import 'package:bakhli/widgets/location_gate_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
// ignore: depend_on_referenced_packages
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:get/get.dart';

import '../features/social/shared/social_test_support.dart';

class _Device extends GeolocatorPlatform {
  bool service = true;
  LocationPermission permission = LocationPermission.whileInUse;
  LocationPermission answer = LocationPermission.denied;
  int requests = 0;
  int appSettings = 0;
  int locationSettings = 0;
  Completer<void>? answering;
  bool broken = false;

  @override
  Future<bool> isLocationServiceEnabled() async {
    await answering?.future;
    if (broken) throw Exception('no answer');
    return service;
  }
  @override
  Stream<ServiceStatus> getServiceStatusStream() => const Stream.empty();
  @override
  Future<LocationPermission> checkPermission() async =>
      permission == LocationPermission.deniedForever ? LocationPermission.denied : permission;
  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return permission = answer;
  }

  @override
  Future<bool> openAppSettings() async {
    appSettings++;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    locationSettings++;
    return true;
  }

  @override
  Future<Position?> getLastKnownPosition({bool forceLocationManager = false}) async => null;
  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async => Position(
      latitude: 29.39, longitude: 79.45, timestamp: DateTime(2026), accuracy: 5, altitude: 0, altitudeAccuracy: 0, heading: 0, headingAccuracy: 0, speed: 0, speedAccuracy: 0);
}

class _Alert implements RingAlertControl {
  @override
  Future<bool> ringAlertHold(String tag, Duration left) async => true;
  @override
  Future<bool> ringAlertEnd(String tag, {bool unlock = false}) async => true;
}

class _Notifier implements TaxiRingNotifier {
  @override
  Future<void> show(int id, String title, String body, NotificationDetails details, String? payload) async {}
  @override
  Future<void> cancel(int id, String tag) async {}
}

const _field = ValueKey('typed');
const _button = ValueKey('under_button');
int _taps = 0;
late _Device _device;
String _network = 'wifi';

Widget _page(String name) => Scaffold(
      body: Column(children: [
        Text(name),
        const TextField(key: _field),
        TextButton(key: _button, onPressed: () => _taps++, child: const Text('Under')),
      ]),
    );

Future<void> _open(WidgetTester t, String route) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(392, 850);
  addTearDown(t.view.reset);
  t.binding.addObserver(GlobalLocationGates.backGuard);
  addTearDown(() => t.binding.removeObserver(GlobalLocationGates.backGuard));
  await t.pumpWidget(GetMaterialApp(
    initialRoute: route,
    getPages: [
      for (final r in [AppRoutes.login, AppRoutes.basicDetails, AppRoutes.main, AppRoutes.notifications, OutingRouteNames.page]) GetPage(name: r, page: () => _page(r)),
    ],
    navigatorObservers: [TopRouteObserver()],
    builder: (_, child) => GlobalLocationGates(child: child!),
  ));
  await settle(t);
}

Future<void> _resume(WidgetTester t) async {
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await settle(t);
}

class _Auth extends AuthController {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  bool canOpenRoute(String route) => true;
}

const _push = {'action_route': AppRoutes.notifications};

final _gpsTitle = find.text(LocationGateActions.gpsTitle);
final _permissionTitle = find.text(LocationGateActions.permissionTitle);

void main() {
  setUpAll(initSocialTestStorage);

  late GeolocatorPlatform real;

  setUp(() async {
    Get.reset();
    TopRouteObserver.debugReset();
    installServer();
    real = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = _device = _Device();
    _taps = 0;
    _network = 'wifi';
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'), (call) async => null);
    for (final c in ['dev.fluttercommunity.plus/connectivity', 'dev.fluttercommunity.plus/connectivity_status']) {
      m.setMockMethodCallHandler(MethodChannel(c), (call) async => call.method == 'check' ? [_network] : null);
    }
    await StorageService.saveToken('token');
  });

  tearDown(() async {
    await StorageService.clearToken();
    GeolocatorPlatform.instance = real;
    Get.reset();
    TopRouteObserver.debugReset();
  });

  test('no route after sign-in is exempt from the lock', () {
    for (final p in AppRoutes.routes) {
      final signedOut = [AppRoutes.splash, AppRoutes.login, AppRoutes.intro].contains(p.name);
      expect(GlobalLocationGates.lockExempt(p.name), signedOut, reason: p.name);
    }
    expect(GlobalLocationGates.lockExempt('/SomeUnnamedPage'), isFalse);
  });

  testWidgets('a page nothing registered the location for is locked with GPS off, and the button opens the GPS settings', (t) async {
    _device.service = false;
    await _open(t, AppRoutes.notifications);
    expect(_gpsTitle, findsOneWidget);
    await t.tap(find.text(LocationGateActions.enableLocation));
    expect(_device.locationSettings, 1);
    _device.service = true;
    await t.tap(find.text(LocationGateActions.checkAgain));
    await settle(t);
    expect(_gpsTitle, findsNothing);
    await drain(t);
  });

  testWidgets('GPS turned off and on again: taps and Back are blocked, the page and its text stay', (t) async {
    await _open(t, AppRoutes.main);
    Get.toNamed(AppRoutes.notifications);
    await settle(t);
    await t.enterText(find.byKey(_field), 'half written');
    _device.service = false;
    await _resume(t);
    expect(_gpsTitle, findsOneWidget);
    expect(t.testTextInput.isVisible, isFalse);
    await t.tap(find.byKey(_button), warnIfMissed: false);
    expect(_taps, 0);
    expect(await t.binding.handlePopRoute(), isTrue);
    await settle(t);
    expect(TopRouteObserver.top.value, AppRoutes.notifications);
    _device.service = true;
    await _resume(t);
    expect(_gpsTitle, findsNothing);
    expect(find.text('half written'), findsOneWidget);
    await t.tap(find.byKey(_button));
    expect(_taps, 1);
    await drain(t);
  });

  testWidgets('offline with GPS off shows the GPS gate', (t) async {
    _device.service = false;
    _network = 'none';
    await _open(t, AppRoutes.main);
    expect(Get.find<LocationController>().isOffline.value, isTrue);
    expect(_gpsTitle, findsOneWidget);
    await drain(t);
  });

  testWidgets('permission: ask again after one No, app settings once it is permanent, resume unlocks', (t) async {
    _device.permission = LocationPermission.denied;
    await _open(t, AppRoutes.main);
    expect(_permissionTitle, findsOneWidget);
    expect(_device.requests, 1);
    _device.answer = LocationPermission.deniedForever;
    await t.tap(find.text(LocationGateActions.allowLocation));
    await settle(t);
    expect(_device.requests, 2);
    expect(_device.appSettings, 1);
    await t.tap(find.text(LocationGateActions.openSettings));
    expect(_device.appSettings, 2);
    _device.permission = LocationPermission.whileInUse;
    await _resume(t);
    expect(_permissionTitle, findsNothing);
    expect(Get.find<LocationController>().userLocation.value?.latitude, 29.39);
    await drain(t);
  });

  testWidgets('signed out: the login screen stays open, basic details opened from it is locked', (t) async {
    await StorageService.clearToken();
    _device.service = false;
    await _open(t, AppRoutes.login);
    expect(Get.isRegistered<LocationController>(), isFalse);
    expect(_gpsTitle, findsNothing);
    Get.toNamed(AppRoutes.basicDetails);
    await settle(t);
    expect(_gpsTitle, findsOneWidget);
    await drain(t);
  });

  testWidgets('an action started by a notification waits until the lock lifts', (t) async {
    _device.service = false;
    await _open(t, AppRoutes.main);
    var ran = false;
    GlobalLocationGates.whenOpen().then((_) => ran = true);
    await settle(t);
    expect(ran, isFalse);
    _device.service = true;
    await _resume(t);
    expect(ran, isTrue);
    await drain(t);
  });

  testWidgets('a ring Accept button does not answer when nothing registered the location yet and GPS is off', (t) async {
    _device.service = false;
    final accepted = <String>[];
    expect(Get.isRegistered<LocationController>(), isFalse);
    await t.pumpWidget(MaterialApp(
      home: StayRingScreen(
        enquiryId: 'e1',
        action: StayRingAction.accept,
        expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 4)),
        info: const StayRingInfo(travellerFirstName: 'Asha', stayName: 'Hill View', checkIn: null, checkOut: null, guests: 2, price: 1000),
        alert: _Alert(),
        notifier: _Notifier(),
        onAccepted: accepted.add,
        sendAccepted: (id) async {},
      ),
    ));
    await settle(t);
    expect(Get.isRegistered<LocationController>(), isTrue);
    expect(accepted, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
    await drain(t);
  });

  testWidgets('until the phone has answered once nothing can be tapped or popped, and no gate flashes', (t) async {
    _device.service = false;
    _device.answering = Completer<void>();
    await _open(t, AppRoutes.main);
    await t.tap(find.byKey(_button), warnIfMissed: false);
    expect(_taps, 0);
    expect(await t.binding.handlePopRoute(), isTrue);
    expect(_gpsTitle, findsNothing);
    _device.answering!.complete();
    await settle(t);
    expect(_gpsTitle, findsOneWidget);

    // Sign-out deletes the controller: the next account starts closed again.
    Get.delete<LocationController>(force: true);
    _device.answering = Completer<void>();
    Get.toNamed(AppRoutes.notifications);
    await settle(t);
    await t.tap(find.byKey(_button), warnIfMissed: false);
    expect(_taps, 0);
    _device.service = true;
    _device.answering!.complete();
    await settle(t);
    await t.tap(find.byKey(_button));
    expect(_taps, 1);
    await drain(t);
  });

  testWidgets('a phone that fails to answer the first time stays locked behind the gate', (t) async {
    _device.broken = true;
    await _open(t, AppRoutes.main);
    expect(GlobalLocationGates.locked, isTrue);
    _device.broken = false;
    await _resume(t);
    expect(GlobalLocationGates.locked, isFalse);
    await drain(t);
  });

  testWidgets('a notification tap while locked leaves the page and its text, and opens after unlock', (t) async {
    Get.put<AuthController>(_Auth());
    await _open(t, AppRoutes.main);
    Get.toNamed(AppRoutes.basicDetails);
    await settle(t);
    await t.enterText(find.byKey(_field), 'half written');
    // GPS goes off and the tap arrives before the app has looked again.
    _device.service = false;
    NotificationService().dispatchTapForTest(_push);
    NotificationService().dispatchTapForTest(_push);
    await settle(t);
    expect(_gpsTitle, findsOneWidget);
    expect(TopRouteObserver.top.value, AppRoutes.basicDetails);
    expect(find.text('half written'), findsOneWidget);
    _device.service = true;
    await _resume(t);
    expect(TopRouteObserver.top.value, AppRoutes.notifications);
    await drain(t);
  });

  testWidgets('a phone that never answers ends in the gate, not in a dead screen', (t) async {
    _device.answering = Completer<void>();
    await _open(t, AppRoutes.main);
    expect(_gpsTitle, findsNothing);
    expect(_permissionTitle, findsNothing);
    await t.pump(const Duration(seconds: 6));
    await settle(t);
    expect(_permissionTitle, findsOneWidget);
    _device.answering!.complete();
    await _resume(t);
    expect(_permissionTitle, findsNothing);
    await drain(t);
  });

  Future<void> lockedForm(WidgetTester t) async {
    Get.put<AuthController>(_Auth());
    await _open(t, AppRoutes.main);
    Get.toNamed(AppRoutes.basicDetails);
    await settle(t);
    await t.enterText(find.byKey(_field), 'half written');
    _device.service = false;
    await _resume(t);
    expect(_gpsTitle, findsOneWidget);
  }

  Future<void> expectHeldThenOpened(WidgetTester t, String opened) async {
    await settle(t);
    expect(TopRouteObserver.top.value, AppRoutes.basicDetails);
    expect(find.text('half written'), findsOneWidget);
    _device.service = true;
    await _resume(t);
    expect(TopRouteObserver.top.value, opened);
    await drain(t);
  }

  testWidgets('a notification tap under the gate does not move the app until unlock', (t) async {
    await lockedForm(t);
    NotificationService().dispatchTapForTest(_push);
    await expectHeldThenOpened(t, AppRoutes.notifications);
  });

  testWidgets('a shared link under the gate does not move the app until unlock', (t) async {
    await lockedForm(t);
    DeepLinkService()
      ..markMainReady()
      ..handleForTest(Uri.parse('https://developerbymistake.tech/go/o/0b0e1c1a-1111-2222-3333-444455556666'));
    await expectHeldThenOpened(t, OutingRouteNames.page);
  });
}
