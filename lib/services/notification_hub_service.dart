import 'dart:async';

import 'package:get/get.dart';
import '../config/notification_types.dart';
import '../controllers/auth_controller.dart';
import '../controllers/notification_controller.dart';
import '../controllers/plan_controller.dart';
import '../features/buddy/buddy_live.dart';
import '../features/social/shared/social_live.dart';
import '../features/owner_core/session/owner_push_sync.dart';
import '../features/stay/stay_status_sync.dart';
import '../features/taxi/taxi_status_sync.dart';
import '../models/notification_model.dart';
import 'hub_link.dart';
import 'notification_service.dart';
import 'trip_push_sync.dart';
import '../features/face/face_push.dart';

class TaxiRequestSignal {
  final String requestId;
  final int? version;
  final bool reconnected;

  const TaxiRequestSignal({required this.requestId, this.version, this.reconnected = false});
}

abstract interface class TaxiRequestRealtime {
  void subscribeTaxiRequest(String requestId, void Function(TaxiRequestSignal signal) onEvent);

  void unsubscribeTaxiRequest(String requestId);
}

class TaxiRequestSubscriptions implements TaxiRequestRealtime {
  TaxiRequestSubscriptions(this._send);

  static const String subscribeMethod = 'SubscribeTaxiRequest';
  static const String unsubscribeMethod = 'UnsubscribeTaxiRequest';
  static const String changedEvent = 'TaxiRequestChanged';
  static const int knownVersion = 1;

  final Future<void> Function(String method, String requestId) _send;
  final Map<String, void Function(TaxiRequestSignal)> _handlers = {};

  bool isSubscribed(String requestId) => _handlers.containsKey(requestId);

  @override
  void subscribeTaxiRequest(String requestId, void Function(TaxiRequestSignal signal) onEvent) {
    _handlers[requestId] = onEvent;
    unawaited(_send(subscribeMethod, requestId));
  }

  @override
  void unsubscribeTaxiRequest(String requestId) {
    if (_handlers.remove(requestId) != null) unawaited(_send(unsubscribeMethod, requestId));
  }

  // A new or reconnected connection lost every group, and events may have been missed meanwhile.
  void onConnected() {
    for (final e in [..._handlers.entries]) {
      unawaited(_send(subscribeMethod, e.key));
      e.value(TaxiRequestSignal(requestId: e.key, reconnected: true));
    }
  }

  void onEvent(Object? raw) {
    if (raw is! Map) return;
    final v = raw['v'];
    final id = raw['requestId'];
    if (v is! num || v.toInt() != knownVersion || id is! String) return;
    final version = raw['version'];
    _handlers[id]?.call(TaxiRequestSignal(requestId: id, version: version is num ? version.toInt() : null));
  }

  void clear() => _handlers.clear();
}

/// Notification facade over the one socket (`HubLink`): the generic NotificationReceived envelope, taxi request
/// subscriptions, the buddy and social live events and `PlanChanged`. Public API unchanged.
class NotificationHubService extends GetxService implements TaxiRequestRealtime {
  NotificationHubService({HubLink? link}) : _link = link ?? HubLink.instance;

  static NotificationHubService get to => Get.find();

  final HubLink _link;

  late final TaxiRequestSubscriptions taxiRequests = TaxiRequestSubscriptions(_invoke);

  Future<void> _invoke(String method, String requestId) async {
    if (!_link.isConnected) return;
    await _link.invoke(method, [requestId]);
  }

  @override
  void subscribeTaxiRequest(String requestId, void Function(TaxiRequestSignal signal) onEvent) =>
      taxiRequests.subscribeTaxiRequest(requestId, onEvent);

  @override
  void unsubscribeTaxiRequest(String requestId) => taxiRequests.unsubscribeTaxiRequest(requestId);

  final Map<String, void Function(List<Object?>?)> _buddyHandlers = {};

  @override
  void onInit() {
    super.onInit();
    _link.on('NotificationReceived', _onNotification);
    _link.on(TaxiRequestSubscriptions.changedEvent, _onTaxi);
    for (final event in BuddyHubEvents.all) {
      final h = _buddyHandler(event);
      _buddyHandlers[event] = h;
      _link.on(event, h);
    }
    _link.on(SocialLive.hubEvent, SocialLive.onHubEvent);
    _link.on(SocialLive.planEvent, SocialLive.onPlanChangedEvent);
    _link.addConnectedListener(taxiRequests.onConnected);
  }

  @override
  void onClose() {
    _link.off('NotificationReceived', _onNotification);
    _link.off(TaxiRequestSubscriptions.changedEvent, _onTaxi);
    for (final e in _buddyHandlers.entries) {
      _link.off(e.key, e.value);
    }
    _buddyHandlers.clear();
    _link.off(SocialLive.hubEvent, SocialLive.onHubEvent);
    _link.off(SocialLive.planEvent, SocialLive.onPlanChangedEvent);
    _link.removeConnectedListener(taxiRequests.onConnected);
    super.onClose();
  }

  // Put only by MainScreen.initState, so onReady is the first frame with main mounted.
  @override
  void onReady() {
    super.onReady();
    NotificationService.to.markMainReady();
  }

  void Function(List<Object?>?) _buddyHandler(String event) => (args) {
        if (args == null || args.isEmpty || args[0] is! Map) return;
        BuddyPushSync.onHubEvent(event, Map<String, dynamic>.from(args[0] as Map));
      };

  void _onTaxi(List<Object?>? args) {
    if (args == null || args.isEmpty) return;
    taxiRequests.onEvent(args[0]);
  }

  void _onNotification(List<Object?>? args) {
    if (args == null || args.isEmpty) return;
    try {
      final data = Map<String, dynamic>.from(args[0] as Map);
      Get.find<NotificationController>().applyLiveNotification(data);
      if (Get.isRegistered<PlanController>()) Get.find<PlanController>().onPushNotification(data['type'] as String?);
      final hubArgs = NotificationModel.parseArguments(data['actionArguments']);
      TripPushSync.onPush(data['type'] as String?, data['actionRoute'] as String?, hubArgs);
      OwnerPushSync.onPush(NotificationTypeKeys.toWire(data['type'] as String?), data['actionRoute'] as String?, hubArgs);
      FacePush.onPush(data['type'] as String?);
      if (data['type'] == NotificationTypeKeys.roleRequestApproved) {
        Get.find<AuthController>().forceLogout(reason: LogoutReason.roleChanged);
      } else if (data['type'] == NotificationTypeKeys.roleRequestRejected) {
        Get.find<AuthController>().refreshProfile();
      } else if (data['type'] == NotificationTypeKeys.profilePhotoRemoved) {
        Get.find<AuthController>().onPhotosRemovedNotice();
      } else if (NotificationTypeKeys.refreshesStayStatus(data['type'])) {
        StayStatusSync.onReviewResult();
      } else if (NotificationTypeKeys.refreshesTaxiStatus(data['type'])) {
        TaxiStatusSync.onReviewResult();
      }
    } catch (_) {}
  }

  Future<void> connect() => _link.connect();

  /// Logout / account deletion only.
  Future<void> disconnect() async {
    taxiRequests.clear();
    await _link.disconnect();
  }
}
