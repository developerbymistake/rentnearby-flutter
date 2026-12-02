import 'package:bakhli/features/friends/models/friend_models.dart';
import 'package:bakhli/features/friends/screens/friend_requests_screen.dart';
import 'package:bakhli/features/friends/screens/friends_screen.dart';
import 'package:bakhli/features/friends/widgets/friend_button.dart';
import 'package:bakhli/features/friends/widgets/friend_limit_sheet.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/profile_views/profile_views_screen.dart';
import 'package:bakhli/features/social/a/edit/edit_profile_screen.dart';
import 'package:bakhli/features/social/a/profile/seeker_profile_screen.dart';
import 'package:bakhli/features/social/a/profile/traveller_profile_screen.dart';
import 'package:bakhli/features/social/a/settings/notification_settings_screen.dart';
import 'package:bakhli/features/social/a/settings/pages/about_screen.dart';
import 'package:bakhli/features/social/a/settings/pages/community_guidelines_screen.dart';
import 'package:bakhli/features/social/a/settings/pages/help_support_screen.dart';
import 'package:bakhli/features/social/a/settings/pages/send_feedback_screen.dart';
import 'package:bakhli/features/social/a/settings/settings_screen.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/widgets/safety_guidelines_sheet.dart';
import 'package:bakhli/screens/privacy_policy_screen.dart';
import 'package:bakhli/screens/terms_of_service_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/five_sizes.dart';
import '../../outings/data/fake_outing_transport.dart';
import '../../social/a/traveller_profile_screen_test.dart' show traveller;
import '../../social/shared/social_test_support.dart';
import '../friends_test_kit.dart';

// One golden per frame of lane APP-3 (profile_settings_mock.html), files named after the frame ids, at two phone sizes.
// Rendered with --update-goldens --dart-define=UI_SCALE=approved in the W5 render step, then compared with the mock.
const _sizes = [Size(360, 800), Size(411, 891)];

Future<void> _shot(WidgetTester t, String frame, Size size) async {
  await settle(t);
  await expectLater(find.byType(GetMaterialApp), matchesGoldenFile('goldens/${frame}_${sizeLabel(size)}.png'));
  await drain(t);
}

// PersonPhoto loads through flutter_cache_manager, whose store leaves a 10 s cleanup timer: unmount, then run it out.
Future<void> _drainPhotoCache(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 30));
}

Future<void> _scrollDown(WidgetTester t, double by) async {
  await t.drag(find.byType(Scrollable).first, Offset(0, -by));
  await settle(t);
}

