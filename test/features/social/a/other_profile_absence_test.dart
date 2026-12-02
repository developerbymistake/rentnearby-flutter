import 'dart:io';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/friends/widgets/friend_button.dart';
import 'package:bakhli/features/social/a/profile/traveller_profile_screen.dart';
import 'package:bakhli/features/social/shared/widgets/travel_level_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../friends/friends_test_kit.dart';
import '../shared/social_test_support.dart';
import 'traveller_profile_screen_test.dart' show traveller;

// RC-8 / RC-9: another person's profile has no count, no level mark, no mutuals, no similar rail, no trips list, and
// exactly ONE floating button in every state (P4a, P4b, P4c, P4d).
void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
    installFriends();
  });
  tearDown(Get.reset);

  for (final (frame, body) in [
    ('P4a', traveller()),
    ('P4b', traveller(state: 'requested')),
    ('P4c', traveller(state: 'friends')),
    ('P4d', traveller(private: true)),
  ]) {
    testWidgets('$frame: nothing but the photo, name, cards and ONE button', (t) async {
      final server = installServer();
      server.on('GET', '/social/travellers/11111111-1111-4111-8111-111111111111', body);
      await pumpSocial(t, const TravellerProfileScreen(userId: '11111111-1111-4111-8111-111111111111'));
      expect(find.byType(FriendButton), findsOneWidget);
      expect(find.byType(GradientPillButton), findsOneWidget);
      expect(find.byType(TravellerLevelMark), findsNothing);
      expect(find.byType(LevelPanelCard), findsNothing);
      for (final word in ['Followers', 'Following', 'follows you', 'Follow back', 'mutual', 'Similar travellers', 'Public trips', 'Buddy']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });
  }

  test('source: the other-profile screen imports no follow, mutuals, discover or trips-section code', () {
    final src = File('lib/features/social/a/profile/traveller_profile_screen.dart').readAsStringSync();
    for (final banned in ['follow_button', 'mutuals_line', 'discover_rail', 'ProfileTripsSection', 'TravellerLevelMark', 'followers', 'MutualsLine']) {
      expect(src.contains(banned), isFalse, reason: banned);
    }
  });
}
