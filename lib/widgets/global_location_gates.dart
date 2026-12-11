import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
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
import '../services/storage_service.dart';
import '../services/top_route_observer.dart';
import '../utils/update_decision.dart';
import 'force_update_screen.dart';
import 'gradient_button.dart';
import 'location_gate_actions.dart';

/// Wraps the whole app (via GetMaterialApp's `builder:`) so the Offline/District/GPS gates block every route.
///
/// GPS off or no permission locks every screen after login (no exemption). The district and offline gates keep their own
/// exemptions and apply only once a page asked for the location itself.
class GlobalLocationGates extends StatefulWidget {
  const GlobalLocationGates({super.key, required this.child});

  final Widget child;

  // GetMaterialApp's `builder:` sits above the Navigator, so a registration must be announced.
  static final ValueNotifier<int> _readyTick = ValueNotifier<int>(0);
  static void notifyReady() => _readyTick.value++;

  // Set while only the lock itself asked for the location (sign-up pages): district and offline gates stay off there.
  static LocationController? _lockOwned;

  /// Every page that needs a location calls this, a cold start included.
  static LocationController ensureLocation() {
    _lockOwned = null;
    if (!Get.isRegistered<LocationController>()) return _register();
    // A controller made before sign-in could not ask the server for its area.
    return Get.find<LocationController>()..loadAreaIfMissing();
  }

  static LocationController _register() {
    final ctrl = Get.put(LocationController(), permanent: true);
    // Callers are in initState: the gates sit above them and cannot be marked dirty mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) => notifyReady());
    return ctrl;
  }

  static const Set<String> _signedOutRoutes = {AppRoutes.splash, AppRoutes.login, AppRoutes.intro};

  // Only the sign-in screens and the pages they open; basic details already is past the OTP.
  static bool _lockExempt(String? top) {
    if (_signedOutRoutes.contains(top)) return true;
    return !StorageService.isLoggedIn && TopRouteObserver.hasAny(_signedOutRoutes) && !TopRouteObserver.hasAny(const {AppRoutes.basicDetails});
  }

  static bool get _needsLocation {
    final top = TopRouteObserver.top.value;
    return top != null && !_lockExempt(top) && (StorageService.isLoggedIn || TopRouteObserver.hasAny(const {AppRoutes.basicDetails}));
  }

  /// True while the GPS / permission gate covers the app.
  static bool get locked =>
      Get.isRegistered<LocationController>() && !_lockExempt(TopRouteObserver.top.value) && !Get.find<LocationController>().accessOk;

  // Signed in but the device has not answered yet: input is held back without drawing the gate.
  static bool get _checking =>
      _needsLocation && (!Get.isRegistered<LocationController>() || !Get.find<LocationController>().accessChecked.value);

  /// For actions that start by themselves (a notification button or tap): completes once the app is not locked.
  static Future<void> whenOpen() async {
    if (!Get.isRegistered<LocationController>()) {
      if (!StorageService.isLoggedIn) return;
      // A cold start from a notification can get here before the gate's own first frame.
      _lockOwned = _register();
    }
    final loc = Get.find<LocationController>();
    await loc.readAccess();
    if (loc.accessOk) return;
    final open = Completer<void>();
    final worker = everAll([loc.gpsEnabled, loc.locationPermissionGranted], (_) {
      if (loc.accessOk && !open.isCompleted) open.complete();
    });
    await open.future;
    worker.dispose();
  }

  static VoidCallback? _held;
  static LocationController? _heldFor;

  /// For notification and link entries, which open or pop pages: they wait while the lock is up, the last one wins.
  static void afterLock(VoidCallback open) {
    if (!StorageService.isLoggedIn || !Get.isRegistered<LocationController>()) return open();
    final location = Get.find<LocationController>();
    _held = open;
    // A wait left over from a signed-out session never ends, so it is per controller.
    if (identical(_heldFor, location)) return;
    _heldFor = location;
    unawaited(whenOpen().then((_) {
      final next = _held;
      _held = null;
      _heldFor = null;
      if (StorageService.isLoggedIn) next?.call();
    }));
  }

  /// Added in main() before runApp, so it hears system Back before the Navigator does.
  static final WidgetsBindingObserver backGuard = _LockBackGuard();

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

  static const Set<int> _areaExemptTabs = {AppTabs.trips, AppTabs.happening, AppTabs.chats};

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

