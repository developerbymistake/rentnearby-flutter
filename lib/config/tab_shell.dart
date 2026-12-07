import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../controllers/location_controller.dart';
import '../controllers/tab_config_controller.dart';
import '../features/stay/guest/stay_landing_controller.dart';
import '../features/stay/guest/v2/stay_landing_screen_v2.dart';
import '../features/happening/happening_controller.dart';
import '../features/happening/happening_screen.dart';
import '../features/social/c/chat/rooms_controller.dart';
import '../design/tokens/listing_palette.dart';
import '../screens/chats_list_screen.dart';
import '../features/seeker_home/seeker_home_bindings.dart';
import '../features/stay_owner/stay_owner_bindings.dart';
import '../features/stay_owner/stay_owner_tabs.dart';
import '../features/taxi/guest/v2/taxi_list_screen_v2.dart';
import '../features/taxi/taxi_status_sync.dart';
import '../features/taxi_driver/taxi_driver_bindings.dart';
import '../features/taxi_driver/taxi_driver_tabs.dart';
import '../features/trip/screens/trips_discovery_screen.dart';
import '../features/trip/widgets/hub/hub_art.dart';
import '../navigation/seeker_places.dart';
import '../screens/home_screen.dart';
import 'app_tabs.dart';
import 'shell_kind.dart';
import 'tab_slot.dart';
import 'user_roles.dart';

export 'shell_kind.dart';
export 'tab_slot.dart';

abstract final class TabShell {
  static const Set<String> shellStatuses = {'PendingReview', 'Approved', 'Rejected'};

  static const String _t3d = 'assets/images/design/travel3d/';
  static const String taxiNavIcon = HubArt.yellowTaxi;

  static ShellKind kindFor({required String roleKey, String? stayStatus, String? taxiStatus, required bool emptyShell}) {
    final caps = RoleCapabilities.of(roleKey);
    if (caps.canListStays && (shellStatuses.contains(stayStatus) || emptyShell)) return ShellKind.stayOwner;
    if (caps.canListTaxis && (shellStatuses.contains(taxiStatus) || emptyShell)) return ShellKind.taxiDriver;
    return ShellKind.seeker;
  }

  static List<TabSlot> slots(ShellKind kind) => switch (kind) {
        ShellKind.seeker => seekerSlots(),
        ShellKind.stayOwner => StayOwnerTabs.slots(),
        ShellKind.taxiDriver => TaxiDriverTabs.slots(),
      };

  static bool isActive(ShellKind kind, int index) {
    if (index < 0 || index >= AppTabs.count) return false;
    return slots(kind)[index].active();
  }

  static int? tabForRoute(ShellKind kind, String route, Map<String, dynamic>? args) => switch (kind) {
        ShellKind.seeker => null,
        ShellKind.stayOwner => StayOwnerTabs.tabForRoute(route, args),
        ShellKind.taxiDriver => TaxiDriverTabs.tabForRoute(route, args),
      };

  static TabConfigController get _tabs => TabConfigController.to;

  static StayLandingController? get _stays =>
      Get.isRegistered<StayLandingController>(tag: 'stays') ? Get.find<StayLandingController>(tag: 'stays') : null;

  static void _seekerCommonTap() => _stays?.filterResetTrigger.value++;

  // A traveller finds Stays and Taxi on the Trips page; only a seeker-shell owner keeps those tabs.
  // Bar order of a traveller: Home, Nearby, [Trips], Chats, Profile.
  static List<TabSlot> seekerSlots() => [
        TabSlot(
          index: AppTabs.home,
          label: _tabs.displayNameForIndex(AppTabs.home, 'Home'),
          image: '${_t3d}compass.png',
          rootTag: 'home',
          root: () => const HomeScreen(),
          active: () => _tabs.isActiveForIndex(AppTabs.home),
          onTap: (_) => _seekerCommonTap(),
        ),
        TabSlot(
          index: AppTabs.stays,
          label: _tabs.displayNameForIndex(AppTabs.stays, 'Stays'),
          image: '${_t3d}camping.png',
          rootTag: 'stays',
          root: () => const StayLandingScreenV2(),
          active: () => !SeekerPlaces.hubActive && _tabs.isActiveForIndex(AppTabs.stays),
          onTap: (wasSelected) {
            if (!wasSelected) _stays?.exploreRefreshTrigger.value++;
            _seekerCommonTap();
          },
          onLeave: () {
            if (Get.isRegistered<LocationController>()) Get.find<LocationController>().resetBrowsing();
          },
        ),
        TabSlot(
          index: AppTabs.trips,
          label: _tabs.displayNameForIndex(AppTabs.trips, 'Trips'),
          image: '${_t3d}luggage.png',
          center: true,
          rootTag: 'trips',
          root: () => const TripsDiscoveryScreen(),
          active: () => Get.isRegistered<AuthController>() ? Get.find<AuthController>().tripsEnabled : _tabs.isActiveForIndex(AppTabs.trips),
          onTap: (_) => _seekerCommonTap(),
        ),
        TabSlot(
          index: AppTabs.taxi,
          label: _tabs.displayNameForIndex(AppTabs.taxi, 'Taxi'),
          image: taxiNavIcon,
          rootTag: 'taxi',
          root: () => const TaxiListScreenV2(root: true),
          active: () => !SeekerPlaces.hubActive && _tabs.isActiveForIndex(AppTabs.taxi),
          onTap: (_) {
            TaxiStatusSync.onTaxiTabTap();
            _seekerCommonTap();
          },
        ),
        TabSlots.profile(
          label: _tabs.displayNameForIndex(AppTabs.profile, 'Profile'),
          active: () => _tabs.isActiveForIndex(AppTabs.profile),
          onTapExtra: _seekerCommonTap,
        ),
        TabSlot(
          index: AppTabs.happening,
          navOrder: 1,
          label: _tabs.displayNameForIndex(AppTabs.happening, 'Nearby'),
          image: '${_t3d}round_pushpin.png',
          rootTag: 'happening',
          root: () => const HappeningScreen(),
          active: () => SeekerPlaces.hubActive && _tabs.isActiveForIndex(AppTabs.happening),
          onTap: (wasSelected) {
            if (wasSelected) HappeningController.maybe?.scrollToTop();
            _seekerCommonTap();
          },
        ),
        TabSlot(
          index: AppTabs.chats,
          navOrder: 3,
          label: _tabs.displayNameForIndex(AppTabs.chats, 'Chats'),
          image: ListingArt.speechBalloon,
          rootTag: 'chats',
          root: () => const ChatsListScreen(asTab: true),
          active: () => chatsTabShown,
          badge: chatUnread,
          onTap: (_) => _seekerCommonTap(),
        ),
      ];

  /// A traveller reads chats on the Chats tab; every other shell keeps the header icon.
  static bool get chatsTabShown => SeekerPlaces.hubActive;

  // A controller that registers later still counts (missing = 0).
  static int chatUnread() {
    RoomsController.registration.value;
    return RoomsController.maybe?.unread.value.total ?? 0;
  }
}

abstract final class OwnerShellBindings {
  static void ensure(ShellKind kind) {
    switch (kind) {
      case ShellKind.seeker:
        SeekerHomeBindings.ensure();
      case ShellKind.stayOwner:
        StayOwnerBindings.ensure();
      case ShellKind.taxiDriver:
        TaxiDriverBindings.ensure();
    }
  }
}
