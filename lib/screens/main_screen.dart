import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../design/design.dart';
import '../design/extra/template_nav.dart';
import '../config/app_routes.dart';
import '../config/app_tabs.dart';
import '../config/tab_shell.dart';
import '../controllers/app_version_controller.dart';
import '../controllers/auth_controller.dart';
import '../controllers/home_controller.dart';
import '../controllers/location_controller.dart';
import '../controllers/notification_controller.dart';
import '../controllers/report_controller.dart';
import '../features/buddy/buddy_bindings.dart';
import '../features/buddy/buddy_live.dart';
import '../features/social/shared/social_me_controller.dart';
import '../features/social/shared/widgets/level_up_host.dart';
import '../features/social/social_bindings.dart';
import '../features/social/shared/social_area_sync.dart';
import '../features/map_discovery/data/map_pack_warmup.dart';
import '../features/trip/enquiries/my_enquiry_count_controller.dart';
import '../features/owner_core/session/shell_teardown.dart';
import '../repositories/notification_repository.dart';
import '../repositories/user_repository.dart';
import '../controllers/config_controller.dart';
import '../controllers/tab_config_controller.dart';
import '../controllers/plan_controller.dart';
import '../features/owner_core/plan/plan_bindings.dart';
import '../controllers/banner_controller.dart';
import '../controllers/chat_controller.dart';
import '../services/banner_hub_service.dart';
import '../features/social/c/chat/sync/chat_sync_coordinator.dart';
import '../features/social/c/chat/sync/room_send_queues.dart';
import '../services/chat_hub_service.dart';
import '../services/deep_link_service.dart';
import '../services/notification_hub_service.dart';
import '../services/notification_service.dart';
import '../widgets/app_loading_overlay.dart';
import '../widgets/district_banner_overlay.dart';
import '../widgets/global_location_gates.dart';
import '../navigation/app_bottom_dock.dart';
import '../navigation/seeker_places.dart';
import '../navigation/tab_router.dart';
import '../navigation/tab_keys.dart';
import '../controllers/tour_controller.dart';
import '../features/stay/guest/stay_guest_controller.dart';
import '../features/taxi/requests/controllers/driver_ready_controller.dart';
import '../features/friends/friend_state_store.dart';
import '../features/outings/controllers/my_outings_controller.dart';
import '../features/outings/models/outing_models.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  final _auth = Get.find<AuthController>();
  late final LocationController _locationCtrl;
  late final BannerController _bannerCtrl;
  late final ChatController _chatCtrl;
  late final TabConfigController _tabConfigCtrl;
  Worker? _bannerDistrictWorker;
  Worker? _digestTopicWorker;
  Worker? _socialAreaWorker;
  Worker? _tabLeaveWorker;
  Worker? _tabConfigWorker;
  final _packWarmup = MapPackWarmup();
  Worker? _shellWorker;
  Worker? _logoutWorker;
  int _previousTabIndex = AppTabs.home;
  // The shell on screen: set only in initState and _onShellChanged, so a logout never builds the Seeker roots
  // behind its overlay (FX-30).
  late final Rx<ShellKind> _shown = _auth.shellKind.value.obs;

  ShellKind get _shellKind => _shown.value;

  late final List<Widget> _screens = [
    for (final id in const [AppTabs.home, AppTabs.stays, AppTabs.trips, AppTabs.taxi, AppTabs.profile, AppTabs.happening]) TabNavigator(tabId: id, shell: _shown),
  ];

  @override
  void initState() {
    super.initState();
    _tabConfigCtrl = TabConfigController.to;
    Get.put(ConfigController());
    PlanBindings.ensure();
    _locationCtrl = Get.put(LocationController());
    // GlobalLocationGates (main.dart's builder:) sits above the Navigator and
    // only re-evaluates Get.isRegistered<LocationController>() when nudged —
    // see its doc comment.
    GlobalLocationGates.notifyReady();
    // HomeController.onInit() looks up LocationController — must be put after it.
    Get.put(HomeController());
    Get.put(NotificationRepository());
    // Fetches the Home bell's unread count once per session in its own onInit() — refreshed on
    // resume below, not via a live push.
    Get.put(NotificationController());
    final traveller = _auth.canUseTravellerFeatures;
    if (traveller) {
      Get.put(MyEnquiryCountController());
      MyOutingsController.to;
      FriendStateStore.to;
    }
    BuddyBindings.ensure(traveller: traveller);
    SocialBindings.ensure(traveller: traveller);
    OwnerShellBindings.ensure(_shellKind);
    if (_auth.tabIndex.value == AppTabs.home) _auth.switchToTab(_auth.landingTab);
    _chatCtrl = Get.put(ChatController());
    ChatSyncCoordinator.instance.start();
    RoomSendQueues.installDefault();
    Get.put(ChatHubService());
    // Persistent for the whole session (like BannerHubService below) — not scoped to any one
    // conversation screen. This is what makes ChatHub's own "always joins user_{id}" comment
    // actually true: without this, nothing joins that group until a chat screen has been
    // opened at least once, so the unread badge/new-message live updates were aspirational.
    ChatHubService.to.connect();
    Get.put(NotificationHubService());
    Get.put(ReportController());
    Get.put(UserRepository());
    // Session-wide like Chat — delivers the generic NotificationReceived push that
    // updates the Home bell live, regardless of which tab is open.
    NotificationHubService.to.connect();
    _chatCtrl.loadConversations();
    _bannerCtrl = Get.put(BannerController());
    Get.put(BannerHubService());
    if (_auth.taxisEnabled) DriverReadyController.to;
    final outings = traveller ? MyOutingsController.to : null;
    _packWarmup.start(userLocation: _locationCtrl.userLocation, trips: outings?.mineAll.items ?? <Outing>[].obs);
    if (outings != null) unawaited(outings.ensureMineAll());
    WidgetsBinding.instance.addObserver(this);
    _bannerDistrictWorker = ever(_locationCtrl.selectedDistrict, (district) {
      if (district != null) {
        _bannerCtrl.checkBanner(district.id.toString());
        BannerHubService.to.connectForDistrict(district.id.toString());
      }
    });
    if (_locationCtrl.selectedDistrict.value != null) {
      final id = _locationCtrl.selectedDistrict.value!.id.toString();
      _bannerCtrl.checkBanner(id);
      BannerHubService.to.connectForDistrict(id);
    }
    _digestTopicWorker = ever(_locationCtrl.selectedDistrict, (district) {
      NotificationService.to.updateDistrictTopic(district?.id.toString());
    });
    if (_locationCtrl.selectedDistrict.value != null) {
      NotificationService.to.updateDistrictTopic(_locationCtrl.selectedDistrict.value!.id.toString());
    }
    if (traveller) {
      _socialAreaWorker = ever(_locationCtrl.selectedDistrict, (district) {
        if (SocialMeController.maybe != null) SocialAreaSync.sync(district?.id);
      });
      SocialAreaSync.sync(_locationCtrl.selectedDistrict.value?.id);
    }
    _previousTabIndex = _auth.tabIndex.value;
    // Leaving a tab closes the sheets opened from it (they sit on the root
    // navigator, over the whole shell) and pops anything left on the tab's own
    // stack (the Stay map): IndexedStack never disposes inactive tabs, so it
    // would silently reappear when the user switches back. Reacting to
    // tabIndex itself (rather than patching every call site that can change
    // it — bottom nav taps, back-press, push notifications, Home screen CTAs)
    // means this stays correct even if a new tab-switch entry point is added
    // later.
    _tabLeaveWorker = ever<int>(_auth.tabIndex, (newIndex) {
      if (newIndex != _previousTabIndex) {
        TabShell.slots(_shellKind)[_previousTabIndex].onLeave?.call();
        AppSheet.dismissShellSheets();
        final navState = tabKeys[_previousTabIndex].currentState;
        if (navState != null && navState.canPop()) {
          navState.popUntil((route) => route.isFirst);
        }
      }
      _previousTabIndex = newIndex;
    });
    _tabConfigWorker = ever<int>(_tabConfigCtrl.version, (_) {
      if (!TabShell.isActive(_shellKind, _auth.tabIndex.value)) _auth.switchToTab(AppTabs.home);
      final route = Get.currentRoute;
      if (SeekerPlaces.closesOnTabChange(_auth, route)) {
        Get.until((r) => r.settings.name == AppRoutes.main);
      }
    });
    if (!TabShell.isActive(_shellKind, _auth.tabIndex.value)) _auth.switchToTab(AppTabs.home);
    _shellWorker = ever<ShellKind>(_auth.shellKind, _onShellChanged);
    // The logout overlay is part of this page: a sheet would stay on top of it.
    _logoutWorker = ever<bool>(_auth.isLoggingOut, (loggingOut) {
      if (loggingOut) AppSheet.dismissShellSheets();
    });
    _auth.refreshProfile();
    // Last, deliberately — needs every controller any tour could reference
    // (LocationController, AuthController) already registered above.
    Get.put(TourController());
    // Replays any /go/{type}/{slug} deep link caught before main was ever reached this
    // session (see DeepLinkService's doc comment) — post-frame so this MainScreen build
    // has fully settled before a detail screen gets pushed on top of it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      DeepLinkService.to.markMainReady();
      AppVersionController.to.maybeShowSoftPrompt();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bannerDistrictWorker?.dispose();
    _digestTopicWorker?.dispose();
    _socialAreaWorker?.dispose();
    _tabLeaveWorker?.dispose();
    _tabConfigWorker?.dispose();
    _shellWorker?.dispose();
    _logoutWorker?.dispose();
    _packWarmup.dispose();
    // Permanent for the session; the next login must not see these trips.
    if (Get.isRegistered<MyOutingsController>()) Get.delete<MyOutingsController>(force: true);
    super.dispose();
  }

  void _onShellChanged(ShellKind next) {
    if (next == _shellKind || !mounted || _auth.blocksShellSwitch) return;
    final old = _shellKind;
    _shown.value = next;
    AppSheet.dismissShellSheets();
    for (final key in tabKeys) {
      final nav = key.currentState;
      if (nav != null && nav.canPop()) nav.popUntil((r) => r.isFirst);
    }
    _previousTabIndex = AppTabs.home;
    _auth.tabIntent.value = null;
    _auth.switchToTab(_auth.landingTab);
    _auth.resetVisitedTabs();
    ShellTeardown.run(old);
    OwnerShellBindings.ensure(next);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _locationCtrl.refreshOnResume();
      final district = _locationCtrl.selectedDistrict.value;
      if (district != null) {
        BannerHubService.to.connectForDistrict(district.id.toString());
      }
      unawaited(ChatSyncCoordinator.instance.onResumed());
      NotificationHubService.to.connect();
      _tabConfigCtrl.load(forceRefresh: true);
      Get.find<ConfigController>().refreshPaymentFeature();
      Get.find<PlanController>().invalidate();
      Get.find<PlanController>().onAppResumed();
      Get.find<NotificationController>().loadUnreadCount();
      MyEnquiryCountController.maybe?.refresh();
      BuddyLive.onResume();
      SocialMeController.maybe?.refreshQuiet();
      if (SocialMeController.maybe != null) SocialAreaSync.sync(_locationCtrl.selectedDistrict.value?.id);
      // Chat badge's app-resume anchor — pushes may have been missed while backgrounded
      // (the hub reconnect above isn't guaranteed to fire if the connection quietly died).
      _chatCtrl.fetchUnreadCount();
      // Tour re-attempt anchor for app resume — Future.delayed timers inside
      // TourController's bounded retry (_searchForReadyStep) keep firing even
      // while the app is backgrounded (e.g. during a native location-permission
      // dialog), so its ~2s retry budget can silently exhaust without a single
      // frame ever being produced, wasting the only attempt for nothing.
      // attemptShowTourForCurrentTab() is fully self-validating (tourInProgress,
      // seen-flag, hasActiveGate, its own generation bump) so it's safe to call
      // unconditionally here, same as every other call in this block.
      Get.find<TourController>().attemptShowTourForCurrentTab();
    } else if (state == AppLifecycleState.paused) {
      ChatSyncCoordinator.instance.onPaused();
      _locationCtrl.appPaused();
    }
  }

  void _showExitConfirmation() {
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: EdgeInsets.symmetric(horizontal: DS.s(36)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: DesignColors.surface,
            borderRadius: DS.br(CardRadius.hero),
            boxShadow: DS.shadows(ShadowTokens.elev3),
          ),
          child: Padding(
            padding: DS.insets(l: 24, t: 28, r: 24, b: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: DS.s(72),
                  height: DS.s(72),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: KitTone.rose.gradient,
                    boxShadow: DS.shadows(ShadowTokens.glow(KitTone.rose.glow)),
                  ),
                  child: Icon(Icons.logout_rounded, size: DS.s(32), color: DesignColors.onPrimary),
                ),
                Gap.v(16),
                Text(
                  'Exit App?',
                  style: TypeTokens.style(18, FontWeight.w700, color: DesignColors.textStrong),
                ),
                Gap.v(8),
                Text(
                  'Are you sure you want to exit?',
                  textAlign: TextAlign.center,
                  style: TypeTokens.style(14, FontWeight.w400, color: TypeTokens.secondary, height: 1.5),
                ),
                Gap.v(24),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Cancel',
                        neutral: true,
                        onPressed: () => Navigator.pop(dialogContext),
                      ),
                    ),
                    Gap.h(12),
                    Expanded(
                      child: PrimaryButton(
                        label: 'Exit',
                        tone: KitTone.rose,
                        onPressed: () => SystemNavigator.pop(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // This is the app's only back-handling (tabs live under one
        // IndexedStack, none independently poppable) — block it outright
        // while a logout is in flight so the user can't tab-switch away
        // from (and lose sight of) the non-dismissible logout overlay.
        if (_auth.isLoggingOut.value) return;
        if (Get.isRegistered<StayGuestController>() && Get.find<StayGuestController>().isLoadingNearest.value) {
          return;
        }
        final tabNav = tabKeys[_auth.tabIndex.value].currentState;
        if (tabNav != null && tabNav.canPop()) {
          tabNav.maybePop();
          return;
        }
        if (_auth.tabIndex.value != _auth.landingTab) {
          _auth.switchToTab(_auth.landingTab);
        } else {
          _showExitConfirmation();
        }
      },
      child: Stack(
        children: [
          Scaffold(
            resizeToAvoidBottomInset: false,
            extendBody: true,
            body: DockInsetScope(
              child: Obx(() => IndexedStack(
                index: _auth.tabIndex.value,
                children: _screens,
              )),
            ),
            bottomNavigationBar: AppBottomDock(
              nav: Obx(() => _buildBottomNav()),
            ),
          ),
          Obx(() {
            if (_locationCtrl.hasActiveGate) return const SizedBox.shrink();
            final banner = _bannerCtrl.activeBanner.value;
            if (banner == null) return const SizedBox.shrink();
            return DistrictBannerOverlay(
              banner: banner,
              onDismiss: () => _bannerCtrl.dismiss(banner.id),
            );
          }),
          Obx(() => _locationCtrl.gpsEnabled.value &&
                  _locationCtrl.locationPermissionGranted.value &&
                  _locationCtrl.locationLoading.value &&
                  _locationCtrl.userLocation.value == null
              ? _buildLocationLoadingOverlay()
              : const SizedBox.shrink()),
          // Sits above the Scaffold's body AND its bottomNavigationBar (both
          // are children of this same top-level Stack), so it blocks tab
          // switching too — a body-level overlay inside one tab screen can't
          // cover a sibling bottomNavigationBar living in a different
          // Scaffold. Non-dismissible by construction: a plain painted
          // overlay, not a Dialog/route push, so there's no barrier-tap or
          // Navigator entry to dismiss. System back is separately blocked by
          // this screen's own root PopScope while isLoggingOut is true.
          Obx(() => _auth.isLoggingOut.value
              ? AppLoadingOverlay.stackChild(message: 'Logging out...')
              : const SizedBox.shrink()),
          // Same non-dismissible, tab-blocking overlay pattern as logout above —
          // covers the Scaffold's body AND bottomNavigationBar since both are
          // siblings in this Stack, so the user can't switch tabs mid-search.
          Obx(() {
            // StayGuestController is lazy and makes no call on put; .to registers it so this Obx subscribes.
            final stayLoading = StayGuestController.to.isLoadingNearest.value;
            if (!stayLoading) return const SizedBox.shrink();
            return AppLoadingOverlay.stackChild(message: 'Finding nearest stays...');
          }),
          const LevelUpHost(),
        ],
      ),
    );
  }

  Widget _buildLocationLoadingOverlay() {
    return Positioned.fill(
      child: BusyOverlay3D(
        tone: ListingTone.indigo,
        art: ListingArt.roundPushpin,
        message: 'Getting your location...',
        caption: 'Please wait a moment',
      ),
    );
  }

  Widget _buildBottomNav() {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    _tabConfigCtrl.version.value;
    return TemplateBottomBar(
      bottomInset: bottomInset,
      selectedIndex: _auth.tabIndex.value,
      onTap: _onNavTap,
      items: [
        for (final slot in TabSlots.bar(TabShell.slots(_shellKind)))
          TemplateNavItem(
            index: slot.index,
            image: slot.image,
            label: slot.label,
            center: slot.center,
            activeColor: slot.activeColor,
            badge: slot.badge?.call(),
            badgeColor: slot.badgeColor,
          ),
      ],
    );
  }

  void _onNavTap(int index) {
    final slots = TabShell.slots(_shellKind);
    if (index < 0 || index >= slots.length) return;
    slots[index].onTap?.call(_auth.tabIndex.value == index);
    _auth.switchToTab(index);
  }
}
