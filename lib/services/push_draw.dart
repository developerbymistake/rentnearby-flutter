import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../features/buddy/buddy_live.dart';
import 'enquiry_nudge_push.dart';
import 'taxi_ring_service.dart';

abstract class PushNotifier implements TaxiRingNotifier {
  Future<List<ActiveNotification>> active();
}

class PluginPushNotifier extends PluginTaxiRingNotifier implements PushNotifier {
  PluginPushNotifier(super.plugin);

  @override
  Future<List<ActiveNotification>> active() => plugin.getActiveNotifications();
}

/// Clears the tray line of a chat room (tag dm:<room id without hyphens>, id 0) once the room is seen or read elsewhere.
abstract final class RoomTray {
  static PushNotifier? notifier;

  static String tagFor(String roomId) => 'dm:${roomId.replaceAll('-', '').toLowerCase()}';

  static Future<void> cancelRoom(String roomId, {PushNotifier? via}) async {
    final n = via ?? notifier;
    if (n == null || roomId.isEmpty) return;
    try {
      await n.cancel(0, tagFor(roomId));
    } catch (_) {}
  }
}

/// Everything the app draws itself apart from the ringing ring. Used by the foreground and the background isolate.
abstract final class PushDraw {
  static const String generalChannelId = 'general_notifications';
  static const String generalChannelName = 'General notifications';
  static const String icon = '@mipmap/ic_launcher';

  static const AndroidNotificationChannel generalChannel = AndroidNotificationChannel(
    generalChannelId,
    generalChannelName,
    description: 'Status updates and other alerts',
    importance: Importance.high,
  );

  /// The background and killed-app path. The caller has already passed the gate.
  static Future<void> background(
    Map<String, dynamic> data,
    PushNotifier notifier, {
    required TaxiRingService Function() rings,
  }) async {
    final ring = TaxiRingPush.tryParse(data);
    if (ring != null) {
      final result = await rings().handle(data);
      if (ring.kind == TaxiRingKind.end) {
        await generic(notifier, data);
      } else {
        await TaxiRingAckClient.within(result.ack);
      }
      return;
    }
    if (TaxiRingPush.isUnreadableRing(data)) return;
    final hostNudge = EnquiryNudgePush.tryParse(data);
    if (hostNudge != null) return nudge(notifier, hostNudge);
    await generic(notifier, data);
  }

  // The same key already on screen means this push arrived twice.
  static Future<bool> isShown(PushNotifier notifier, Map<String, dynamic> data, {String? tag}) async {
    final key = data['key']?.toString() ?? '';
    if (key.isEmpty) return false;
    try {
      for (final n in await notifier.active()) {
        if (tag != null && n.tag != tag) continue;
        final payload = n.payload;
        if (payload == null) continue;
        try {
          final decoded = jsonDecode(payload);
          if (decoded is Map && decoded['key']?.toString() == key) return true;
        } catch (_) {}
      }
    } catch (_) {}
    return false;
  }

  static Future<void> nudge(PushNotifier notifier, EnquiryNudgePush push) async {
    if (await isShown(notifier, push.data)) return;
    await notifier.show(
      EnquiryNudgePush.idFor(push.enquiryId),
      push.title,
      push.body,
      EnquiryNudgePush.details(),
      EnquiryNudgePush.payload(push),
    );
  }

  static Future<void> generic(PushNotifier notifier, Map<String, dynamic> data) async {
    final title = data['title']?.toString() ?? '';
    final body = data['body']?.toString() ?? '';
    if (title.isEmpty && body.isEmpty) return;
    final payload = jsonEncode(data);
    final ring = TaxiRingPush.tryParse(data);
    if (ring != null && ring.kind == TaxiRingKind.end) {
      await notifier.show(TaxiRingNotification.id, title, body, TaxiRingNotification.endDetails(ring), payload);
      return;
    }
    final tag = switch (data['tag']?.toString()) { final String t when t.isNotEmpty => t, _ => null };
    if (await isShown(notifier, data, tag: tag)) return;
    final id = tag != null
        ? 0
        : (BuddyPushSync.isBuddyPush(data) ? BuddyPushSync.localNotificationId(data) : payload.hashCode);
    try {
      await notifier.show(
        id,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            generalChannelId,
            generalChannelName,
            importance: Importance.high,
            priority: Priority.high,
            autoCancel: true,
            icon: icon,
            tag: tag,
            styleInformation: BigTextStyleInformation(body),
          ),
        ),
        payload,
      );
    } catch (_) {
      await notifier.show(
        id,
        title,
        body,
        NotificationDetails(android: AndroidNotificationDetails(generalChannelId, generalChannelName, tag: tag)),
        payload,
      );
    }
  }
}
