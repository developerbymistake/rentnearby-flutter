import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get_storage/get_storage.dart';

import '../design/design.dart';
import '../features/buddy/buddy_live.dart';
import 'enquiry_nudge_push.dart';
import 'storage_service.dart';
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
  static const String chatChannelId = 'chat_messages';
  static const String chatChannelName = 'Chat messages';
  static const String generalChannelId = 'general_notifications';
  static const String generalChannelName = 'General notifications';
  static const String icon = '@mipmap/ic_launcher';
  static const int _maxStackedLines = 8;

  static const AndroidNotificationChannel chatChannel = AndroidNotificationChannel(
    chatChannelId,
    chatChannelName,
    description: 'Notifications for new chat messages',
    importance: Importance.high,
  );

  static const AndroidNotificationChannel generalChannel = AndroidNotificationChannel(
    generalChannelId,
    generalChannelName,
    description: 'Status updates and other alerts',
    importance: Importance.high,
  );

  static String? conversationOf(Map<String, dynamic> data) => switch (data['conversation_id']) {
        final String id when id.isNotEmpty => id,
        _ => null,
      };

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
    final conversationId = conversationOf(data);
    if (conversationId != null) {
      try {
        await GetStorage.init();
      } catch (_) {}
      return chat(notifier, conversationId, data);
    }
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

  // Stacks the lines of one conversation into one notification; the payload stays the bare conversation id.
  static Future<void> chat(PushNotifier notifier, String conversationId, Map<String, dynamic> data) async {
    final title = data['title']?.toString() ?? 'New message';
    final body = data['body']?.toString() ?? '';
    final messageId = data['message_id']?.toString() ?? '';

    var stored = <Map<String, dynamic>>[];
    try {
      stored = StorageService.getChatStackedLines(conversationId);
    } catch (_) {}
    if (messageId.isNotEmpty && stored.any((m) => m['id'] == messageId)) return;
    stored.add({'text': body, 'timestamp': DateTime.now().millisecondsSinceEpoch, if (messageId.isNotEmpty) 'id': messageId});
    final stacked = stored.length > _maxStackedLines ? stored.sublist(stored.length - _maxStackedLines) : stored;
    try {
      await StorageService.saveChatStackedLines(conversationId, stacked);
    } catch (_) {}

    Uint8List? avatar;
    try {
      avatar = await _initialAvatar(title);
    } catch (_) {}
    final sender = Person(key: conversationId, name: title, icon: avatar == null ? null : ByteArrayAndroidIcon(avatar));
    final messages = [
      for (final m in stacked)
        Message(m['text'] as String, DateTime.fromMillisecondsSinceEpoch(m['timestamp'] as int), sender),
    ];

    await notifier.show(
      conversationId.hashCode,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          chatChannelId,
          chatChannelName,
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: MessagingStyleInformation(
            const Person(name: 'You'),
            groupConversation: false,
            messages: messages,
          ),
          largeIcon: avatar == null ? null : ByteArrayAndroidBitmap(avatar),
          autoCancel: true,
        ),
      ),
      conversationId,
    );
  }

  // The same fixed circle and white initial as the chat list.
  static Future<Uint8List> _initialAvatar(String senderName) async {
    const size = 128.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, size, size));
    canvas.drawCircle(const Offset(size / 2, size / 2), size / 2, Paint()..color = DesignColors.primary);
    final initial = senderName.trim().isNotEmpty ? senderName.trim()[0].toUpperCase() : '?';
    final textPainter = TextPainter(
      text: TextSpan(
        text: initial,
        style: const TextStyle(
          fontFamily: FitnessAppTheme.fontName,
          color: DesignColors.onPrimary,
          fontSize: size * 0.45,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, Offset((size - textPainter.width) / 2, (size - textPainter.height) / 2));
    final image = await recorder.endRecording().toImage(size.toInt(), size.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }
}
