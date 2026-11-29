import 'dart:async';

import 'package:get/get.dart';
import '../config/app_routes.dart';
import '../config/app_tabs.dart';
import '../config/shell_kind.dart';
import '../controllers/auth_controller.dart';
import '../controllers/home_controller.dart';
import '../controllers/tab_config_controller.dart';
import '../features/stay/guest/stay_navigation.dart';

/// A traveller in the seeker shell finds Stays and Taxi on the Trips page, as pushed pages.
/// Every old way into the Stays or Taxi tab lands here for that user.
abstract final class SeekerPlaces {
  static bool usesHub(AuthController auth) => auth.shellKind.value == ShellKind.seeker && auth.canUseTravellerFeatures;

  static bool get hubActive => Get.isRegistered<AuthController>() && usesHub(Get.find<AuthController>());

  static bool isPlaceTab(int index) => index == AppTabs.stays || index == AppTabs.taxi;

  static String routeOf(int tab) => tab == AppTabs.stays ? AppRoutes.stayBrowse : AppRoutes.taxiBrowse;

  static void openStays() => open(AppTabs.stays);

  static void openTaxi() => open(AppTabs.taxi);

  /// The stays map is pushed unnamed for a traveller, so it has no tab key of its own.
  static bool closesOnTabChange(AuthController auth, String route) {
    if (route == StayNavigation.mapRouteName) return !TabConfigController.to.isStaysActive;
    return AppRoutes.tabKeyForRoute(route) != null && !auth.canOpenRoute(route);
  }

  static void open(int tab) {
    final auth = Get.find<AuthController>();
    if (!TabConfigController.to.isActiveForIndex(tab)) {
      auth.switchToTab(AppTabs.home);
      return;
    }
    final route = routeOf(tab);
    if (Get.currentRoute != AppRoutes.main && Get.isRegistered<HomeController>()) {
      Get.until((r) => r.settings.name == route || r.settings.name == AppRoutes.main);
    }
    if (Get.currentRoute == route) return;
    unawaited(Get.toNamed(route));
  }
}
