import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/config/offline_copy.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/widgets/global_location_gates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _Auth extends AuthController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    OfflineCopy.clear();
    Get.reset();
  });

  // Real life: a traveller outside any live district (no GPS) opens the Trips tab to plan a trip for another place.
  test('Trips tab root is exempt from the GPS and district gates', () {
    final auth = Get.put<AuthController>(_Auth());
    auth.tabIndex.value = AppTabs.trips;
    expect(GlobalLocationGates.locationExempt(AppRoutes.main), isTrue);
  });

  test('Happening tab root is exempt from the GPS and district gates (it shows its own location cards)', () {
    final auth = Get.put<AuthController>(_Auth());
    auth.tabIndex.value = AppTabs.happening;
    expect(GlobalLocationGates.locationExempt(AppRoutes.main), isTrue);
    expect(GlobalLocationGates.locationExempt(AppRoutes.notifications), isFalse);
  });

  test('offline gate: Happening passes only with a saved copy, Explore never', () {
    final auth = Get.put<AuthController>(_Auth());
    auth.tabIndex.value = AppTabs.happening;
    expect(GlobalLocationGates.offlineExempt(AppRoutes.main), isFalse);
    OfflineCopy.set(AppTabs.happening, true);
    expect(GlobalLocationGates.offlineExempt(AppRoutes.main), isTrue);
    expect(GlobalLocationGates.offlineExempt(AppRoutes.notifications), isFalse);
    auth.tabIndex.value = AppTabs.home;
    expect(GlobalLocationGates.offlineExempt(AppRoutes.main), isFalse);
    auth.tabIndex.value = AppTabs.happening;
    OfflineCopy.set(AppTabs.happening, false);
    expect(GlobalLocationGates.offlineExempt(AppRoutes.main), isFalse);
  });

  test('offline trip pages stay exempt without any copy', () {
    Get.put<AuthController>(_Auth());
    expect(GlobalLocationGates.offlineExempt(OutingRouteNames.page), isTrue);
    expect(GlobalLocationGates.offlineExempt(OutingRouteNames.myOutings), isTrue);
    expect(GlobalLocationGates.offlineExempt(OutingRouteNames.plansHub), isTrue, reason: 'G15: Plans page shows its saved cards offline');
    expect(GlobalLocationGates.offlineExempt(OutingRouteNames.eventsHub), isTrue, reason: 'G15: Events page shows its saved cards offline');
  });

  test('other tabs at the main root are still gated', () {
    final auth = Get.put<AuthController>(_Auth());
    auth.tabIndex.value = AppTabs.stays;
    expect(GlobalLocationGates.locationExempt(AppRoutes.main), isFalse);
    auth.tabIndex.value = AppTabs.home;
    expect(GlobalLocationGates.locationExempt(AppRoutes.main), isFalse);
    auth.tabIndex.value = AppTabs.profile;
    expect(GlobalLocationGates.locationExempt(AppRoutes.main), isFalse);
  });

  test('trip pages stay exempt and an unrelated page is gated', () {
    Get.put<AuthController>(_Auth());
    expect(GlobalLocationGates.locationExempt(OutingRouteNames.page), isTrue);
    expect(GlobalLocationGates.locationExempt(OutingRouteNames.myOutings), isTrue);
    expect(GlobalLocationGates.locationExempt(AppRoutes.notifications), isFalse);
  });
}
