import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/profile_views/profile_views_strings.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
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
import 'package:bakhli/features/social/a/profile/profile_nudge_card.dart';
import 'package:bakhli/features/social/a/profile/profile_sections.dart';
import 'package:bakhli/features/social/a/profile/profile_strings.dart';
import 'package:bakhli/features/social/a/profile/seeker_profile_screen.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/features/social/shared/widgets/travel_level_widgets.dart';
import 'package:bakhli/models/my_plan_model.dart';
import 'package:bakhli/screens/profile_screen.dart';
import 'package:bakhli/widgets/verified_tick.dart';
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
  GetPage(name: AppRoutes.yourPhotos, page: () => const Scaffold(body: Text('PHOTOS'))),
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

class _MeApi extends SocialMeApi {
  _MeApi(this.body);

  final Map<String, dynamic> Function() body;

  @override
  Future<BuddyResult<SocialMe>> me() async => BuddyOk(SocialMe.fromJson(body()));
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  testWidgets('P1: cover with eye pill and gear, name only, level chip, stats card, completion card, Plus banner; no LevelPanelCard', (t) async {
    await putMe(installServer());
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.byKey(SeekerProfileScreen.coverKey), findsOneWidget);
    expect(find.byType(ProfileViewsPill), findsOneWidget);
    expect(find.byKey(SeekerProfileScreen.settingsKey), findsOneWidget);
    expect(find.text('Neha Bisht'), findsOneWidget);
    expect(find.byType(LevelChip), findsOneWidget);
    expect(find.byKey(SeekerProfileScreen.editKey), findsOneWidget);
    expect(find.byKey(ProfileProgressCard.barKey), findsOneWidget);
    expect(find.byType(ProfileTile), findsNWidgets(4));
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

  testWidgets('F-11: stats are Trips, Events, Rides, Friends in that order and open My Trips, My Events, My Rides and Friends', (t) async {
    final me = meJson(friends: 12, friendRequests: 2, plansUsed: 3, eventsUsed: 1, joinedEvents: 3);
    (me['limits'] as Map)['rides'] = {...((me['limits'] as Map)['rides'] as Map), 'used': 1};
    (me['counts'] as Map)['joinedRides'] = 1;
    await putMe(installServer(), me: me);
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.descendant(of: find.byKey(ProfileTiles.tripsKey), matching: find.text('3')), findsOneWidget);
    expect(find.descendant(of: find.byKey(ProfileTiles.eventsKey), matching: find.text('4')), findsOneWidget);
    expect(find.descendant(of: find.byKey(ProfileTiles.eventsKey), matching: find.text(ProfileStrings.eventsStat)), findsOneWidget);
    expect(find.descendant(of: find.byKey(ProfileTiles.friendsKey), matching: find.text('12')), findsOneWidget);
    expect(find.descendant(of: find.byKey(ProfileTiles.ridesKey), matching: find.text('2')), findsOneWidget);
    expect(find.descendant(of: find.byKey(ProfileTiles.ridesKey), matching: find.text(ProfileStrings.ridesStat)), findsOneWidget);
    expect(find.text('My Rides'),
        findsNothing,
        reason: 'N-22: the three door tiles are gone',
      );
    final lefts = [for (final k in [ProfileTiles.tripsKey, ProfileTiles.eventsKey, ProfileTiles.ridesKey, ProfileTiles.friendsKey]) t.getRect(find.byKey(k)).left];
    expect(lefts, orderedEquals([...lefts]..sort()));
    expect(find.descendant(of: find.byKey(ProfileTiles.tilesKey), matching: find.text('Requests')), findsNothing);
    expect(find.byType(ProfileTile), findsNWidgets(4));
    for (final (key, page) in [
      (ProfileTiles.tripsKey, 'MY OUTINGS ${OutingKind.plan.wire}'),
      (ProfileTiles.eventsKey, 'MY OUTINGS ${OutingKind.event.wire}'),
      (ProfileTiles.ridesKey, 'MY OUTINGS ${OutingKind.ride.wire}'),
      (ProfileTiles.friendsKey, 'FRIENDS'),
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

  testWidgets('F-10: the eye button is a white 46 pill with the 21 eye art, the number (99+) and its semantics label', (t) async {
    final handle = t.ensureSemantics();
    await putMe(installServer(), me: meJson(profileViews: 150));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    final box = find.byKey(ProfileViewsPill.boxKey);
    expect(t.getSize(box).height, HeaderButton3D.size);
    expect((t.widget<Container>(box).decoration! as BoxDecoration).color, DesignColors.surface);
    final art = t.widget<Image>(find.descendant(of: box, matching: find.byType(Image)));
    expect((art.image as AssetImage).assetName, ListingArt.profileViews);
    expect((art.width, art.height), (HeaderButton3D.art * 0.75, HeaderButton3D.art * 0.75));
    expect(find.descendant(of: box, matching: find.text('99+')), findsOneWidget);
    expect(find.byIcon(Icons.visibility_rounded), findsNothing);
    expect(find.bySemanticsLabel(ProfileViewsStrings.pillLabel(150)), findsOneWidget);
    handle.dispose();
    await drain(t);
  });

  testWidgets('F-9: opening the Profile tab asks /social/me again once and the eye count follows', (t) async {
    var views = 2;
    var calls = 0;
    var now = DateTime(2026, 12, 7, 10);
    final server = installServer();
    server.on('GET', '/social/me', meJson());
    final auth = putSeeker();
    auth.tabIndex.value = AppTabs.profile;
    final me = Get.put(SocialMeController(api: _MeApi(() {
      calls++;
      return meJson(profileViews: views);
    }), clock: () => now), permanent: true);
    installFriends().when('GET', OutingPaths.friendQuota, (_) => OutingWire(status: 200, body: envelope(sample('friend_quota.json'))));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(calls, 1, reason: 'the first visit right after the session load makes no second call');

    Future<void> open() async {
      auth.tabIndex.value = AppTabs.home;
      await t.pump();
      auth.tabIndex.value = AppTabs.profile;
      await settle(t);
    }

    views = 7;
    now = now.add(SocialMeController.showRefreshGap);
    await open();
    expect(calls, 2);
    expect(find.descendant(of: find.byKey(ProfileViewsPill.pillKey), matching: find.text('7')), findsOneWidget);

    await open();
    await open();
    expect(calls, 2, reason: 'no request storm from flipping tabs');
    expect(me.counts.profileViews, 7);
    await drain(t);
  });

  testWidgets('Edit profile and a tap on the cover open Edit profile', (t) async {
    await putMe(installServer(), me: meJson(friendRequests: 0));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    for (final target in [find.byKey(SeekerProfileScreen.editKey), find.byKey(SeekerProfileScreen.coverKey)]) {
      await t.tap(target);
      await settle(t);
      expect(find.text('EDIT'), findsOneWidget);
      Get.back();
      await settle(t);
    }
    await drain(t);
  });

  testWidgets('G7: the Trips stat counts plans created AND joined (joined 3, made 0 -> 3)', (t) async {
    await putMe(installServer(), me: meJson(plansUsed: 0, eventsUsed: 0, joinedPlans: 3));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.descendant(of: find.byKey(ProfileTiles.tripsKey), matching: find.text('3')), findsOneWidget);
      await drain(t);
  });

  testWidgets('G7: Trips and Events stats count what I made plus what I joined', (t) async {
    await putMe(installServer(), me: meJson(plansUsed: 2, eventsUsed: 1, joinedPlans: 3, joinedEvents: 2));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.descendant(of: find.byKey(ProfileTiles.tripsKey), matching: find.text('5')), findsOneWidget);
    expect(find.descendant(
          of: find.byKey(ProfileTiles.eventsKey),
          matching: find.text('3')), findsOneWidget);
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
  });

  testWidgets('completion % comes from the real fields (photo, About, Interests, Skills, home city)', (t) async {
    await putMe(installServer(), me: meJson(about: '', skills: const [], homeCity: null));
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
    expect(find.text(ProfileStrings.completeLabel(30)), findsOneWidget);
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

  testWidgets('P2 / P2+: username row, MORE (Travel levels, Jobs), Plus banner last; no door tiles; My Reports is in Settings; Sent, Journeys and Chats are gone', (t) async {
    await putMe(installServer());
    await pumpSocial(t, const SeekerProfileScreen(), size: _tall, pages: _pages);
      for (final door in ['My Trips', 'My Events', 'My Rides']) {
        expect(find.text(door), findsNothing, reason: door);
      }
      expect(find.text(ProfileStrings.myReports), findsNothing);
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
    expect(t.getRect(find.byKey(SeekerProfileScreen.moreKey)).top,
        greaterThanOrEqualTo(t.getRect(row).bottom));
    expect(t.getRect(find.byKey(SeekerProfileScreen.plusKey)).top, greaterThan(t.getRect(find.byKey(SeekerProfileScreen.moreKey)).bottom));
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

  testWidgets(
    'APP-20..22, APP-55: name only (no age), smaller eye, flat username row, nudge card only for a short profile',
    (t) async {
      final me = meJson();
      me['photoCount'] = 3;
      (me['profile'] as Map)['languages'] = ['Hindi'];
      await putMe(installServer(), me: me);
      await pumpSocial(
        t,
        const SeekerProfileScreen(),
        size: _tall,
        pages: _pages,
      );
      expect(
        t.widget<Text>(find.byKey(ProfileHeroCard.nameKey)).data,
        isNot(contains(',')),
      );
      final eye = t.widget<Image>(
        find.descendant(
          of: find.byKey(ProfileViewsPill.pillKey),
          matching: find.byType(Image),
        ),
      );
      expect(eye.width, closeTo(DS.s(21, scaled: false), 0.01));
      final box =
          t
                  .widget<Container>(
                    find.byKey(SeekerProfileScreen.usernameKey),
                  )
                  .decoration!
              as BoxDecoration;
      expect(box.boxShadow, isNull);
      expect(find.byKey(ProfileNudgeCard.cardKey), findsNothing);
      await drain(t);
    },
  );

  for (final (photos, langs, title, opens) in [
    (1, ['Hindi'], ProfileStrings.nudgePhotosTitle, 'PHOTOS'),
    (3, <String>[], ProfileStrings.nudgeLanguagesTitle, 'EDIT'),
    (0, <String>[], ProfileStrings.nudgeTitle, 'EDIT'),
  ]) {
    testWidgets(
      'APP-55: nudge card shows with $photos photos and ${langs.length} languages, sits under the completion card, names what is missing and opens it',
      (t) async {
        final me = meJson();
        me['photoCount'] = photos;
        (me['profile'] as Map)['languages'] = langs;
        await putMe(installServer(), me: me);
        await pumpSocial(
          t,
          const SeekerProfileScreen(),
          size: _tall,
          pages: _pages,
        );
        expect(find.byKey(ProfileNudgeCard.cardKey), findsOneWidget);
        expect(find.text(title), findsOneWidget);
        expect(
          t.getRect(find.byKey(ProfileNudgeCard.cardKey)).top,
          greaterThanOrEqualTo(
            t.getRect(find.byKey(ProfileProgressCard.cardKey)).bottom,
          ),
        );
        expect(
          t.getRect(find.byKey(SeekerProfileScreen.usernameKey)).top,
          greaterThan(t.getRect(find.byKey(ProfileNudgeCard.cardKey)).bottom),
        );
        await t.tap(find.byKey(ProfileNudgeCard.addKey));
        await settle(t);
        expect(
          find.byKey(ProfileNudgeCard.cardKey),
          findsNothing,
          reason: 'another page opened',
        );
        expect(find.text(opens), findsOneWidget);
        await drain(t);
      },
    );
  }

  testWidgets(
    'APP-17: the photo weight counts from 2 photos (photoCount), not from the Main url',
    (t) async {
      for (final (photos, percent) in [(1, 30), (2, 55), (3, 55)]) {
        final me = meJson(about: '', skills: const [], homeCity: null);
        me['photoCount'] = photos;
        await putMe(installServer(), me: me);
        await pumpSocial(
          t,
          const SeekerProfileScreen(),
          size: _tall,
          pages: _pages,
        );
        expect(
          find.text(ProfileStrings.completeLabel(percent)),
          findsOneWidget,
          reason: '$photos photos',
        );
        await drain(t);
        Get.reset();
        putSeeker();
      }
    },
  );

  testWidgets(
    'APP-24, APP-31: the own cover shows the tick only when /social/me says Verified; applyFaceStatus follows at once',
    (t) async {
      final me = meJson();
      me['faceStatus'] = 'Verified';
      await putMe(installServer(), me: me);
      await pumpSocial(
        t,
        const SeekerProfileScreen(),
        size: _tall,
        pages: _pages,
      );
      expect(find.byKey(VerifiedTick.tickKey), findsOneWidget);
      SocialMeController.to.applyFaceStatus('Rejected');
      expect(
        SocialMeController.to.faceVerified,
        isFalse,
        reason: 'follows at once; /social/me confirms it after',
      );
      await t.pump();
      expect(find.byKey(VerifiedTick.tickKey), findsNothing);
      await drain(t);
    },
  );

  test(
    'APP-30: SocialMe, SocialPerson and UserModel read faceStatus and verified; absent means not verified',
    () {
      expect(
        SocialMe.fromJson({'faceStatus': 'Verified'}).faceVerified,
        isTrue,
      );
      expect(SocialMe.fromJson({'faceStatus': 'Review'}).faceVerified, isFalse);
      expect(SocialMe.fromJson(const {}).faceStatus, 'None');
      expect(
        SocialPerson.fromJson({
          'userId': 'u',
          'name': 'A',
          'verified': true,
        }).verified,
        isTrue,
      );
      expect(
        SocialPerson.fromJson({'userId': 'u', 'name': 'A'}).verified,
        isFalse,
      );
      expect(
        SocialMe.fromJson({
          'faceStatus': 'Verified',
        }).copyWith(chatUnread: ChatUnread.zero).faceVerified,
        isTrue,
      );
    },
  );

  test(
    'APP-55: the nudge is needed for fewer than 2 photos or no language only',
    () {
      expect(ProfileNudgeCard.needed(languages: 1, photos: 2), isFalse);
      expect(ProfileNudgeCard.needed(languages: 0, photos: 2), isTrue);
      expect(ProfileNudgeCard.needed(languages: 3, photos: 1), isTrue);
      expect(ProfileNudgeCard.needed(languages: 0, photos: 0), isTrue);
    },
  );

  test(
    'APP-55: /social/me reads photoCount and languages; an older answer has neither',
    () {
      final old = SocialMe.fromJson({
        'profile': {'userId': 'u', 'name': 'A'},
      });
      expect(old.photoCount, isNull);
      expect(old.profile!.languages, isEmpty);
      final now = SocialMe.fromJson({
        'photoCount': 2,
        'profile': {
          'userId': 'u',
          'name': 'A',
          'languages': ['Hindi', 'Odia'],
        },
      });
      expect(now.photoCount, 2);
      expect(now.profile!.languages, ['Hindi', 'Odia']);
      expect(now.copyWith(plus: PlusState.none).photoCount, 2);
    },
  );
}
