import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../design/design.dart';
import '../config/app_routes.dart';
import '../config/app_tabs.dart';
import '../config/offline_copy.dart';
import '../controllers/app_version_controller.dart';
import '../controllers/auth_controller.dart';
import '../controllers/location_controller.dart';
import '../features/explore/explore_route_names.dart';
import '../features/friends/screens/new_chat_screen.dart';
import '../features/outings/outing_route_names.dart';
import '../navigation/seeker_places.dart';
import '../services/top_route_observer.dart';
import '../utils/update_decision.dart';
import 'force_update_screen.dart';
import 'gradient_button.dart';
import 'location_gate_actions.dart';

/// Wraps the whole app (via GetMaterialApp's `builder:`) so the Offline/
/// District/GPS gates block every route, not just MainScreen's own Stack —
/// mirrors the exact gate UI/logic MainScreen used to render inline
/// (see main_screen.dart git history), now reused from one place.
class GlobalLocationGates extends StatelessWidget {
  const GlobalLocationGates({super.key, required this.child});

  final Widget child;

  // GetMaterialApp's `builder:` sits above the Navigator, so it does not
  // rebuild on Get.toNamed/offAllNamed route changes (only on things like
  // MediaQuery changes) — meaning a plain, non-reactive
  // Get.isRegistered<LocationController>() read here would stay frozen on
  // whatever it saw at the very first build (pre-auth, before MainScreen's
  // initState ever runs Get.put(LocationController())). MainScreen calls
  // notifyReady() right after that Get.put so this widget re-evaluates the
  // registration check at least once, right when it becomes true.
  static final ValueNotifier<int> _readyTick = ValueNotifier<int>(0);
  static void notifyReady() => _readyTick.value++;

  /// The one place that registers LocationController; every page that needs a location calls it, a cold start included.
  static LocationController ensureLocation() {
    if (Get.isRegistered<LocationController>()) return Get.find<LocationController>();
    final ctrl = Get.put(LocationController(), permanent: true);
    // Callers are in initState: the gates sit above them and cannot be marked dirty mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) => notifyReady());
    return ctrl;
  }

  // Trip pages work from the saved copy, so no connection never blocks them.
  static const Set<String> _offlineRoutes = {
    OutingRouteNames.myOutings,
    OutingRouteNames.plansHub,
    OutingRouteNames.eventsHub,
    OutingRouteNames.ridesHub,
    OutingRouteNames.page,
    OutingRouteNames.places,
    OutingRouteNames.days,
  };

  static const Set<String> _tripRoutes = {
    ...OutingRouteNames.all,
    AppRoutes.tripStay,
    AppRoutes.tripReplies,
    AppRoutes.tripTaxiRequest,
    AppRoutes.tripTaxiStatus,
    AppRoutes.taxiWays,
    AppRoutes.journeyPlan,
    AppRoutes.journeyRoad,
  };

  static const Set<String> _tripChildRoutes = {
    AppRoutes.stayDetail,
    AppRoutes.taxiDetail,
  };

  static const Set<int> _locationExemptTabs = {AppTabs.trips, AppTabs.happening, AppTabs.chats};

  // Pages reached from a traveller's Home or Chats that ask nothing by place; people near stays gated.
  static const Set<String> _travellerPages = {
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
  };

  static int? _mainTab(String? top) =>
      top == AppRoutes.main && Get.isRegistered<AuthController>() ? Get.find<AuthController>().tabIndex.value : null;

  // A trip is planned for another place, so district and GPS never block it; Happening shows its own location cards.
  // A traveller's Home asks nothing by place, so it opens anywhere too (owners keep the gate).
  static bool _locationExempt(String? top) {
    // The traveller wizard asks nothing by place.
    if (top == AppRoutes.onboarding) return true;
    final tab = _mainTab(top);
    if (_locationExemptTabs.contains(tab)) return true;
    if (tab == AppTabs.home && SeekerPlaces.hubActive) return true;
    if (_tripRoutes.contains(top) || (_tripChildRoutes.contains(top) && TopRouteObserver.hasAny(_tripRoutes))) return true;
    if (!_overTravellerHomeOrChats()) return false;
    if (_travellerPages.contains(top)) return true;
    // The jobs list is nearest first, so it opens only once a real position is known.
    if (top == AppRoutes.jobs) return _positionKnown;
    return _tripChildRoutes.contains(top) && TopRouteObserver.hasAny(_travellerPages);
  }

  static bool _overTravellerHomeOrChats() {
    final tab = _mainTab(AppRoutes.main);
    return (tab == AppTabs.home || tab == AppTabs.chats) && SeekerPlaces.hubActive;
  }

