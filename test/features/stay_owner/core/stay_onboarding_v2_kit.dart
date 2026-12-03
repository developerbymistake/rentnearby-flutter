import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/app_theme.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/stay/models/stay_owner_model.dart';
import 'package:bakhli/features/stay/models/stay_registration_type_model.dart';
import 'package:bakhli/features/stay/models/stay_type_model.dart';
import 'package:bakhli/features/stay/setup/stay_basic_details_screen.dart';
import 'package:bakhli/features/stay/setup/stay_setup_controller.dart';
import 'package:bakhli/features/stay/stay_registration_types_controller.dart';
import 'package:bakhli/features/stay/stay_types_controller.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:bakhli/models/location_context.dart';
import 'package:bakhli/utils/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;
import 'package:toastification/toastification.dart';

import '../../../support/page_keyboard_probe.dart';
import 'stay_setup_fixtures.dart';

// Shared harness of the 7-page Stay Owner onboarding (mock SO2a..SO6): seeded stay and registration types, a fake
// location that resolves the pin, the map platform view mocked out.

class ObLocation extends FakeLocation {
  int resolves = 0;
  bool closed = false;

  @override
  Future<LocationContext> resolveDistrictAt(double lat, double lng, {bool includeAddress = false}) async {
    resolves++;
    return LocationContext(
      district: DistrictModel(id: 'd1', name: 'Nainital', stateName: 'Uttarakhand', businessOnboardingEnabled: !closed),
      nearestCity: CityModel(id: 'c1', districtId: 'd1', name: 'Nainital'),
      address: 'Mallital, near Naina Devi Temple, Nainital, Uttarakhand',
    );
  }

  @override
  Future<List<CityModel>> loadCitiesForDistrict(String districtId, {bool forceRefresh = false}) async => const [];
}

const obStayTypes = [
  StayTypeModel(id: 'st1', name: 'Homestay', sortOrder: 1),
  StayTypeModel(id: 'st2', name: 'Villa', sortOrder: 2),
  StayTypeModel(id: 'st3', name: 'Resort', sortOrder: 3),
  StayTypeModel(id: 'st4', name: 'Cottage', sortOrder: 4),
];

const obRegTypes = [
  StayRegistrationTypeModel(id: 'rt1', code: 'UK_HOMESTAY', name: 'Uttarakhand Homestay registration', sortOrder: 1, requiresOtherName: false),
  StayRegistrationTypeModel(id: 'rt2', code: 'UDYAM', name: 'Udyam (MSME)', sortOrder: 2, requiresOtherName: false),
  StayRegistrationTypeModel(id: 'rt3', code: 'OTHER', name: 'Other', sortOrder: 3, requiresOtherName: true),
];

void _mockMap() {
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(SystemChannels.platform_views, (call) async => call.method == 'create' ? 0 : null);
  for (var i = 0; i < 40; i++) {
    m.setMockMethodCallHandler(MethodChannel('plugins.flutter.io/maplibre_gl_$i'), (call) async => null);
  }
}

class ObSetup {
  ObSetup(this.ctrl, this.loc);
  final StaySetupController ctrl;
  final ObLocation loc;
}

ObSetup obSetup(StayOwnerModel? model, {bool gps = true, bool canCorrect = true}) {
  final c = setupFor(model, canCorrect: canCorrect);
  _mockMap();
  Get.delete<LocationController>(force: true);
  final loc = Get.put<LocationController>(ObLocation()) as ObLocation;
  if (gps) loc.userLocation.value = const LatLng(29.3919, 79.4542);
  Get.put<TripCityCatalog>(TripCityCatalog()..seedForTest(const []), permanent: true);
  Get.put(StayTypesController()).types.assignAll(obStayTypes);
  Get.put(StayRegistrationTypesController()).types.assignAll(obRegTypes);
  return ObSetup(c, loc);
}

void obTearDown() => Get.delete<TripCityCatalog>(force: true);

Future<void> obSettle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
}

/// Opens the onboarding wizard at [size] (default the small probe phone) with [textScale].
Future<void> obOpen(WidgetTester t, {Size size = pageProbeSize, double textScale = pageProbeTextScale}) async {
  DS.applyApproved();
  addTearDown(DS.debugReset);
  final view = t.view;
  view.devicePixelRatio = 1;
  view.physicalSize = size;
  addTearDown(() {
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });
  await t.pumpWidget(GetMaterialApp(
    theme: AppTheme.theme,
    home: const StayBasicDetailsScreen(onboarding: true),
    getPages: [
      GetPage(name: AppRoutes.roleSelect, page: () => const Scaffold(body: Text('role page'))),
      GetPage(name: AppRoutes.main, page: () => const Scaffold(body: Text('main page'))),
    ],
    builder: (context, c) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
      child: Stack(fit: StackFit.expand, children: [Positioned.fill(child: c!), Overlay(key: AppToast.overlayKey)]),
    ),
  ));
  await obSettle(t);
}

Future<void> obClose(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(seconds: 15));
}

Finder obBar(int page) => find.byWidgetPredicate((w) => w is OnbProgressBar && w.count == 7 && w.index == page - 1);

final obCta = find.byKey(OnbBottom.buttonKey);

GradientPillButton obCtaButton(WidgetTester t) => t.widget<GradientPillButton>(find.descendant(of: obCta, matching: find.byType(GradientPillButton)));

Future<void> obTapCta(WidgetTester t) async {
  await t.ensureVisible(obCta);
  await t.tap(obCta);
  await obSettle(t);
}

Future<void> obTapText(WidgetTester t, String text) async {
  final f = find.text(text).first;
  await t.ensureVisible(f);
  await t.tap(f);
  await obSettle(t);
}

/// The validation toast says [message]; then it is closed, since stacked top toasts cover the chips of the next tap.
Future<void> obToastShown(WidgetTester t, String message) async {
  expect(find.text(message), findsOneWidget);
  toastification.dismissAll(delayForAnimation: false);
  await obSettle(t);
  expect(find.text(message), findsNothing);
}

/// Fills page 1 (About your stay) with valid values.
Future<void> obFillAbout(WidgetTester t) async {
  await t.enterText(find.byType(TextField).first, 'Himalayan Home');
  await obTapText(t, 'Homestay');
  FocusManager.instance.primaryFocus?.unfocus();
  await obSettle(t);
}

/// Fills page 2 (Registration) with the first type and a valid number.
Future<void> obFillRegistration(WidgetTester t) async {
  await obTapText(t, 'Select type');
  await obTapText(t, 'Uttarakhand Homestay registration');
  await t.enterText(find.byType(TextField).first, 'UK/HS/2025/0142');
  FocusManager.instance.primaryFocus?.unfocus();
  await obSettle(t);
}
