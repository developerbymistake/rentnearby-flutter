import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// RC-11: the profile tiles are built on the shared SectionTile; no Trips-tab hub widget is imported by the profile,
// friends, settings or plan-limits code.
void main() {
  test('no import of trip/widgets/hub under the profile, friends, settings or plan-limits folders', () {
    const roots = ['lib/features/social/a', 'lib/features/friends', 'lib/features/profile_views', 'lib/features/plan_limits'];
    final offenders = <String>[];
    for (final root in roots) {
      final dir = Directory(root);
      if (!dir.existsSync()) continue;
      for (final f in dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        final src = f.readAsStringSync();
        if (src.contains('trip/widgets/hub/')) offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty);
  });

  test('the three profile tiles are the approved soft cards, with a SectionTile skeleton', () {
    final src = File('lib/features/social/a/profile/profile_sections.dart').readAsStringSync();
    expect(src, contains('ProfileLook.cardRadius'));
    expect(src, contains('ProfileLook.cardShadow'));
    final screen = File('lib/features/social/a/profile/seeker_profile_screen.dart').readAsStringSync();
    expect(screen, contains('SectionTile.skeleton'));
  });
}
