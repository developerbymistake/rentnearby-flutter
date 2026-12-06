import 'dart:async';

import '../../../../../services/api_service.dart';
import '../../../../../services/storage_service.dart';

/// Counters and timings only, never message text. Names match the server allow-list.
class ChatTelemetryNames {
  static const hubState = 'hub_state';
  static const reconnectMs = 'reconnect_ms';
  static const gapFill = 'gap_fill';
  static const gapFillFail = 'gap_fill_fail';
  static const sendPath = 'send_path';
  static const sendFailed = 'send_failed';
  static const ackMs = 'ack_ms';
  static const parseFail = 'parse_fail';
  static const readRetry = 'read_retry';

  static const Set<String> all = {
    hubState, reconnectMs, gapFill, gapFillFail, sendPath, sendFailed, ackMs, parseFail, readRetry,
  };
}

abstract class ChatTelemetrySink {
  Future<void> send(List<Map<String, dynamic>> events);
}

class ApiChatTelemetrySink implements ChatTelemetrySink {
  @override
  Future<void> send(List<Map<String, dynamic>> events) async {
    final token = StorageService.getToken();
    if (token == null) return;
    await ApiService.sendAs('POST', '/api/v1/social/chat/telemetry', bearer: token, data: {'events': events});
  }
}

class ChatTelemetry {
  ChatTelemetry({
    ChatTelemetrySink? sink,
    DateTime Function()? clock,
    this.maxBuffer = 200,
    this.batchSize = 50,
    this.flushEvery = const Duration(seconds: 60),
    this.minGap = const Duration(seconds: 10),
  })  : _sink = sink ?? ApiChatTelemetrySink(),
        _clock = clock ?? DateTime.now;

  static ChatTelemetry instance = ChatTelemetry();

  final ChatTelemetrySink _sink;
  final DateTime Function() _clock;
  final int maxBuffer;
  final int batchSize;
  final Duration flushEvery;
  final Duration minGap;

  final List<Map<String, dynamic>> _buf = [];
  Timer? _timer;
  DateTime? _lastFlush;
  bool _sending = false;

  int get pending => _buf.length;

  void count(String name, {Map<String, String>? tags}) => _add(name, 1, tags, null);

  void timing(String name, int ms) => _add(name, ms, null, null);

  /// Records only the error type, never its message (it may carry user text).
  void error(String name, Object error, {String? roomId}) =>
      _add(name, 1, {'type': error.runtimeType.toString()}, roomId);

  void start() => _timer ??= Timer.periodic(flushEvery, (_) => flush());

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Logout or role change: drops buffered events and stops the timer so nothing crosses accounts.
  void reset() {
    stop();
    _buf.clear();
    _lastFlush = null;
  }

  /// Call on app pause: sends now, ignoring the minimum gap.
  Future<void> onPause() => flush(force: true);

  Future<void> flush({bool force = false}) async {
    if (_sending || _buf.isEmpty) return;
    final now = _clock();
    if (!force && _lastFlush != null && now.difference(_lastFlush!) < minGap) return;
    _sending = true;
    _lastFlush = now;
    final batch = _buf.take(batchSize).toList();
    _buf.removeRange(0, batch.length);
    try {
      await _sink.send(batch);
    } catch (_) {
      // Telemetry is best effort: drop the batch, never retry-storm.
    } finally {
      _sending = false;
    }
  }

  void _add(String name, int value, Map<String, String>? tags, String? roomId) {
    if (!ChatTelemetryNames.all.contains(name)) return;
    if (_buf.length >= maxBuffer) _buf.removeAt(0);
    _buf.add({
      'name': name,
      'value': value,
      'at': _clock().toUtc().toIso8601String(),
      if (tags != null && tags.isNotEmpty) 'tags': Map<String, String>.from(tags),
      if (roomId != null) 'roomId': roomId,
    });
  }
}