// Keeps the "N hours ago" text stable: the newest view is always 2 hours old, gaps kept.
Map<String, dynamic> _viewsFromNow(Map<String, dynamic> body) {
  final items = [for (final i in body['items'] as List) Map<String, dynamic>.from(i as Map)];
  final shift = DateTime.now().toUtc().subtract(const Duration(hours: 2)).difference(DateTime.parse(items.first['viewedAt'] as String));
  for (final i in items) {
    i['viewedAt'] = DateTime.parse(i['viewedAt'] as String).add(shift).toIso8601String();
  }
  return {...body, 'items': items};
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  for (final size in _sizes) {
    group('at ${sizeLabel(size)}', () {
      Future<FakeOutingTransport> me(Map<String, dynamic> body) async => putMe(installServer(), me: body);

      testWidgets('P1', (t) async {
        await me(meJson(about: '', skills: const [], homeCity: null));
        await pumpAtSize(t, const SeekerProfileScreen(), size);
        await _shot(t, 'P1', size);
      });

      testWidgets('P1b', (t) async {
        final tr = await me(meJson());
        tr.when('GET', OutingPaths.friendQuota, (_) => OutingWire(status: 200, body: envelope(sample('friend_quota.json'))));
        await pumpAtSize(t, const SeekerProfileScreen(), size);
        await _shot(t, 'P1b', size);
      });

      testWidgets('P2', (t) async {
        await me(meJson());
        await pumpAtSize(t, const SeekerProfileScreen(), size);
        await _scrollDown(t, 2000);
        await _shot(t, 'P2', size);
      });

      testWidgets('P2+', (t) async {
        await me(meJson());
        await pumpAtSize(t, const SeekerProfileScreen(), size);
        await _scrollDown(t, 450);
        await _shot(t, 'P2+', size);
      });

      testWidgets('PV1', (t) async {
        putSeeker();
        installServer().on('GET', '/social/profile-views', _viewsFromNow(sample('profile_views_free.json')));
        await pumpAtSize(t, const ProfileViewsScreen(), size);
        await _shot(t, 'PV1', size);
      });

      testWidgets('PV2', (t) async {
        putSeeker();
        installServer().on('GET', '/social/profile-views', {..._viewsFromNow(sample('profile_views_plus.json')), 'nextCursor': null});
        await pumpAtSize(t, const ProfileViewsScreen(), size);
        await _shot(t, 'PV2', size);
        await _drainPhotoCache(t);
      });

      testWidgets('P3', (t) async {
        putSeeker();
        final server = installServer();
        server.on('GET', '/social/me', socialMeJson(profile: {...myProfileJson(), 'about': '', 'skills': [], 'homeCity': null}));
        Get.put(SocialMeController(), permanent: true);
        await pumpAtSize(t, const EditProfileScreen(), size);
        await _shot(t, 'P3', size);
      });

      for (final (frame, body) in [
        ('P4a', traveller()),
        ('P4c', traveller(state: 'friends')),
        ('P4d', traveller(private: true)),
      ]) {
        testWidgets(frame, (t) async {
          putSeeker();
          installFriends();
          installServer().on('GET', '/social/travellers/11111111-1111-4111-8111-111111111111', body);
          await pumpAtSize(t, const TravellerProfileScreen(userId: '11111111-1111-4111-8111-111111111111'), size);
          await _shot(t, frame, size);
        });
      }

      testWidgets('P4b', (t) async {
        putSeeker();
        final tr = installFriends();
        tr.when('POST', OutingPaths.friendRequests, (_) => envelope(sample('friend_request_created.json')));
        installServer().on('GET', '/social/travellers/11111111-1111-4111-8111-111111111111', traveller());
        await pumpPhoneWithToast(t, const TravellerProfileScreen(userId: '11111111-1111-4111-8111-111111111111'), size);
        await t.tap(find.byKey(FriendButton.addKey));
        await t.pump(const Duration(milliseconds: 400));
        await _shot(t, 'P4b', size);
      });

      testWidgets('P5', (t) async {
        installFriends().when('GET', OutingPaths.friendRequests, (_) => page([received('r1', 'u1', 'Aman Rawat'), received('r2', 'u2', 'Riya Sen')]));
        await pumpAtSize(t, const FriendRequestsScreen(), size);
        await _shot(t, 'P5', size);
      });

      testWidgets('P5b', (t) async {
        installFriends().when('GET', OutingPaths.friendRequests,
            (_) => page([sent('s1', 'u1', 'Niharika Rao'), sent('s2', 'u2', 'Megha Iyer'), sent('s3', 'u3', 'Sharon Paul'), sent('s4', 'u4', 'Simrat Kaur')]));
        await pumpAtSize(t, const FriendRequestsScreen(box: FriendRequestBox.sent), size);
        await _shot(t, 'P5b', size);
      });

      testWidgets('P5c', (t) async {
        installFriends().when('GET', OutingPaths.friendRequests, (_) => page(const []));
        await pumpAtSize(t, const FriendRequestsScreen(box: FriendRequestBox.sent), size);
        await _shot(t, 'P5c', size);
      });

      testWidgets('P6', (t) async {
        installFriends().when('GET', OutingPaths.friends, (_) => page([friend('k1', 'Karan Mehta'), friend('s1', 'Sneha Kapoor'), friend('v1', 'Vikram Negi')], count: 12));
        await pumpAtSize(t, const FriendsScreen(), size);
        await _shot(t, 'P6', size);
      });

      testWidgets('P7', (t) async {
        final now = DateTime.now().toUtc();
        await pumpAtSize(
          t,
          Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: FriendLimitSheet(
                variant: FriendLimitVariant.dailyFree,
                data: FriendLimitData(used: 2, max: 2, availableAt: now.add(const Duration(hours: 11, minutes: 52)), serverNow: now, canUpgrade: true),
              ),
            ),
          ),
          size,
        );
        await _shot(t, 'P7', size);
      });

      testWidgets('P8', (t) async {
        await me(meJson());
        await pumpAtSize(t, const SettingsScreen(), size);
        await _shot(t, 'P8', size);
      });

      testWidgets('P8b', (t) async {
        await me(meJson());
        await pumpAtSize(t, const SettingsScreen(), size);
        await _scrollDown(t, 3000);
        await _shot(t, 'P8b', size);
      });

      testWidgets('P9', (t) async {
        await me(meJson());
        await pumpAtSize(t, const NotificationSettingsScreen(), size);
        await _shot(t, 'P9', size);
      });

      testWidgets('P10', (t) async {
        await me(meJson());
        await pumpAtSize(t, const SettingsScreen(), size);
        await t.ensureVisible(find.byKey(SettingsScreen.policyKey));
        await t.tap(find.byKey(SettingsScreen.policyKey));
        await _shot(t, 'P10', size);
      });

      testWidgets('P11', (t) async {
        installServer();
        await pumpAtSize(t, const SendFeedbackScreen(), size);
        await _shot(t, 'P11', size);
      });

      testWidgets('G1', (t) async {
        await pumpAtSize(t, const PrivacyPolicyScreen(), size);
        await _shot(t, 'G1', size);
      });

      testWidgets('G1b', (t) async {
        await pumpAtSize(t, const PrivacyPolicyScreen(), size);
        await _scrollDown(t, 1600);
        await _shot(t, 'G1b', size);
      });

      testWidgets('G2', (t) async {
        await pumpAtSize(t, const TermsOfServiceScreen(), size);
        await _shot(t, 'G2', size);
      });

      testWidgets('G3', (t) async {
        await pumpAtSize(t, const CommunityGuidelinesScreen(), size);
        await _shot(t, 'G3', size);
      });

      testWidgets('G4', (t) async {
        await pumpAtSize(t, Scaffold(body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => SafetyGuidelinesSheet.showReadOnly(c), child: const Text('open'))))), size);
        await t.tap(find.text('open'));
        await _shot(t, 'G4', size);
      });

      testWidgets('G5', (t) async {
        await pumpAtSize(t, const HelpSupportScreen(), size);
        await _shot(t, 'G5', size);
      });

      testWidgets('G6', (t) async {
        await pumpAtSize(t, const AboutScreen(), size);
        await _shot(t, 'G6', size);
      });
    });
  }
}

Future<void> pumpPhoneWithToast(WidgetTester t, Widget w, Size size) async {
  await t.pumpWidget(const SizedBox.shrink());
  await pumpSocial(t, w, size: size);
}