  static bool get _positionKnown => Get.isRegistered<LocationController>() && Get.find<LocationController>().userLocation.value != null;

  static bool _offlineExempt(String? top) {
    if (_offlineRoutes.contains(top)) return true;
    return _mainTab(top) == AppTabs.happening && OfflineCopy.has(AppTabs.happening);
  }

  @visibleForTesting
  static bool locationExempt(String? top) => _locationExempt(top);

  @visibleForTesting
  static bool offlineExempt(String? top) => _offlineExempt(top);

  @override
  Widget build(BuildContext context) {
    final locationLayer = _buildLocationLayer();
    if (!Get.isRegistered<AppVersionController>()) return locationLayer;
    final versionCtrl = AppVersionController.to;
    return Obx(() {
      final forced = versionCtrl.gate.value == UpdateGateState.force;
      // The shielded child must keep index 0 so its state survives force toggles.
      return Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              excluding: forced,
              child: ExcludeFocus(
                excluding: forced,
                child: IgnorePointer(ignoring: forced, child: locationLayer),
              ),
            ),
          ),
          if (forced) const Positioned.fill(child: ForceUpdateScreen()),
        ],
      );
    });
  }

  Widget _buildLocationLayer() {
    return ValueListenableBuilder<int>(
      valueListenable: _readyTick,
      builder: (context, _, _) {
        if (!Get.isRegistered<LocationController>()) {
          return child;
        }
        final locationCtrl = Get.find<LocationController>();
        return Stack(
          children: [
            Positioned.fill(child: child),
            Obx(() => locationCtrl.isOffline.value && !_offlineExempt(TopRouteObserver.top.value)
                ? _buildOfflineGate()
                : const SizedBox.shrink()),
            Obx(() => !locationCtrl.isOffline.value &&
                    locationCtrl.districtUnavailable.value &&
                    !_locationExempt(TopRouteObserver.top.value)
                ? _buildDistrictGate(locationCtrl)
                : const SizedBox.shrink()),
            Obx(() => !locationCtrl.isOffline.value &&
                    (!locationCtrl.gpsEnabled.value || !locationCtrl.locationPermissionGranted.value) &&
                    !_locationExempt(TopRouteObserver.top.value)
                ? _buildGpsGate(locationCtrl)
                : const SizedBox.shrink()),
          ],
        );
      },
    );
  }

  static void _openTrips() {
    if (TopRouteObserver.hasAny(_offlineRoutes)) {
      Get.until((r) => _offlineRoutes.contains(r.settings.name) || r.isFirst);
    } else {
      Get.toNamed(OutingRouteNames.myOutings);
    }
  }

  Widget _gateButton(String label, VoidCallback onTap) =>
      WhitePillButton(tone: ListingTone.indigo, label: label, height: 52, onTap: onTap);

  Widget _buildOfflineGate() {
    final auth = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : null;
    final showTrips = auth != null && auth.postLoginRoute == AppRoutes.main && auth.canOpenRoute(OutingRouteNames.myOutings);
    return Positioned.fill(
      child: GateStatusPage(
        asset: TravelIcon.map,
        title: 'No Internet',
        body: "Please check your internet connection. App will resume automatically when you're back online.",
        secondary: showTrips
            ? _gateButton(
                TopRouteObserver.hasAny(_offlineRoutes) ? 'Back to my trip' : 'Open my trips (offline copy)',
                _openTrips,
              )
            : null,
      ),
    );
  }

  Widget _buildDistrictGate(LocationController locationCtrl) {
    final recheck = LocationGateActions.recheckArea(locationCtrl);
    return Positioned.fill(
      child: GateStatusPage(
        asset: TravelIcon.route,
        title: LocationGateActions.areaTitle,
        body: LocationGateActions.areaLine,
        secondary: _gateButton(recheck.label, recheck.onTap),
      ),
    );
  }

  Widget _buildGpsGate(LocationController locationCtrl) {
    final permissionIssue = LocationGateActions.permissionIssue(locationCtrl);
    final enable = LocationGateActions.enable(locationCtrl);
    final recheck = LocationGateActions.recheckGps(locationCtrl);
    return Positioned.fill(
      child: GateStatusPage(
        asset: permissionIssue ? TravelIcon.checkout : TravelIcon.place,
        title: permissionIssue ? LocationGateActions.permissionTitle : LocationGateActions.gpsTitle,
        body: permissionIssue ? LocationGateActions.permissionLine : LocationGateActions.gpsLine,
        primary: GradientButton(label: enable.label, onPressed: enable.onTap),
        secondary: _gateButton(recheck.label, recheck.onTap),
      ),
    );
  }
}
