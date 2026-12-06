import 'dart:async';
import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../config/app_constants.dart';
import '../config/app_routes.dart';
import '../config/app_tabs.dart';
import '../config/notification_types.dart';
import '../config/tab_shell.dart';
import '../controllers/auth_controller.dart';
import '../controllers/chat_controller.dart';
import '../controllers/home_controller.dart';
import '../controllers/plan_controller.dart';
import '../controllers/tab_config_controller.dart';
import '../features/friends/screens/friends_screen.dart';
import '../features/social/c/chat/open_room_tracker.dart';
import '../features/social/c/chat/sync/chat_sync_coordinator.dart';
import '../features/social/shared/social_live.dart';
import '../features/owner_core/session/owner_push_sync.dart';
import '../features/stay/stay_status_sync.dart';
import '../features/taxi/taxi_status_sync.dart';
import '../features/outings/outing_route_names.dart';
import '../features/plan_limits/item_limit_models.dart';
import '../features/outings/social_routes.dart';
import '../models/conversation_model.dart';
import '../models/notification_model.dart';
import '../services/api_service.dart';
import 'stay_ring_decline_bridge.dart';
import '../services/storage_service.dart';
import '../features/owner_core/plan/plan_expired_tap.dart';
import 'enquiry_nudge_push.dart';
import 'pending_logout.dart';
import 'push_draw.dart';
import 'push_gate.dart';
import 'push_token_registrar.dart';
import 'system_settings_channel.dart';
import 'taxi_ring_service.dart';
import 'taxi_ring_session.dart';
import 'top_route_observer.dart';
import 'trip_push_sync.dart';

// Every push is data-only: nothing shows unless this draws it.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!await PushGate.check(message.data)) return;
  final ring = TaxiRingPush.tryParse(message.data);
  final plugin = FlutterLocalNotificationsPlugin();
  try {
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(PushDraw.icon),
      ),
    );
    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (ring != null) {
      await GetStorage.init();
      try {
        await StorageService.init();
      } catch (_) {}
      if (ring.kind == TaxiRingKind.end) {
        await android?.createNotificationChannel(TaxiRingNotification.stayUpdatesChannel);
        await android?.createNotificationChannel(TaxiRingNotification.updatesChannel);
      } else {
        await android?.createNotificationChannel(TaxiRingNotification.ringChannelFor(ring.role));
      }
    } else if (PushDraw.conversationOf(message.data) != null) {
      await android?.createNotificationChannel(PushDraw.chatChannel);
    } else {
      await android?.createNotificationChannel(PushDraw.generalChannel);
      await android?.createNotificationChannel(EnquiryNudgePush.channel);
    }
  } catch (_) {
    // A failed setup step must not lose the notification.
  }
  await PushDraw.background(message.data, PluginPushNotifier(plugin), rings: () => TaxiRingService.withPlugin(plugin));
}

// Actions without UI land here (background isolate): only the stay ring Decline uses it.
@pragma('vm:entry-point')
void _onBackgroundNotificationTap(NotificationResponse response) {
  StayRingDeclineBridge.forward(response.actionId, response.payload);
}

class NotificationService extends GetxService {
  static NotificationService get to => Get.find();

  StreamSubscription? _tokenRefreshSub;
  StreamSubscription? _foregroundMessageSub;
  final _localNotifications = FlutterLocalNotificationsPlugin();
  bool _mainReady = false;
  bool _askOnStart = false;
  bool _asking = false;
  VoidCallback? _pendingTap;
  late final PushNotifier _notifier = PluginPushNotifier(_localNotifications);
  late final PushTokenRegistrar _registrar = PushTokenRegistrar(
    send: (token) async {
      await ApiService.post(AppConstants.registerTokenPath, {'token': token});
      if (StorageService.isLoggedIn) await StorageService.saveFcmToken(token);
    },
    isLoggedIn: () => StorageService.isLoggedIn,
    isDriver: () =>
        Get.isRegistered<AuthController>() && (Get.find<AuthController>().canListTaxis.value || Get.find<AuthController>().canListStays.value),
    fetchToken: () => FirebaseMessaging.instance.getToken(),
  );

  // Chat, My Stays, My Taxi, etc. are pushed routes, handled via _routesOnTopOfMain below.

  @override
  Future<void> onInit() async {
    super.onInit();
    RoomTray.notifier = _notifier;
    _registrar.start();
    await _initFirebase();
  }

  void _onPlanPush(String type) {
    if (!Get.isRegistered<PlanController>()) return;
    Get.find<PlanController>().onPushNotification(type);
  }

  void markMainReady() {
    _mainReady = true;
    final tap = _pendingTap;
    _pendingTap = null;
    tap?.call();
    if (_askOnStart) {
      _askOnStart = false;
      // After the location dialog the main screen opens.
      if (StorageService.isLoggedIn && _neverAsked()) Future<void>.delayed(_askDelay, maybeAskPermission);
    }
  }

  void _runWhenMainReady(VoidCallback tap) {
    if (_mainReady) {
      tap();
    } else {
      _pendingTap = tap;
    }
  }