  // District gate only. A trip is planned for another place; Happening shows its own location cards.
  // A traveller's Home asks nothing by place, so it opens anywhere too (owners keep the gate).
  static bool _areaExempt(String? top) {
    // The traveller wizard asks nothing by place.
    if (top == AppRoutes.onboarding) return true;
    final tab = _mainTab(top);
    if (_areaExemptTabs.contains(tab)) return true;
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
  static bool areaExempt(String? top) => _areaExempt(top);

  @visibleForTesting
  static bool lockExempt(String? top) => _lockExempt(top);

  @visibleForTesting
  static bool offlineExempt(String? top) => _offlineExempt(top);

  @override
  State<GlobalLocationGates> createState() => _GlobalLocationGatesState();
}

class _LockBackGuard with WidgetsBindingObserver {
  // Swallowed, not exit: closing the activity would lose what the user had typed.
  @override
  Future<bool> didPopRoute() async => GlobalLocationGates.locked || GlobalLocationGates._checking;
}

class _GlobalLocationGatesState extends State<GlobalLocationGates> with WidgetsBindingObserver {
  final List<Worker> _workers = [];
  LocationController? _watched;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    TopRouteObserver.changes.addListener(_onRoute);
    GlobalLocationGates._readyTick.addListener(_refresh);
    _watch();
    _onRoute();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    TopRouteObserver.changes.removeListener(_onRoute);
    GlobalLocationGates._readyTick.removeListener(_refresh);
    _unwatch();
    super.dispose();
  }

  // MainScreen's own resume refresh is throttled and is not there on the sign-up and setup pages.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && Get.isRegistered<LocationController>()) {
      unawaited(Get.find<LocationController>().syncAccess());
    }
  }

  // Route changes arrive while the Navigator builds, so everything waits for the frame to end.
  void _onRoute() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!Get.isRegistered<LocationController>() && GlobalLocationGates._needsLocation) {
        GlobalLocationGates._lockOwned = GlobalLocationGates._register();
      }
      setState(_watch);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _refresh() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
      return;
    }
    setState(_watch);
  }

  void _watch() {
    final loc = Get.isRegistered<LocationController>() ? Get.find<LocationController>() : null;
    if (identical(loc, _watched)) return;
    _unwatch();
    _watched = loc;
    if (loc == null) return;
    _workers.addAll([
      ever<bool>(loc.accessChecked, (_) => _refresh()),
      ever<bool>(loc.gpsEnabled, (_) => _refresh()),
      ever<bool>(loc.locationPermissionGranted, (_) => _refresh()),
      ever<bool>(loc.permissionBlocked, (_) => _refresh()),
    ]);
  }

  void _unwatch() {
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    _watched = null;
  }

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
          Positioned.fill(child: _shield(forced, locationLayer)),
          if (forced) const Positioned.fill(child: ForceUpdateScreen()),
        ],
      );
    });
  }

  // Always the same widgets, only the flags change: what the user typed or picked stays.
  Widget _shield(bool blocked, Widget child) => ExcludeSemantics(
        excluding: blocked,
        child: ExcludeFocus(excluding: blocked, child: IgnorePointer(ignoring: blocked, child: child)),
      );

  Widget _buildLocationLayer() {
    final locationCtrl = _watched;
    final locked = locationCtrl != null && GlobalLocationGates.locked;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Touch only: excluding focus here would drop a new page's autofocus.
        Positioned.fill(child: _shield(locked, IgnorePointer(ignoring: GlobalLocationGates._checking, child: widget.child))),
        if (locationCtrl != null)
          Positioned.fill(child: _shield(locked, _placeGates(locationCtrl))),
        if (locked) _buildGpsGate(locationCtrl),
      ],
    );
  }

  Widget _placeGates(LocationController locationCtrl) {
    if (identical(locationCtrl, GlobalLocationGates._lockOwned)) return const SizedBox.shrink();
    return Stack(
      children: [
        Obx(() => locationCtrl.isOffline.value && !GlobalLocationGates._offlineExempt(TopRouteObserver.top.value)
            ? _buildOfflineGate()
            : const SizedBox.shrink()),
        Obx(() => !locationCtrl.isOffline.value &&
                locationCtrl.districtUnavailable.value &&
                !GlobalLocationGates._areaExempt(TopRouteObserver.top.value)
            ? _buildDistrictGate(locationCtrl)
            : const SizedBox.shrink()),
      ],
    );
  }

  static void _openTrips() {
    if (TopRouteObserver.hasAny(GlobalLocationGates._offlineRoutes)) {
      Get.until((r) => GlobalLocationGates._offlineRoutes.contains(r.settings.name) || r.isFirst);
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
                TopRouteObserver.hasAny(GlobalLocationGates._offlineRoutes) ? 'Back to my trip' : 'Open my trips (offline copy)',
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
        body: permissionIssue ? LocationGateActions.permissionBody(locationCtrl) : LocationGateActions.gpsLine,
        primary: GradientButton(label: enable.label, onPressed: enable.onTap),
        secondary: _gateButton(recheck.label, recheck.onTap),
      ),
    );
  }
}
