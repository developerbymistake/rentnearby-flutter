import 'dart:math';

import 'package:bakhli/services/hub_connection_shared.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:signalr_netcore/iretry_policy.dart';

void main() {
  test('first retry is a random 2-30 s, never 0 (no reconnect storm after a restart)', () {
    final r = Random(7);
    final seen = <int>{};
    for (var i = 0; i < 2000; i++) {
      final d = HubReconnectPolicy.delayFor(0, r);
      expect(d, inInclusiveRange(2000, 30000));
      seen.add(d ~/ 1000);
    }
    expect(seen.length, greaterThan(20), reason: 'spread over the window');
  });

  test('later retries are 5 / 10 / 20 / 30 s times 0.5-1.5 and never stop', () {
    final r = Random(11);
    const bases = [5000, 10000, 20000, 30000, 30000, 30000];
    for (var n = 1; n <= bases.length; n++) {
      for (var i = 0; i < 500; i++) {
        final d = HubReconnectPolicy.delayFor(n, r);
        expect(d, inInclusiveRange((bases[n - 1] * 0.5).floor(), (bases[n - 1] * 1.5).ceil()), reason: 'retry $n');
      }
    }
    final policy = HubReconnectPolicy(random: Random(1));
    expect(policy.nextRetryDelayInMilliseconds(RetryContext(0, 500, Exception('x'))), isNotNull);
  });

  policyTests();

  test('revalidation after a reconnect waits a random 0-10 s', () {
    final r = Random(3);
    for (var i = 0; i < 1000; i++) {
      expect(HubRevalidateJitter.next(r).inMilliseconds, inInclusiveRange(0, 10000));
    }
  });
}

void policyTests() {
  test('foreground first retry is 0.1-1 s, background keeps the wide 2-30 s spread', () {
    final r = Random(5);
    for (var i = 0; i < 1000; i++) {
      expect(HubReconnectPolicy.delayFor(0, r, foreground: true), inInclusiveRange(100, 1000));
      expect(HubReconnectPolicy.delayFor(0, r), inInclusiveRange(2000, 30000));
    }
  });

  test('after 3 consecutive failures the wide spread is kept even in the foreground', () {
    final r = Random(9);
    for (var i = 0; i < 500; i++) {
      expect(HubReconnectPolicy.delayFor(3, r, foreground: true), inInclusiveRange(10000, 30000));
    }
  });

  test('a restart hint widens only the first delay', () {
    final r = Random(2);
    expect(HubReconnectPolicy.delayFor(0, r, foreground: true, hintMs: 5000), inInclusiveRange(5100, 6000));
    expect(HubReconnectPolicy.delayFor(1, r, foreground: true, hintMs: 5000), inInclusiveRange(2500, 7500));
  });

  test('the visible room revalidates at once, a background list stays jittered', () {
    expect(HubRevalidateJitter.next(Random(1), visibleRoomOpen: true), Duration.zero);
    expect(HubRevalidateJitter.next(Random(1)).inMilliseconds, inInclusiveRange(0, 10000));
  });

  test('401 detection', () {
    expect(isHubUnauthorized('was not upgraded to websocket, HTTP status code: 401'), isTrue);
    expect(isHubUnauthorized('timeout 4010 ms'), isFalse);
  });
}
