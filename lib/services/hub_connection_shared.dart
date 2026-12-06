import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:signalr_netcore/iretry_policy.dart';
import 'package:signalr_netcore/signalr_client.dart';

/// Reconnect schedule of the one socket: a foreground first retry waits 0.1-1 s, a background first retry a random 2-30 s
/// (a server restart is not met by every phone at once), then 5 / 10 / 20 / 30 s each times a random 0.5-1.5; it never
/// gives up (no null delay). A server restart hint widens the first delay.
class HubReconnectPolicy implements IRetryPolicy {
  const HubReconnectPolicy({this.random, this.isForeground, this.takeHintMs});

  final Random? random;
  final bool Function()? isForeground;
  final int Function()? takeHintMs;

  static final Random _shared = Random();

  static const int firstMinMs = 2000;
  static const int firstMaxMs = 30000;
  static const int fastMinMs = 100;
  static const int fastMaxMs = 1000;
  static const List<int> laterMs = [5000, 10000, 20000, 30000];
  static const double spreadMin = 0.5;
  static const double spreadMax = 1.5;

  static bool defaultForeground() {
    try {
      final s = WidgetsBinding.instance.lifecycleState;
      return s == null || s == AppLifecycleState.resumed;
    } catch (_) {
      return false;
    }
  }

  static int delayFor(int previousRetryCount, Random random, {bool foreground = false, int hintMs = 0}) {
    if (previousRetryCount <= 0) {
      final base = foreground ? fastMinMs + random.nextInt(fastMaxMs - fastMinMs + 1) : firstMinMs + random.nextInt(firstMaxMs - firstMinMs + 1);
      return base + max(0, hintMs);
    }
    final base = laterMs[min(previousRetryCount - 1, laterMs.length - 1)];
    return (base * (spreadMin + random.nextDouble() * (spreadMax - spreadMin))).round();
  }

  int nextDelayMs(int previousRetryCount) => delayFor(
        previousRetryCount,
        random ?? _shared,
        foreground: (isForeground ?? defaultForeground)(),
        hintMs: previousRetryCount <= 0 ? (takeHintMs?.call() ?? 0) : 0,
      );

  @override
  int? nextRetryDelayInMilliseconds(RetryContext retryContext) => nextDelayMs(retryContext.previousRetryCount);
}

/// After a reconnect the open room revalidates at once; background lists after a further random 0-10 s.
abstract final class HubRevalidateJitter {
  static const int maxMs = 10000;

  static Duration next(Random random, {bool visibleRoomOpen = false}) =>
      visibleRoomOpen ? Duration.zero : Duration(milliseconds: random.nextInt(maxMs + 1));
}

/// A handshake refused with HTTP 401 (expired or revoked token).
bool isHubUnauthorized(Object error) => RegExp(r'(^|\D)401(\D|$)').hasMatch(error.toString());

/// Single-flight connect() guard shared by every session-lifetime hub: concurrent callers await the same attempt.
mixin SingleFlightHubConnect {
  Future<void>? _connecting;

  HubConnection? get currentConnection;
  Future<void> performConnect();

  Future<void> connect() {
    final state = currentConnection?.state;
    if (state != null && state != HubConnectionState.Disconnected) return Future.value();
    final running = _connecting;
    if (running != null) return running;
    late final Future<void> f;
    f = performConnect().whenComplete(() {
      if (identical(_connecting, f)) _connecting = null;
    });
    return _connecting = f;
  }

  void resetConnecting() => _connecting = null;

  /// Starts a fresh attempt even when the current connection is not Disconnected (the supervisor's restart).
  Future<void> reconnectNow() {
    late final Future<void> f;
    f = performConnect().whenComplete(() {
      if (identical(_connecting, f)) _connecting = null;
    });
    return _connecting = f;
  }
}
