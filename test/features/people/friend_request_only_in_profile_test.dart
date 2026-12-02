import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Owner rule (EXPLORE_ARCH 5.2 line 5): a friend request is sent ONLY from inside the traveller profile.
const _allowed = {
  'lib/features/social/a/profile/traveller_profile_screen.dart',
  'lib/features/friends/widgets/friend_button.dart',
};

String _rel(File f) => f.path.replaceAll('\\', '/');

void main() {
  test('FriendButton( and FriendActions.send appear only in the profile and the button itself', () {
    final offenders = <String>[];
    for (final e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final rel = _rel(e);
      if (_allowed.contains(rel)) continue;
      final text = e.readAsStringSync();
      if (text.contains('FriendButton(') || text.contains('FriendActions.send')) offenders.add(rel);
    }
    expect(offenders, isEmpty, reason: 'friend request controls outside the traveller profile');
  });

  test('the profile has exactly one FriendButton', () {
    final text = File('lib/features/social/a/profile/traveller_profile_screen.dart').readAsStringSync();
    expect('FriendButton('.allMatches(text).length, 1);
  });

  test('no people widget imports the friend button', () {
    for (final e in Directory('lib/features/people').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      expect(e.readAsStringSync().contains('friend_button.dart'), isFalse, reason: e.path);
    }
  });
}
