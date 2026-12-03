import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/plan_controller.dart';
import 'package:bakhli/design/extra/ext_buddy.dart';
import 'package:bakhli/features/buddy/buddy_strings.dart';
import 'package:bakhli/features/friends/controllers/friend_quota_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart' show OutingKind;
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/profile_views/profile_views_pill.dart';
import 'package:bakhli/features/social/a/profile/profile_sections.dart';
import 'package:bakhli/features/social/a/profile/profile_strings.dart';
import 'package:bakhli/features/social/a/profile/seeker_profile_screen.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/features/social/shared/widgets/travel_level_widgets.dart';
import 'package:bakhli/models/my_plan_model.dart';
import 'package:bakhli/screens/profile_screen.dart';
import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/five_sizes.dart';
import '../../friends/friends_test_kit.dart';
import '../../outings/data/fake_outing_transport.dart';
import '../shared/social_test_support.dart';

final _pages = [
  GetPage(name: AppRoutes.settings, page: () => const Scaffold(body: Text('SETTINGS'))),
  GetPage(name: AppRoutes.editProfile, page: () => const Scaffold(body: Text('EDIT'))),
  GetPage(name: AppRoutes.myFiledReports, page: () => const Scaffold(body: Text('REPORTS'))),
  GetPage(name: AppRoutes.plansBilling, page: () => const Scaffold(body: Text('PLANS'))),
  GetPage(name: OutingRouteNames.myOutings, page: () => Scaffold(body: Text('MY OUTINGS ${(Get.arguments as Map?)?[OutingRouteArgs.chip]}'))),
  GetPage(name: OutingRouteNames.friends, page: () => const Scaffold(body: Text('FRIENDS'))),
  GetPage(name: OutingRouteNames.friendRequests, page: () => Scaffold(body: Text('REQUESTS ${(Get.arguments as Map?)?[OutingRouteArgs.tab]}'))),
  GetPage(name: OutingRouteNames.profileViews, page: () => const Scaffold(body: Text('VIEWS'))),
  GetPage(name: AppRoutes.travelLevels, page: () => const Scaffold(body: Text('LEVELS'))),
  GetPage(name: AppRoutes.chatsList, page: () => const Scaffold(body: Text('CHATS'))),
];

