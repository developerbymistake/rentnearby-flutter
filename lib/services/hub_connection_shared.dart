import 'dart:math';

import 'package:signalr_netcore/iretry_policy.dart';
import 'package:signalr_netcore/signalr_client.dart';

/// Reconnect schedule of the one socket (R-M3): the first retry waits a random 2-30 s so a server restart is not met by
/// every phone at once, then 5 / 10 / 20 / 30 s each times a random 0.5-1.5; it never gives up (no null delay).
class HubReconnectPolicy implements IRetryPolicy {
  const HubReconnectPolicy({this.random});

  final Random? random;

  static final Random _shared = Random();

  static const int firstMinMs = 2000;
  static const int firstMaxMs = 30000;
  static const List<int> laterMs = [5000, 10000, 20000, 30000];
  static const double spreadMin = 0.5;
  static const double spreadMax = 1.5;

  static int delayFor(int previousRetryCount, Random random) {
    if (previousRetryCount <= 0) return firstMinMs + random.nextInt(firstMaxMs - firstMinMs + 1);
    final base = laterMs[min(previousRetryCount - 1, laterMs.length - 1)];
    return (base * (spreadMin + random.nextDouble() * (spreadMax - spreadMin))).round();
  }

  @override
  int? nextRetryDelayInMilliseconds(RetryContext retryContext) => delayFor(retryContext.previousRetryCount, random ?? _shared);
}

/// After a reconnect only the visible screen revalidates, after a further random 0-10 s.
abstract final class HubRevalidateJitter {
  static const int maxMs = 10000;

  static Duration next(Random random) => Duration(milliseconds: random.nextInt(maxMs + 1));
}

/// Single-flight connect() guard shared by every session-lifetime hub: concurrent callers await the same attempt.
mixin SingleFlightHubConnect {
  Future<void>? _connecting;

  HubConnection? get currentConnection;
  Future<void> performConnect();

  Future<void> connect() {
    final state = currentConnection?.state;
    if (state != null && state != HubConnectionState.Disconnected) return Future.value();
    return _connecting ??= performConnect().whenComplete(() => _connecting = null);
  }

  void resetConnecting() => _connecting = null;
}