  Future<void> _initFirebase() async {
    _askOnStart = true;
    PendingLogout.instance.onSent = _onPendingLogoutSent;
    PendingLogout.instance.start();
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Every push is data-only: the app draws it here while in the foreground.
    _foregroundMessageSub = FirebaseMessaging.onMessage.listen((message) => _onForegroundData(message.data));

    await _initLocalNotifications();

    // Token refresh listener — only registers if logged in
    _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
      if (StorageService.isLoggedIn) await _registerToken(token);
      // Defensive re-subscribe — cheap no-op if already subscribed, guards against
      // any FCM-side token/topic association edge cases after a token refresh.
      final topic = StorageService.getSubscribedDistrictTopic();
      if (topic != null) {
        try {
          await FirebaseMessaging.instance.subscribeToTopic(topic);
        } catch (_) {}
      }
    });

    // The token is registered with or without the permission; asking happens in maybeAskPermission.
    if (StorageService.isLoggedIn) {
      try {
        final token = await FirebaseMessaging.instance.getToken();
        if (token != null) await _registerToken(token);
      } catch (_) {} // Offline: onTokenRefresh and the next start try again.
    }
  }

  Future<void> _onForegroundData(Map<String, dynamic> data) async {
    if (!await PushGate.check(data)) return;
    if (await _handleForegroundRing(data)) return;
    _syncOnChatPush(data);
    final nudge = EnquiryNudgePush.tryParse(data);
    if (nudge != null) {
      final type = data['notification_type'];
      TripPushSync.onPush(type is String ? type : null, AppRoutes.stayEnquiries, NotificationModel.parseArguments(data['action_args_json']));
      if (!_targetAlreadyOpen(data)) await PushDraw.nudge(_notifier, nudge);
      return;
    }
    final conversationId = PushDraw.conversationOf(data);
    if (conversationId != null) {
      if (Get.currentRoute == AppRoutes.chatConversation &&
          (Get.arguments as Map?)?['conversationId'] == conversationId) {
        return;
      }
      await PushDraw.chat(_notifier, conversationId, data);
      return;
    }

    final notificationType = data['notification_type'];
    if (notificationType is String &&
        (notificationType.startsWith('plan_') || NotificationTypeKeys.invalidatesPlan.contains(notificationType))) {
      _onPlanPush(notificationType);
    }
    final pushRoute = data['action_route'];
    final pushArgs = NotificationModel.parseArguments(data['action_args_json']);
    TripPushSync.onPush(notificationType is String ? notificationType : null, pushRoute is String ? pushRoute : null, pushArgs);
    OwnerPushSync.onPush(notificationType is String ? notificationType : null, pushRoute is String ? pushRoute : null, pushArgs);
    if (notificationType == NotificationTypeKeys.roleRequestApprovedWire && StorageService.isLoggedIn) {
      Get.find<AuthController>().forceLogout(reason: LogoutReason.roleChanged);
      return;
    }
    if (notificationType == NotificationTypeKeys.roleRequestRejectedWire) {
      Get.find<AuthController>().refreshProfile();
    } else if (notificationType == NotificationTypeKeys.profilePhotoRemovedWire) {
      Get.find<AuthController>().refreshProfile();
    } else if (NotificationTypeKeys.refreshesStayStatus(notificationType)) {
      StayStatusSync.onReviewResult();
    } else if (NotificationTypeKeys.refreshesTaxiStatus(notificationType)) {
      TaxiStatusSync.onReviewResult();
    }

    if (_targetAlreadyOpen(data)) {
      final live = liveRouteData(data);
      final route = live['action_route'];
      if (route is String) _bumpSocial(route, NotificationModel.parseArguments(live['action_args_json']));
      return;
    }
    await PushDraw.generic(_notifier, data);
  }

  void _syncOnChatPush(Map<String, dynamic> data) {
    if (!ChatSyncCoordinator.chatPushTypes.contains(data['notification_type'])) return;
    final args = NotificationModel.parseArguments(data['action_args_json']);
    ChatSyncCoordinator.instance.onChatPush(args?['roomId']?.toString());
  }

  // True when the push was a ring or test ring and needs nothing else; a ring end goes on to the visible path.
  Future<bool> _handleForegroundRing(Map<String, dynamic> data) async {
    final result = await TaxiRingService.withPlugin(_localNotifications).handle(data);
    final push = result.push;
    if (push == null) return TaxiRingPush.isUnreadableRing(data);
    switch (result.outcome) {
      case TaxiRingOutcome.ended:
        return false;
      case TaxiRingOutcome.shown:
        final type = data['notification_type'];
        if (push.isStay) {
          TripPushSync.onPush(type is String ? type : null, AppRoutes.stayEnquiries, {'enquiryId': push.offerId});
        } else {
          TripPushSync.onPush(type is String ? type : null, TaxiRingPush.ringRoute);
        }
        if (StorageService.isLoggedIn && !_ringScreenOpenFor(push.offerId, stay: push.isStay)) {
          final route = TaxiRingNotification.routeData(push);
          _runWhenMainReady(() => _dispatchNotificationRoute(route));
        }
        return true;
      case TaxiRingOutcome.testShown:
      case TaxiRingOutcome.expired:
      case TaxiRingOutcome.alreadyEnded:
      case TaxiRingOutcome.ignored:
        return true;
    }
  }

  bool _ringScreenOpenFor(String id, {bool stay = false}) {
    final args = Get.arguments;
    if (args is! Map) return false;
    if (stay) return Get.currentRoute == AppRoutes.stayEnquiryRing && args['enquiryId']?.toString() == id;
    return Get.currentRoute == AppRoutes.taxiRequestRing && args['offerId']?.toString() == id;
  }

  Map<String, dynamic> _ringTapData(Map<String, dynamic> data, String? actionId) {
    if (EnquiryNudgePush.isPayload(data)) return EnquiryNudgePush.tapData(data, actionId);
    if (!TaxiRingNotification.isRingPayload(data)) return data;
    if (TaxiRingNotification.stopsOnTap(actionId)) {
      unawaited(_localNotifications
          .cancel(id: TaxiRingNotification.id, tag: data[TaxiRingNotification.tagKey] as String)
          .catchError((_) {}));
    }
    return TaxiRingNotification.withAction(data, actionId);
  }

  // A ring tap or full-screen launch opens the ring screen once; without a driver session it only ends the lock screen alert.
  void _openRingTap(Map<String, dynamic> data, String? actionId) {
    final tag = data[TaxiRingNotification.tagKey] as String;
    final stay = TaxiRingNotification.isStayRingPayload(data);
    final args = NotificationModel.parseArguments(data['action_args_json']);
    final id = args?[stay ? 'enquiryId' : 'offerId']?.toString() ?? '';
    if (stay && actionId == TaxiRingNotification.declineAction) return _declineStayRing(id, tag);
    final auth = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : null;
    if (!StorageService.isLoggedIn ||
        auth == null ||
        auth.postLoginRoute != AppRoutes.main ||
        !auth.canOpenRoute(stay ? TaxiRingPush.stayRingRoute : TaxiRingPush.ringRoute)) {
      unawaited(SystemSettingsChannel.instance.ringAlertEnd(tag));
      return;
    }
    if (actionId == null && _ringScreenOpenFor(id, stay: stay)) {
      TaxiRingSession.relaunched.value = TaxiRingRelaunch(id);
      return;
    }
    _dispatchNotificationRoute(_ringTapData(data, actionId));
  }

  // Decline on a stay ring only silences this phone: no call to the server, the enquiry stays as it is.
  void _declineStayRing(String enquiryId, String tag) {
    unawaited(_localNotifications.cancel(id: TaxiRingNotification.id, tag: tag).catchError((_) {}));
    unawaited(SystemSettingsChannel.instance.ringAlertEnd(tag).catchError((_) => false));
    if (enquiryId.isEmpty) return;
    unawaited(TaxiRingEndedLog.record(enquiryId, DateTime.now()));
    TaxiRingSession.ended.value = TaxiRingEnd(enquiryId, StayRingEnds.declinedHere, role: RingRole.stay);
  }

  Future<void> _initLocalNotifications() async {
    await _localNotifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: _onLocalNotificationTap,
      onDidReceiveBackgroundNotificationResponse: _onBackgroundNotificationTap,
    );
    StayRingDeclineBridge.listen((id) => _declineStayRing(id, TaxiRingNotification.stayTagFor(id)));

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(PushDraw.chatChannel);
    await androidPlugin?.createNotificationChannel(PushDraw.generalChannel);
    await androidPlugin?.createNotificationChannel(EnquiryNudgePush.channel);
    await androidPlugin?.createNotificationChannel(TaxiRingNotification.ringChannel);
    await androidPlugin?.createNotificationChannel(TaxiRingNotification.stayRingChannel);
    await androidPlugin?.createNotificationChannel(TaxiRingNotification.stayUpdatesChannel);
    await androidPlugin?.createNotificationChannel(TaxiRingNotification.updatesChannel);
    unawaited(TaxiRingDevice.refresh());

    // Cold start: app was killed and launched by tapping a notification the app drew.
    final launchDetails = await _localNotifications.getNotificationAppLaunchDetails();
    final payload = launchDetails?.notificationResponse?.payload;
    final launchRing = payload == null ? null : _tryDecodeNotificationPayload(payload);
    if (launchDetails?.didNotificationLaunchApp == true &&
        launchRing != null &&
        TaxiRingNotification.isRingPayload(launchRing)) {
      final actionId = launchDetails?.notificationResponse?.actionId;
      if (StorageService.isLoggedIn) {
        _runWhenMainReady(() => _openRingTap(launchRing, actionId));
      } else {
        _openRingTap(launchRing, actionId);
      }
    } else if (launchDetails?.didNotificationLaunchApp == true &&
        payload != null &&
        StorageService.isLoggedIn) {
      final decoded = _tryDecodeNotificationPayload(payload);
      final actionId = launchDetails?.notificationResponse?.actionId;
      if (decoded != null && !PushGate.tapAllowed(decoded, StorageService.getToken())) return;
      _runWhenMainReady(() {
        if (decoded != null) {
          _dispatchNotificationRoute(_ringTapData(decoded, actionId));
        } else {
          _navigateToChatConversation(payload);
        }
      });
    }
  }

  // Chat's payload is a bare conversation id; every other payload is the JSON push data.
  Map<String, dynamic>? _tryDecodeNotificationPayload(String payload) {
    try {
      final decoded = jsonDecode(payload);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  void _onLocalNotificationTap(NotificationResponse response) {
    final payload = response.payload;
    final decoded = payload == null ? null : _tryDecodeNotificationPayload(payload);
    if (decoded != null && TaxiRingNotification.isRingPayload(decoded)) return _openRingTap(decoded, response.actionId);
    if (!StorageService.isLoggedIn) return;
    if (payload == null) return;
    if (decoded != null) {
      if (!PushGate.tapAllowed(decoded, StorageService.getToken())) return;
      _dispatchNotificationRoute(_ringTapData(decoded, response.actionId));
    } else {
      _navigateToChatConversation(payload);
    }
  }

  // Screens pushed ON TOP of main screen — main is underneath in the stack
  static const _routesOnTopOfMain = {
    AppRoutes.plansBilling,
    AppRoutes.travelLevels,
    AppRoutes.settings,
    AppRoutes.editProfile,
    AppRoutes.traveller,
    AppRoutes.dmRoom,
    AppRoutes.listingReports,
    AppRoutes.reportDetail,
    AppRoutes.myFiledReports,
    AppRoutes.notifications,
    AppRoutes.roleChange,
    // Chat moved off the tab bar onto pushed routes — both need to be here so a second
    // notification arriving while the user is on Chats List or mid-conversation pops back to
    // main via the lightweight Get.until path below, not the full Get.offAllNamed teardown/
    // rebuild in the else branch (which was only ever meant for "app was terminated/on
    // login/splash" — main not in the stack at all).
    AppRoutes.chatsList,
    AppRoutes.chatConversation,
    AppRoutes.myEnquiries,
    AppRoutes.myStays,
    AppRoutes.stayDetail,
    AppRoutes.stayRooms,
    AppRoutes.stayRules,
    AppRoutes.stayBasicDetails,
    AppRoutes.staySetup,
    AppRoutes.myJobs,
    AppRoutes.postJob,
    AppRoutes.jobDetail,
    AppRoutes.myTaxi,
    AppRoutes.taxiDetail,
    AppRoutes.taxiVehicle,
    AppRoutes.taxiRoutes,
    AppRoutes.taxiSetup,
    AppRoutes.taxiList,
    AppRoutes.taxiWays,
    AppRoutes.journeyPlan,
    AppRoutes.journeyRoad,
    AppRoutes.tripStay,
    AppRoutes.tripReplies,
    AppRoutes.stayEnquiries,
    AppRoutes.tripLeads,
    AppRoutes.stayShareDetails,
    AppRoutes.tripTaxiRequest,
    AppRoutes.tripTaxiStatus,
    AppRoutes.taxiRequestRing,
    AppRoutes.taxiRequests,
    AppRoutes.taxiRequestDetail,
    AppRoutes.taxiBookings,
    AppRoutes.taxiRating,
    AppRoutes.taxiReady,
    AppRoutes.stayCalendar,
    AppRoutes.stayCalendarEntry,
    AppRoutes.stayUpcoming,
    AppRoutes.stayPast,
    AppRoutes.stayMoneySummary,
    AppRoutes.stayBalanceDue,
    AppRoutes.staySpecialPrices,
    AppRoutes.stayPlanVisible,
    AppRoutes.stayAttention,
    AppRoutes.stayLiveEdit,
    AppRoutes.stayEnquiryRing,
    AppRoutes.stayRingReady,
    AppRoutes.taxiCalendarEntry,
    AppRoutes.taxiUpcoming,
    AppRoutes.taxiPast,
    AppRoutes.taxiMoneySummary,
    AppRoutes.taxiBalanceDue,
    AppRoutes.taxiPlanVisible,
    AppRoutes.taxiAttention,
    ...OutingRouteNames.all,
    SocialRoutes.banned,
  };

  static const _refreshInPlaceRoutes = {
    AppRoutes.stayEnquiries,
    AppRoutes.tripLeads,
    AppRoutes.tripReplies,
    AppRoutes.myEnquiries,
    AppRoutes.tripTaxiStatus,
    AppRoutes.taxiRequests,
    AppRoutes.taxiBookings,
    AppRoutes.tripExpenses,
    AppRoutes.stayCalendar,
    AppRoutes.staySpecialPrices,
    AppRoutes.stayPlanVisible,
    AppRoutes.taxiPlanVisible,
    OutingRouteNames.page,
    OutingRouteNames.myOutings,
    OutingRouteNames.friends,
    OutingRouteNames.friendRequests,
    OutingRouteNames.feed,
  };

  // A gated Stay Owner's stack is rooted at staySetup, so main is not underneath. MainScreen puts
  // HomeController and only logout removes it, so its registration says whether main is mounted.
  static const _stayGateRoutes = {
    AppRoutes.staySetup,
    AppRoutes.stayBasicDetails,
    AppRoutes.stayRooms,
    AppRoutes.stayRules,
    AppRoutes.taxiSetup,
    AppRoutes.taxiVehicle,
    AppRoutes.taxiRoutes,
    AppRoutes.roleChange,
    AppRoutes.stayShareDetails,
    AppRoutes.stayEnquiries,
    AppRoutes.tripLeads,
    AppRoutes.taxiRequestRing,
    AppRoutes.taxiRequests,
    AppRoutes.taxiRequestDetail,
    AppRoutes.taxiBookings,
    AppRoutes.taxiRating,
    AppRoutes.taxiReady,
  };

  static const _reportTabKeys = {
    'Stay': AppTabKeys.stays,
    'Taxi': AppTabKeys.taxi,
  };

  @visibleForTesting
  static bool isOnTopOfMain(String route) => _routesOnTopOfMain.contains(route);

  @visibleForTesting
  static bool refreshesInPlace(String route) => _refreshInPlaceRoutes.contains(route);

  @visibleForTesting
  static void bumpSocialFor(String route, [Map<String, dynamic>? args]) => _bumpSocial(route, args);

  @visibleForTesting
  static bool isOpenScreen(String route, [Map<String, dynamic>? args]) => _isOpenScreen(route, args);

  static bool _mainIsBelow(String route) =>
      _routesOnTopOfMain.contains(route) &&
      (!_stayGateRoutes.contains(route) || Get.isRegistered<HomeController>());

  // A page not in the list above can sit on main too: main is never rebuilt while it is in the stack.
  static bool _mainInStack(String route) => _mainIsBelow(route) || TopRouteObserver.hasAny(const {AppRoutes.main});

  @visibleForTesting
  void dispatchTapForTest(Map<String, dynamic> data) => _dispatchNotificationRoute(data);

  // One routing decision for every notification tap, live or cold start.
  static Map<String, dynamic> liveRouteData(Map<String, dynamic> data) {
    final route = data['action_route'];
    if (route is! String) return data;
    final args = NotificationModel.parseArguments(data['action_args_json']);
    final live = AppRoutes.liveTarget(route, args)!;
    if (live.route == route && identical(live.args, args)) return data;
    return {...data, 'action_route': live.route, 'action_args_json': jsonEncode(live.args)};
  }

  void _dispatchNotificationRoute(Map<String, dynamic> pushData) {
    final data = liveRouteData(pushData);
    if (data['notification_type'] == NotificationTypeKeys.roleRequestApprovedWire) {
      Get.find<AuthController>().forceLogout(reason: LogoutReason.roleChanged);
      return;
    }
    final actionRoute = data['action_route'];
    final actionArgs = NotificationModel.parseArguments(data['action_args_json']);
    if (actionRoute is String && _isOpenChat(actionRoute, actionArgs)) return;
    if (actionRoute is String && _isOpenScreen(actionRoute, actionArgs)) {
      TripPushSync.refreshNow(actionRoute, enquiryId: actionArgs?['enquiryId']?.toString());
      _bumpSocial(actionRoute, actionArgs);
      return;
    }
    final currentRoute = Get.currentRoute;
    if (currentRoute == AppRoutes.main) {
      // Already on main screen — no rebuild needed for the tab case; the
      // pushed-route case just navigates on top.
      _routeForNotificationData(data);
    } else if (_mainInStack(currentRoute)) {
      // Detail/add screens are on top of main — main screen is alive underneath
      // Pop back to main WITHOUT recreating it (IndexedStack state preserved)
      Get.until((route) => route.settings.name == AppRoutes.main);
      _routeForNotificationData(data);
    } else {
      // Main screen is NOT in stack: terminated app, login, splash, onboarding
      // Navigate fresh — double postFrameCallback waits for MainScreen.initState()
      if (Get.find<AuthController>().postLoginRoute != AppRoutes.main) return;
      Get.offAllNamed(AppRoutes.main);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (Get.isRegistered<AuthController>()) {
            _routeForNotificationData(data);
          }
        });
      });
    }
  }

  // Broadcast lands on the Home tab.
  void _routeForNotificationData(Map<String, dynamic> data) {
    final isChatMessage = data['conversation_id'] != null;
    final notificationType = data['notification_type'];
    final reportListingId = data['listing_id'];
    final reportListingType = data['listing_type'];
    final isReportMessage = reportListingId != null;

    if (PlanExpiredTap.handles(notificationType)) {
      PlanExpiredTap.open();
      return;
    }
    final auth = Get.find<AuthController>();
    final actionRoute = data['action_route'];
    if (actionRoute != null && !isReportMessage) {
      if (!auth.canOpenRoute(actionRoute)) {
        Get.toNamed(AppRoutes.notifications);
        return;
      }
      openActionRouteFor(notificationType is String ? notificationType : null, actionRoute,
          NotificationModel.parseArguments(data['action_args_json']));
      return;
    }

    if (isChatMessage) {
      _navigateToChatConversation(data['conversation_id'] as String);
    } else if (isReportMessage) {
      final tabKey = _reportTabKeys[reportListingType];
      if (tabKey == null || !TabConfigController.to.isActive(tabKey)) {
        Get.toNamed(AppRoutes.notifications);
        return;
      }
      Get.toNamed(AppRoutes.listingReports, arguments: {
        'listingId': reportListingId,
        'listingType': reportListingType,
        'title': data['listing_title'] ?? 'your listing',
      });
    } else if (notificationType == 'broadcast') {
      Get.find<AuthController>().switchToTab(AppTabs.home);
    }
  }

  // One rule for push tap and inbox tap.
  /// Inbox and push taps that know the notification type: approved / rejected listing types open the owner Home.
  void openActionRouteFor(String? type, String pushRoute, Map<String, dynamic>? pushArgs) {
    if (PlanExpiredTap.handles(type)) {
      PlanExpiredTap.open();
      return;
    }
    if (ShellState.isOwner && type != null && NotificationTypeKeys.opensOwnerHome.contains(type) && Get.isRegistered<AuthController>()) {
      Get.find<AuthController>().openTab(AppTabs.home);
      return;
    }
    openActionRoute(pushRoute, pushArgs);
  }

  void openActionRoute(String pushRoute, Map<String, dynamic>? pushArgs) {
    final live = AppRoutes.liveTarget(pushRoute, pushArgs)!;
    var route = live.route;
    var args = live.args;
    final enquiryId = args?['enquiryId']?.toString();
    if (route == AppRoutes.chatConversation && enquiryId != null && enquiryId.isNotEmpty) {
      if (!ShellState.isOwner) {
        if (!Get.isRegistered<AuthController>() || Get.find<AuthController>().canOpenRoute(AppRoutes.myEnquiries)) {
          route = AppRoutes.myEnquiries;
          args = {'enquiryId': enquiryId};
        }
      } else if (Get.isRegistered<AuthController>() && Get.find<AuthController>().canListStays.value) {
        Get.find<AuthController>().openTab(AppTabs.centre, intent: {'enquiryId': enquiryId});
        return;
      }
    }
    if (ShellState.isOwner && Get.isRegistered<AuthController>()) {
      final tab = TabShell.tabForRoute(ShellState.current.value, route, args);
      if (tab != null) {
        Get.find<AuthController>().openTab(tab, intent: {...?args, 'route': route});
        return;
      }
    }
    if (route == AppRoutes.chatConversation && args?['listingType'] == null) {
      final conversationId = args?['conversationId']?.toString();
      if (conversationId == null || conversationId.isEmpty) {
        Get.toNamed(AppRoutes.chatsList);
      } else {
        _openChatConversation(conversationId);
      }
      return;
    }
    // My Trips and My Events share one route name: preventDuplicates would swallow the other page.
    final otherOutingsPage = route == OutingRouteNames.myOutings && !_isOpenScreen(route, args);
    Get.toNamed(route, arguments: args, preventDuplicates: !otherOutingsPage);
  }

  static void _bumpSocial(String route, Map<String, dynamic>? args) {
    switch (route) {
      case OutingRouteNames.page:
        final id = args?[OutingRouteArgs.tripId]?.toString();
        if (id == null || id.isEmpty) return;
        final requests = OutingRouteArgs.opensRequests(args);
        SocialLive.trip(id, requests ? PlanScopes.requests : PlanScopes.page).value++;
        if (requests) SocialLive.joinRequests.value++;
      case OutingRouteNames.friends || OutingRouteNames.friendRequests:
        SocialLive.friendRequests.value++;
        if (args?[OutingRouteArgs.tab] == 'friends') SocialLive.friends.value++;
    }
  }

  bool _isOpenChat(String route, Map<String, dynamic>? args) {
    if (OpenRoomTracker.isOpen(route, args)) return true;
    if (route != AppRoutes.chatConversation || Get.currentRoute != route) return false;
    final id = args?['conversationId']?.toString();
    final current = Get.arguments;
    return id != null && current is Map && current['conversationId']?.toString() == id;
  }

  bool _targetAlreadyOpen(Map<String, dynamic> pushData) {
    final data = liveRouteData(pushData);
    final route = data['action_route'];
    if (route is! String) return false;
    final args = NotificationModel.parseArguments(data['action_args_json']);
    return _isOpenChat(route, args) || _isOpenScreen(route, args);
  }

  static ItemKind _outingKindOf(Map<dynamic, dynamic>? args) => ItemKind.parse(args?[OutingRouteArgs.kind] ?? args?[OutingRouteArgs.chip]);

  static bool _isOpenScreen(String route, Map<String, dynamic>? args) {
    if (Get.currentRoute != route || !_refreshInPlaceRoutes.contains(route)) return false;
    if (route == AppRoutes.myEnquiries) return true;
    // The Friends page switches tabs by itself, so its route arguments do not say what is on screen.
    final friendsTab = FriendsScreen.showsPushTarget(route, args?[OutingRouteArgs.tab]);
    if (friendsTab != null) return friendsTab;
    final current = Get.arguments;
    final open = current is Map ? current : const <String, dynamic>{};
    if (route == OutingRouteNames.myOutings && _outingKindOf(args) != _outingKindOf(open)) return false;
    for (final key in const ['tripId', 'day', 'tab']) {
      final want = args?[key];
      if (want == null) continue;
      final have = open[key];
      if (have?.toString() != want.toString()) return false;
    }
    return true;
  }

  void _navigateToChatConversation(String conversationId) {
    final currentRoute = Get.currentRoute;
    if (currentRoute == AppRoutes.main) {
      _openChatConversation(conversationId);
    } else if (_mainInStack(currentRoute)) {
      Get.until((route) => route.settings.name == AppRoutes.main);
      _openChatConversation(conversationId);
    } else {
      if (Get.find<AuthController>().postLoginRoute != AppRoutes.main) return;
      Get.offAllNamed(AppRoutes.main);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (Get.isRegistered<AuthController>()) _openChatConversation(conversationId);
        });
      });
    }
  }

  // Chat pushes only carry `conversation_id` — ChatConversationScreen needs more
  // (listingType, otherPartyId, title, isOwner, status) to render, which already lives
  // in ChatController.conversations (populated by loadConversations(), same fields
  // chats_list_screen.dart's _openConversation already maps into nav arguments). Push
  // the Chats list immediately as a safe fallback view (Chat is a pushed screen, not a
  // tab, since the Explore-tab rework), then open the specific conversation once its
  // data is available.
  Future<void> _openChatConversation(String conversationId) async {
    Get.toNamed(AppRoutes.chatsList);

    if (!Get.isRegistered<ChatController>()) return;
    final chatCtrl = Get.find<ChatController>();

    ConversationModel? find() =>
        chatCtrl.conversations.firstWhereOrNull((c) => c.id == conversationId);

    var conv = find();
    if (conv == null) {
      // MainScreen.initState() already kicks off its own loadConversations() before this
      // ever runs (and ChatsListScreen's own call no-ops against the same in-flight guard) —
      // calling loadConversations() again here would no-op instantly too. Wait out the
      // existing load instead of firing a redundant one.
      if (chatCtrl.conversationsLoading.value) {
        final done = Completer<void>();
        late final Worker worker;
        worker = ever<bool>(chatCtrl.conversationsLoading, (loading) {
          if (!loading && !done.isCompleted) done.complete();
        });
        await done.future.timeout(const Duration(seconds: 10), onTimeout: () {});
        worker.dispose();
      } else {
        await chatCtrl.loadConversations();
      }
      conv = find();
    }

    if (conv == null) return; // not on page 1 / not found — stays on Chats list, not a dead end

    // Stacked-notification cleanup lives in ChatConversationScreen.initState() instead of
    // here — that runs regardless of HOW the screen was reached (this notification-tap path,
    // or a plain manual tap from chats_list_screen.dart's own conversation list), so it's the
    // one place that reliably fires every time the conversation is actually opened.

    // Already looking at this exact conversation.
    if (Get.currentRoute == AppRoutes.chatConversation &&
        (Get.arguments as Map?)?['conversationId'] == conv.id) {
      return;
    }
    // A DIFFERENT conversation screen is already open — GetX's default preventDuplicates
    // compares by route name only (every conversation uses the same route name), so pushing
    // on top of it would otherwise be silently dropped. Replace it instead of stacking an
    // unbounded number of chat screens from repeated notification taps.
    if (Get.currentRoute == AppRoutes.chatConversation) {
      Get.back();
    }

    Get.toNamed(AppRoutes.chatConversation, arguments: {
      'conversationId': conv.id,
      'listingType': conv.listingType,
      'listingId': conv.listingId,
      'stayTypeId': conv.stayTypeId,
      'otherPartyId': conv.otherPartyId,
      'otherPartyName': conv.otherPartyName,
      'listingTitle': conv.listingTitle,
      'area': conv.area,
      'isOwner': conv.isOwner,
      'status': conv.status,
      'isBlockedByMe': conv.isBlockedByMe,
    });
  }

  /// Clears a conversation's stacked-notification state (recent lines cache + the tray
  /// notification itself, if still showing). Call this whenever the conversation screen is
  /// actually opened — regardless of navigation source — so a message the user has already
  /// read in-app never resurfaces stacked under a future notification for the same thread.
  void dismissChatNotification(String conversationId) {
    StorageService.clearChatStackedLines(conversationId);
    unawaited(_localNotifications.cancel(id: conversationId.hashCode));
  }

  /// Cancels every currently-shown local notification (all are chat notifications — this is
  /// the only kind this app renders via flutter_local_notifications). Call this on session end
  /// (logout, account deletion, forced 401) so a message preview never sits in the OS tray for
  /// an account that's no longer logged in — a real concern on a shared device, where the next
  /// person to log in would otherwise see it.
  Future<void> cancelAllChatNotifications() async {
    try {
      await _localNotifications.cancelAll();
    } catch (_) {}
  }

  Future<void> _registerToken(String token) async {
    await _registrar.register(token);
  }

  Future<void> registerTokenAfterLogin() async {
    // Delay so location permission dialog (shown by LocationController on main screen open)
    // completes first — prevents two system dialogs overlapping on Android 13+.
    await Future.delayed(_askDelay);

    await maybeAskPermission();
    final pending = _remoteClear;
    if (pending != null) await pending;
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) await _registerToken(token);
  }

  static const Duration _askDelay = Duration(seconds: 3);
  static const int maxPermissionAsks = 3;
  static const Duration permissionAskGap = Duration(days: 3);

  static bool askDue({required int asks, required DateTime? lastAt, required DateTime now}) =>
      asks < maxPermissionAsks && (lastAt == null || now.difference(lastAt) >= permissionAskGap);

  bool _neverAsked() {
    try {
      return StorageService.getPermissionAskCount() == 0;
    } catch (_) {
      return false;
    }
  }

  /// Asks again at a sensible moment: at most [maxPermissionAsks] times, [permissionAskGap] apart.
  Future<void> maybeAskPermission() async {
    if (_asking) return;
    _asking = true;
    try {
      if (!StorageService.isLoggedIn) return;
      final asks = StorageService.getPermissionAskCount();
      if (!askDue(asks: asks, lastAt: StorageService.getPermissionAskedAt(), now: DateTime.now())) return;
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.authorized) return;
      StorageService.savePermissionAsk(asks + 1, DateTime.now());
      await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
    } catch (_) {
    } finally {
      _asking = false;
    }
  }

  /// After something the user will want an answer to (enquiry, join request, ride request, new plan).
  static void askAtGoodMoment() {
    if (!Get.isRegistered<NotificationService>()) return;
    try {
      unawaited(NotificationService.to.maybeAskPermission().catchError((_) {}));
    } catch (_) {}
  }

  // Local only: the server removes the tokens on /auth/logout, which PendingLogout delivers.
  // The Firebase delete runs behind, so a slow network never holds logout.
  void clearToken() {
    _registrar.clear();
    StorageService.clearFcmToken();
    _deleteDeviceToken();
  }

  // The next login waits for it, so a late Firebase delete never kills the new session's token.
  Future<void>? _remoteClear;

  void _deleteDeviceToken() {
    final run = () async {
      try {
        await FirebaseMessaging.instance.deleteToken().timeout(const Duration(seconds: 2));
      } catch (_) {}
    }();
    _remoteClear = run;
    unawaited(run.whenComplete(() {
      if (identical(_remoteClear, run)) _remoteClear = null;
    }));
  }

  // A retried logout may delete the Firebase token only while nobody is signed in.
  void _onPendingLogoutSent() {
    if (StorageService.isLoggedIn || _remoteClear != null) return;
    _deleteDeviceToken();
  }

  /// True when the user turned notifications off in system settings.
  Future<bool> isPermissionDenied() async {
    try {
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.denied;
    } catch (_) {
      return false;
    }
  }

  /// A stored token is not needed: a user who denied the permission before a token was ever
  /// saved must still be told. The prompt waits 24 hours after a dismissal.
  static bool promptDue({required bool denied, required DateTime? dismissedAt, required DateTime now}) {
    if (!denied) return false;
    if (dismissedAt != null && now.difference(dismissedAt).inHours < 24) return false;
    return true;
  }

  Future<bool> shouldShowPermissionPrompt() async => promptDue(
        denied: await isPermissionDenied(),
        dismissedAt: StorageService.getNotifPromptDismissedAt(),
        now: DateTime.now(),
      );

  void onPermissionPromptDismissed() =>
      StorageService.saveNotifPromptDismissedAt();

  /// Subscribes to the FCM topic for [districtId] (`district_<id>`), unsubscribing
  /// from the previously-subscribed district topic first if it changed.
  /// Pass null to unsubscribe without subscribing to a new one.
  Future<void> updateDistrictTopic(String? districtId) async {
    final previous = StorageService.getSubscribedDistrictTopic();
    final next = districtId == null
        ? null
        : '${AppConstants.districtTopicPrefix}$districtId';
    if (previous == next) return;

    if (previous != null) {
      try {
        await FirebaseMessaging.instance.unsubscribeFromTopic(previous);
      } catch (e) {
        debugPrint('NotificationService: unsubscribe from $previous failed: $e');
      }
    }

    if (next != null) {
      try {
        await FirebaseMessaging.instance.subscribeToTopic(next);
        await StorageService.saveSubscribedDistrictTopic(next);
        return;
      } catch (e) {
        debugPrint('NotificationService: subscribe to $next failed: $e');
        return; // leave stored topic as-is — retried on next district-change event
      }
    }

    StorageService.clearSubscribedDistrictTopic();
  }

  /// Unsubscribes from the currently-subscribed district topic, if any. Call on logout.
  Future<void> clearDistrictTopic() async {
    final topic = StorageService.getSubscribedDistrictTopic();
    if (topic == null) return;
    StorageService.clearSubscribedDistrictTopic();
    try {
      await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
    } catch (_) {}
  }

  @override
  void onClose() {
    _tokenRefreshSub?.cancel();
    _foregroundMessageSub?.cancel();
    _registrar.dispose();
    super.onClose();
  }
}
