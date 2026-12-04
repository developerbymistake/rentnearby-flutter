import 'package:bakhli/services/push_gate.dart';
import 'package:flutter_test/flutter_test.dart';

import 'notify_fakes.dart';

void main() {
  final mine = jwt({'sub': 'AbC-1'});

  test('signed in: only the signed-in user, case ignored', () {
    expect(PushGate.allows({'uid': 'abc-1'}, mine), isTrue);
    expect(PushGate.allows({'uid': 'other'}, mine), isFalse);
    expect(PushGate.allows({'uid': 'other', 'keep': '1'}, mine), isFalse);
    expect(PushGate.allows(<String, dynamic>{}, mine), isFalse);
    expect(PushGate.allows({'keep': '1'}, mine), isFalse);
  });

  test('signed out or undecodable token: only keep', () {
    for (final token in <String?>[null, 'not.a.jwt', '']) {
      expect(PushGate.allows({'uid': 'abc-1'}, token), isFalse, reason: '$token');
      expect(PushGate.allows({'uid': 'abc-1', 'keep': '1'}, token), isTrue, reason: '$token');
    }
  });

  test('the token expiry is not tested, so a wrong phone clock drops nothing', () {
    expect(PushGate.allows({'uid': 'u'}, jwt({'sub': 'u', 'exp': 1})), isTrue);
  });

  test('a read error is retried once and then drops', () async {
    var calls = 0;
    final once = await PushGate.check({'uid': 'abc-1'}, read: () async {
      calls++;
      if (calls == 1) throw StateError('locked');
      return mine;
    });
    expect(once, isTrue);
    expect(calls, 2);
    calls = 0;
    final never = await PushGate.check({'uid': 'abc-1', 'keep': '1'}, read: () async {
      calls++;
      throw StateError('locked');
    });
    expect(never, isFalse);
    expect(calls, 2);
  });

  test('a tap on another account\'s notification goes nowhere', () {
    expect(PushGate.tapAllowed({'uid': 'abc-1'}, mine), isTrue);
    expect(PushGate.tapAllowed({'uid': 'other'}, mine), isFalse);
    expect(PushGate.tapAllowed({'uid': 'abc-1'}, null), isFalse);
    expect(PushGate.tapAllowed({'action_route': '/x'}, mine), isTrue);
  });
}
