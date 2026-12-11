import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/config/offline_copy.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/features/explore/explore_route_names.dart';
import 'package:bakhli/features/friends/screens/new_chat_screen.dart';
import 'package:bakhli/services/top_route_observer.dart';
import 'package:bakhli/widgets/global_location_gates.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

class _Auth extends AuthController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Loc extends LocationController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

const _travellerPages = [
  ExploreRouteNames.search,
  ExploreRouteNames.place,
  ExploreRouteNames.results,
  ExploreRouteNames.cityPlans,
  ExploreRouteNames.plans,
  ExploreRouteNames.destinations,
  AppRoutes.traveller,
  AppRoutes.travelLevels,
  AppRoutes.myEnquiries,
  AppRoutes.jobDetail,
  AppRoutes.notifications,
  AppRoutes.notificationSettings,
  AppRoutes.chatsList,
  AppRoutes.dmRoom,
  AppRoutes.chatRequests,
  NewChatScreen.routeName,
  AppRoutes.buddiesBlocked,
  AppRoutes.buddyScan,
  AppRoutes.plansBilling,
  AppRoutes.planHistory,
  AppRoutes.reportDetail,
  AppRoutes.myFiledReports,
  AppRoutes.roleChange,
];

Route<void> _page(String name) => MaterialPageRoute<void>(settings: RouteSettings(name: name), builder: (_) => const SizedBox());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    TopRouteObserver.debugReset();
    OfflineCopy.clear();
    Get.reset();
  });

  // Real life: a traveller outside any live district (no GPS) opens the Trips tab to plan a trip for another place.
  test('Trips tab root is exempt from the district gate only: GPS off still locks it', () {
    final auth = Get.put<AuthController>(_Auth());
    auth.tabIndex.value = AppTabs.trips;
    expect(GlobalLocationGates.areaExempt(AppRoutes.main), isTrue);
    expect(GlobalLocationGates.lockExempt(AppRoutes.main), isFalse);
  });

  test('Happening tab root is exempt from the district gate (it shows its own location cards)', () {
    final auth = Get.put<AuthController>(_Auth());
    auth.tabIndex.value = AppTabs.happening;
    expect(GlobalLocationGates.areaExempt(AppRoutes.main), isTrue);
    expect(GlobalLocationGates.areaExempt(AppRoutes.notifications), isFalse);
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
    expect(GlobalLocationGates.offlineExempt(OutingRouteNames.ridesHub), isTrue, reason: 'G15: Rides page shows its saved cards offline');
    expect(GlobalLocationGates.areaExempt(OutingRouteNames.ridesHub), isTrue);
  });

  // Real life: a traveller with GPS off or outside our districts still opens the app on Home.
  test('a traveller Home tab root is exempt from the district gate', () {
    final auth = Get.put<AuthController>(_Auth());
    auth.tabIndex.value = AppTabs.home;
    expect(GlobalLocationGates.areaExempt(AppRoutes.main), isTrue);
    expect(GlobalLocationGates.offlineExempt(AppRoutes.main), isFalse);
  });

  // Real life: reading a chat has nothing to do with where the traveller stands.
  test('the Chats tab and the chat pages opened from it are never blocked by district, always by GPS off', () {
    final auth = Get.put<AuthController>(_Auth());
    auth.tabIndex.value = AppTabs.chats;
    for (final route in [AppRoutes.main, AppRoutes.dmRoom, AppRoutes.chatRequests, NewChatScreen.routeName]) {
      expect(GlobalLocationGates.areaExempt(route), isTrue, reason: route);
      expect(GlobalLocationGates.lockExempt(route), isFalse, reason: route);
    }
    expect(GlobalLocationGates.offlineExempt(AppRoutes.main), isFalse);
    auth.tabIndex.value = AppTabs.profile;
    for (final route in [AppRoutes.dmRoom, AppRoutes.chatRequests, NewChatScreen.routeName]) {
      expect(GlobalLocationGates.areaExempt(route), isFalse, reason: route);
    }
  });

  // Real life: with GPS off the traveller taps search, Enquiries or the bell on Home, or Blocked people on Chats.
  test('place-free pages opened from a traveller Home or Chats skip the district gate, not the GPS lock', () {
    final auth = Get.put<AuthController>(_Auth());
    for (final tab in [AppTabs.home, AppTabs.chats]) {
      auth.tabIndex.value = tab;
      for (final route in _travellerPages) {
        expect(GlobalLocationGates.areaExempt(route), isTrue, reason: '$tab $route');
        expect(GlobalLocationGates.lockExempt(route), isFalse, reason: '$tab $route');
      }
      for (final route in [ExploreRouteNames.peopleNear, AppRoutes.stayBrowse, AppRoutes.taxiBrowse, AppRoutes.stayDetail, AppRoutes.taxiDetail]) {
        expect(GlobalLocationGates.areaExempt(route), isFalse, reason: '$tab $route');
      }
    }
  });

  test('the same pages stay gated from another tab and for an owner', () {
    final auth = Get.put<AuthController>(_Auth());
    auth.tabIndex.value = AppTabs.profile;
    for (final route in _travellerPages) {
      expect(GlobalLocationGates.areaExempt(route), isFalse, reason: route);
    }
    auth.roleKey.value = UserRoleKeys.stayOwner;
    auth.tabIndex.value = AppTabs.home;
    for (final route in [..._travellerPages, AppRoutes.jobs]) {
      expect(GlobalLocationGates.areaExempt(route), isFalse, reason: route);
    }
  });

  test('the jobs list opens only when a real position is known', () {
    final auth = Get.put<AuthController>(_Auth());
    final loc = Get.put<LocationController>(_Loc());
    auth.tabIndex.value = AppTabs.home;
    expect(GlobalLocationGates.areaExempt(AppRoutes.jobs), isFalse);
    loc.userLocation.value = const LatLng(29.24, 79.52);
    expect(GlobalLocationGates.areaExempt(AppRoutes.jobs), isTrue);
    auth.tabIndex.value = AppTabs.profile;
    expect(GlobalLocationGates.areaExempt(AppRoutes.jobs), isFalse);
  });

  test('a stay or taxi opened from one of those pages stays open', () {
    final auth = Get.put<AuthController>(_Auth());
    auth.tabIndex.value = AppTabs.home;
    TopRouteObserver().didPush(_page(AppRoutes.jobDetail), null);
    expect(GlobalLocationGates.areaExempt(AppRoutes.stayDetail), isTrue);
    expect(GlobalLocationGates.areaExempt(AppRoutes.taxiDetail), isTrue);
    auth.tabIndex.value = AppTabs.profile;
    expect(GlobalLocationGates.areaExempt(AppRoutes.stayDetail), isFalse);
  });

  test('other tabs at the main root are still gated, and Home of an owner', () {
    final auth = Get.put<AuthController>(_Auth());
    auth.tabIndex.value = AppTabs.stays;
    expect(GlobalLocationGates.areaExempt(AppRoutes.main), isFalse);
    auth.tabIndex.value = AppTabs.profile;
    expect(GlobalLocationGates.areaExempt(AppRoutes.main), isFalse);
    auth.roleKey.value = UserRoleKeys.stayOwner;
    auth.tabIndex.value = AppTabs.home;
    expect(GlobalLocationGates.areaExempt(AppRoutes.main), isFalse);
  });

  test('trip pages stay exempt and an unrelated page is gated', () {
    Get.put<AuthController>(_Auth()).tabIndex.value = AppTabs.profile;
    expect(GlobalLocationGates.areaExempt(OutingRouteNames.page), isTrue);
    expect(GlobalLocationGates.areaExempt(OutingRouteNames.myOutings), isTrue);
    expect(GlobalLocationGates.areaExempt(AppRoutes.notifications), isFalse);
  });
}
