import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract final class QuoteLog {
  static const _channel = MethodChannel('bakhli/quote_pdf');

  static void Function(String message) sink = _logcat;

  static void warn(String message) {
    developer.log(message, name: 'QuotePdf');
    sink(message);
  }

  static void _logcat(String message) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    unawaited(_send(message));
  }

  static Future<void> _send(String message) async {
    try {
      await _channel.invokeMethod<void>('log', {'message': message});
    } catch (_) {}
  }
}
