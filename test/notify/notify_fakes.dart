import 'dart:convert';

import 'package:bakhli/services/push_draw.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

String jwt(Map<String, dynamic> payload) {
  String seg(Map<String, dynamic> m) => base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return '${seg({'alg': 'HS256', 'typ': 'JWT'})}.${seg(payload)}.signature';
}

class Shown {
  Shown(this.id, this.title, this.body, this.details, this.payload);
  final int id;
  final String title;
  final String body;
  final NotificationDetails details;
  final String? payload;
}

class FakeNotifier implements PushNotifier {
  final List<Shown> shown = [];
  final List<String> cancelled = [];

  @override
  Future<void> show(int id, String title, String body, NotificationDetails details, String? payload) async =>
      shown.add(Shown(id, title, body, details, payload));

  @override
  Future<void> cancel(int id, String tag) async => cancelled.add(tag);

  @override
  Future<List<ActiveNotification>> active() async =>
      [for (final s in shown) ActiveNotification(id: s.id, tag: s.details.android?.tag, payload: s.payload)];
}
