import 'dart:async';

import '../../../../buddy/shared/buddy_result.dart';
import '../models/chat_models.dart';
import 'chat_telemetry.dart';

/// Applies one afterSeq page; true when the head is reached and no further page is needed.
typedef ApplyPage = bool Function(MessagesPage page, int after);

/// The single reader of "what did I miss" for the open room: one fill at a time (a call during a fill asks for one more pass),
/// page after page, and a failed or hole-leaving pass is retried on a backoff while the room is open and the app is in front.
class GapFiller {
  GapFiller({
    required this.fetch,
    required this.contiguous,
    required this.hasHole,
    required this.apply,
    required this.isActive,
    required this.foreground,
    this.onStalled,
    Timer Function(Duration, void Function())? schedule,
    ChatTelemetry? telemetry,
    this.backoff = const [Duration(seconds: 1), Duration(seconds: 2), Duration(seconds: 5), Duration(seconds: 10)],
    this.maxAttempts = 6,
  })  : _schedule = schedule ?? Timer.new,
        _telemetry = telemetry ?? ChatTelemetry.instance;

  final Future<BuddyResult<MessagesPage>> Function(int after) fetch;
  final int Function() contiguous;
  final bool Function() hasHole;
  final ApplyPage apply;
  final bool Function() isActive;
  final bool Function() foreground;
  final void Function(bool stalled)? onStalled;
  final List<Duration> backoff;
  final int maxAttempts;
  final Timer Function(Duration, void Function()) _schedule;
  final ChatTelemetry _telemetry;

  bool _running = false;
  bool _again = false;
  bool _disposed = false;
  bool _stalled = false;
  int _attempt = 0;
  Timer? _retry;

  bool get running => _running;

  bool get stalled => _stalled;

  int get attempts => _attempt;

  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _retry = null;
  }

  /// [freshStart]: the network may be back (resume, reconnect, manual retry), so the backoff starts over.
  Future<void> fill({bool freshStart = false}) async {
    if (_disposed) return;
    if (freshStart) {
      _attempt = 0;
      _setStalled(false);
    }
    if (_running) {
      _again = true;
      return;
    }
    _retry?.cancel();
    _retry = null;
    _running = true;
    var ok = true;
    try {
      do {
        _again = false;
        final before = contiguous();
        ok = await _pass();
        if (!_live) return;
        if (!ok) break;
        if (hasHole()) {
          if (contiguous() > before) {
            _again = true;
          } else {
            ok = false;
            break;
          }
        }
      } while (_again);
    } finally {
      _running = false;
    }
    if (!_live) return;
    if (ok) {
      _attempt = 0;
      _setStalled(false);
    } else {
      _scheduleRetry();
    }
  }

  bool get _live => !_disposed && isActive();

  Future<bool> _pass() async {
    var cursor = contiguous();
    while (true) {
      final r = await fetch(cursor);
      if (!_live) return true;
      if (r is! BuddyOk<MessagesPage>) {
        _telemetry.count(ChatTelemetryNames.gapFillFail);
        return false;
      }
      if (r.value.items.isNotEmpty) _telemetry.count(ChatTelemetryNames.gapFill);
      final done = apply(r.value, cursor);
      final next = contiguous();
      if (done || next <= cursor) return true;
      cursor = next;
    }
  }

  void _scheduleRetry() {
    if (_attempt >= maxAttempts) {
      _setStalled(true);
      return;
    }
    final wait = backoff[_attempt < backoff.length ? _attempt : backoff.length - 1];
    _attempt++;
    _retry = _schedule(wait, () {
      _retry = null;
      if (!_live) return;
      if (!foreground()) return;
      unawaited(fill());
    });
  }

  void _setStalled(bool v) {
    if (_stalled == v) return;
    _stalled = v;
    onStalled?.call(v);
  }
}