const Size _tall = Size(392, 2400);

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  test('age from birth month and year', () {
    expect(SeekerProfileScreen.ageOf(5, 2001, DateTime(2026, 12, 2)), 25);
    expect(SeekerProfileScreen.ageOf(12, 2001, DateTime(2026, 11, 2)), 24);
    expect(SeekerProfileScreen.ageOf(0, 0), isNull);
  });

  testWidgets('P1: cover with eye pill and gear, name and age, level chip, stats card, completion card, Plus banner; no LevelPanelCard', (t) async {
    await putMe(installServer());
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.byKey(SeekerProfileScreen.coverKey), findsOneWidget);
    expect(find.byType(ProfileViewsPill), findsOneWidget);
    expect(find.byKey(SeekerProfileScreen.settingsKey), findsOneWidget);
    expect(find.textContaining('Neha Bisht, '), findsOneWidget);
    expect(find.byType(LevelChip), findsOneWidget);
    expect(find.byKey(SeekerProfileScreen.editKey), findsOneWidget);
    expect(find.byKey(ProfileProgressCard.barKey), findsOneWidget);
    expect(find.byType(ProfileTile), findsNWidgets(3));
    expect(find.text(ProfileStrings.plusTitle), findsOneWidget);
    expect(find.text(ProfileStrings.getPlus), findsOneWidget);
    expect(find.byType(LevelPanelCard), findsNothing, reason: 'RC-10');
    expect(find.text('Followers'), findsNothing);
    expect(find.text('Following'), findsNothing);
    final stats = t.getRect(find.byKey(ProfileTiles.tilesKey));
    expect(stats.top, lessThan(t.getRect(find.byKey(SeekerProfileScreen.coverKey)).bottom), reason: 'the stats card overlaps the cover');
    final pill = find.byKey(ProfileViewsPill.pillKey);
    expect(find.descendant(of: pill, matching: find.text('2')), findsOneWidget);
    await drain(t);
  });

  testWidgets('P1: stats show the numbers and open My Trips (plans), Friends and Friend requests', (t) async {
    await putMe(installServer(), me: meJson(friends: 12, friendRequests: 2, plansUsed: 3, eventsUsed: 1));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.descendant(of: find.byKey(ProfileTiles.tripsKey), matching: find.text('3')), findsOneWidget);
    expect(find.descendant(of: find.byKey(ProfileTiles.friendsKey), matching: find.text('12')), findsOneWidget);
    expect(find.descendant(of: find.byKey(ProfileTiles.requestsKey), matching: find.text('2')), findsOneWidget);
    expect(find.descendant(of: find.byKey(ProfileTiles.requestsKey), matching: find.byKey(ProfileTile.dotKey)), findsOneWidget);
    for (final (key, page) in [
      (ProfileTiles.tripsKey, 'MY OUTINGS ${OutingKind.plan.wire}'),
      (ProfileTiles.friendsKey, 'FRIENDS'),
      (ProfileTiles.requestsKey, 'REQUESTS null'),
      (SeekerProfileScreen.myTripsKey, 'MY OUTINGS ${OutingKind.plan.wire}'),
      (SeekerProfileScreen.myEventsKey, 'MY OUTINGS ${OutingKind.event.wire}'),
    ]) {
      await t.tap(find.byKey(key));
      await settle(t);
      expect(find.text(page), findsOneWidget);
      Get.back();
      await settle(t);
    }
    await t.tap(find.byKey(ProfileViewsPill.pillKey));
    await settle(t);
    expect(find.text('VIEWS'), findsOneWidget);
    await drain(t);
  });

  testWidgets('no red dot without requests; Edit profile and a tap on the cover open Edit profile', (t) async {
    await putMe(installServer(), me: meJson(friendRequests: 0));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.byKey(ProfileTile.dotKey), findsNothing);
    for (final target in [find.byKey(SeekerProfileScreen.editKey), find.byKey(SeekerProfileScreen.coverKey)]) {
      await t.tap(target);
      await settle(t);
      expect(find.text('EDIT'), findsOneWidget);
      Get.back();
      await settle(t);
    }
    await drain(t);
  });

  testWidgets('G7: Trips stat and My Trips tile count plans created AND joined (joined 3, made 0 -> 3)', (t) async {
    await putMe(installServer(), me: meJson(plansUsed: 0, eventsUsed: 0, joinedPlans: 3));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.descendant(of: find.byKey(ProfileTiles.tripsKey), matching: find.text('3')), findsOneWidget);
    expect(find.descendant(of: find.byKey(SeekerProfileScreen.myTripsKey), matching: find.text(ProfileStrings.plans(3))), findsOneWidget);
    expect(find.descendant(of: find.byKey(SeekerProfileScreen.myEventsKey), matching: find.text(ProfileStrings.events(0))), findsOneWidget);
    await drain(t);
  });

  testWidgets('G7: Trips is plans only; events are counted on the My Events tile', (t) async {
    await putMe(installServer(), me: meJson(plansUsed: 2, eventsUsed: 1, joinedPlans: 3, joinedEvents: 2));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.descendant(of: find.byKey(ProfileTiles.tripsKey), matching: find.text('5')), findsOneWidget);
    expect(find.text(ProfileStrings.plans(5)), findsOneWidget);
    expect(find.text(ProfileStrings.events(3)), findsOneWidget);
    await drain(t);
  });

  test('G7: MeCounts reads joinedPlans / joinedEvents, missing = 0, kept by the copy helpers', () {
    final c = MeCounts.fromJson({'friends': 1, 'joinedPlans': 4, 'joinedEvents': 2});
    expect((c.joinedPlans, c.joinedEvents), (4, 2));
    expect(MeCounts.fromJson(const {}).joinedPlans, 0);
    expect(MeCounts.fromJson(const {}).joinedEvents, 0);
    expect(c.withFriendRequests(3).joinedPlans, 4);
    expect(c.withChatUnread(ChatUnread.zero).joinedEvents, 2);
    expect(SeekerProfileScreen.tripsCount(SeekerItemLimits.unknown, c), 4, reason: 'unknown limits: joined still counts');
    expect(SeekerProfileScreen.eventsCount(SeekerItemLimits.unknown, c), 2);
    expect((ProfileStrings.plans(1), ProfileStrings.events(1)), ('1 plan', '1 event'));
  });

  testWidgets('completion % comes from the real fields (photo, About, Interests, Skills, Places, home city)', (t) async {
    await putMe(installServer(), me: meJson(about: '', skills: const [], homeCity: null));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.text(ProfileStrings.completeLabel(45)), findsOneWidget);
    await drain(t);
  });

  testWidgets('P1b: the request-limit banner shows while the daily cap is used, and hides at availableAt', (t) async {
    final tr = await putMe(installServer());
    final at = DateTime.now().toUtc().add(const Duration(seconds: 3));
    tr.when('GET', OutingPaths.friendQuota, (_) => OutingWire(status: 200, body: envelope({
          ...sample('friend_quota.json'),
          'used': 2,
          'max': 2,
          'availableAt': at.toIso8601String(),
          'serverNow': DateTime.now().toUtc().toIso8601String(),
        })));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.byKey(RequestLimitBanner.bannerKey), findsOneWidget);
    expect(find.text(ProfileStrings.limitTitle), findsOneWidget);
    // The keyed Semantics box holds the 12 gap margin: measure the drawn card, it sits under the completion card with a gap.
    final card = find.descendant(of: find.byKey(RequestLimitBanner.bannerKey), matching: find.byType(DecoratedBox)).first;
    expect(t.getRect(card).top, greaterThan(t.getRect(find.byKey(ProfileProgressCard.cardKey)).bottom));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 3500)));
    await t.pump(const Duration(seconds: 5));
    await t.pump();
    expect(find.byKey(RequestLimitBanner.bannerKey), findsNothing);
    await drain(t);
  });

  testWidgets('P2 / P2+: username row, the two tiles, MORE (Travel levels, Jobs as today, My Reports); Sent, Journeys and Chats are gone', (t) async {
    await putMe(installServer());
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.text(ProfileStrings.myTrips), findsOneWidget);
    expect(find.text(ProfileStrings.myEvents), findsOneWidget);
    expect(find.text(ProfileStrings.plans(3)), findsOneWidget);
    expect(find.text(ProfileStrings.events(1)), findsOneWidget);
    expect(find.text(ProfileStrings.myReports), findsOneWidget);
    expect(find.text(ProfileStrings.more), findsOneWidget);
    for (final gone in ['ACTIVITY', 'Sent requests', 'My Journeys', 'Chats']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    expect(find.byKey(SeekerProfileScreen.levelsKey), findsOneWidget);
    final row = find.byKey(SeekerProfileScreen.usernameKey);
    expect(find.descendant(of: row, matching: find.byKey(SeekerProfileScreen.myQrKey)), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text(BuddyStrings.myUsername)), findsOneWidget);
    expect(t.widget<BuddyRoundButton>(find.byKey(SeekerProfileScreen.copyKey)).onTap, isNotNull);
    expect(t.getRect(row).top, greaterThan(t.getRect(find.byKey(ProfileProgressCard.cardKey)).bottom));
    expect(t.getRect(find.byKey(SeekerProfileScreen.myTripsKey)).top, greaterThan(t.getRect(row).bottom));
    expect(t.getRect(find.byKey(SeekerProfileScreen.plusKey)).top, greaterThan(t.getRect(find.byKey(SeekerProfileScreen.myTripsKey)).bottom));
    await t.tap(find.byKey(SeekerProfileScreen.levelsKey));
    await settle(t);
    expect(find.text('LEVELS'), findsOneWidget);
    await drain(t);
  });

  testWidgets('P1 (UIC-7, UIC-14): name and stat numbers keep the old hero styles (22 / 18 w700); no header subtitle', (t) async {
    await putMe(installServer(), me: meJson(friends: 12, friendRequests: 2, plansUsed: 3, eventsUsed: 1));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    final name = t.widget<Text>(find.byKey(ProfileHeroCard.nameKey)).style!;
    expect((name.fontSize, name.fontWeight), (Ink3D.text(22, FontWeight.w700, Ink3D.title).fontSize, FontWeight.w700));
    final number = t.widget<Text>(find.descendant(of: find.byKey(ProfileTiles.friendsKey), matching: find.text('12'))).style!;
    expect((number.fontSize, number.fontWeight), (Ink3D.text(18, FontWeight.w700, Ink3D.title).fontSize, FontWeight.w700));
    expect(find.text('Your traveller profile'), findsNothing);
    await drain(t);
  });

  testWidgets('a Plus member: no upgrade banner, the crown next to the name', (t) async {
    await putMe(installServer(), me: meJson(isPlus: true, showBadge: true));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.byKey(SeekerProfileScreen.plusKey), findsNothing);
    expect(find.text(ProfileStrings.plusTitle), findsNothing);
    expect(find.bySemanticsLabel('Bakhli Plus'), findsWidgets);
    await drain(t);
  });

  testWidgets('a load failure shows Retry; the quota is read once when the profile opens', (t) async {
    final server = installServer();
    server.on('GET', '/social/me', null, status: 500);
    putSeeker();
    Get.put(SocialMeController(), permanent: true);
    final tr = installFriends();
    tr.when('GET', OutingPaths.friendQuota, (_) => OutingWire(status: 200, body: envelope(sample('friend_quota.json'))));
    await pumpSocial(t, const SeekerProfileScreen(), pages: _pages);
    expect(find.text('Retry'), findsWidgets);
    expect(FriendQuotaController.to.quota.value, isNotNull);
    await drain(t);
  });

  testWidgets('an owner shell keeps the old ProfileScreen', (t) async {
    installServer();
    putSeeker(role: UserRoleKeys.stayOwner);
    Get.put(PlanController()).myPlan.value = MyPlanModel(paymentEnabled: false);
    await pumpSocial(t, const SeekerProfileScreen(), pages: _pages);
    expect(find.byType(ProfileScreen), findsOneWidget);
    await drain(t);
  });

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('P1 / P2 fit at ${sizeLabel(size)} @$scale (cover, cards, tiles, banners)', (t) async {
        await putMe(installServer());
        await pumpAtSize(t, const SeekerProfileScreen(), size, textScale: scale);
        await settle(t);
        expect(t.takeException(), isNull);
        await drain(t);
      });
    }
  }
}
