import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/buddy/buddy_live.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/plan_limits/item_limit_actions.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/plan_limits/plus_gate.dart';
import 'package:bakhli/features/social/a/profile/profile_sections.dart';
import 'package:bakhli/features/social/a/settings/settings_controller.dart';
import 'package:bakhli/features/social/a/settings/settings_parts.dart';
import 'package:bakhli/features/social/a/settings/settings_screen.dart';
import 'package:bakhli/features/social/a/settings/settings_strings.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/widgets/safety_guidelines_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../../support/buddy_render.dart';
import '../../../../support/five_sizes.dart';
import '../../../friends/friends_test_kit.dart';
import '../../../plan_limits/plan_limits_kit.dart' as kit;
import '../../shared/social_test_support.dart';

final _pages = [
  GetPage(name: AppRoutes.plansBilling, page: () => const Scaffold(body: Text('PLANS'))),
  GetPage(name: AppRoutes.myFiledReports, page: () => const Scaffold(body: Text('REPORTS'))),
  GetPage(name: AppRoutes.buddiesBlocked, page: () => const Scaffold(body: Text('BLOCKED'))),
  GetPage(name: AppRoutes.notificationSettings, page: () => const Scaffold(body: Text('NOTIFY'))),
  GetPage(name: OutingRouteNames.feed, page: () => const Scaffold(body: Text('FEED'))),
];

const _rows = [
  SettingsStrings.travelMode,
  SettingsStrings.plusBadge,
  SettingsStrings.contactVisible,
  SettingsStrings.profileVisibility,
  SettingsStrings.whoCanMessage,
  SettingsStrings.blockedPeople,
  SettingsStrings.safetyTips,
  SettingsStrings.notifications,
  SettingsStrings.contactSupport,
  SocialStringsA.myReports,
  SettingsStrings.sendFeedback,
  SettingsStrings.rateApp,
  SettingsStrings.shareApp,
  SettingsStrings.privacyPolicy,
  SettingsStrings.terms,
  SettingsStrings.about,
  SettingsStrings.logout,
  SettingsStrings.deleteAccount,
];

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
  });
  tearDown(Get.reset);

  Future<SocialFakeServer> open(WidgetTester t, {Map<String, dynamic>? me, Size size = const Size(392, 3400), double scale = 1.0}) async {
    final server = installServer();
    server.on('GET', '/social/me', me ?? meJson());
    Get.put(SocialMeController(), permanent: true);
    await pumpSocial(t, const SettingsScreen(), size: size, textScale: scale, pages: _pages);
    return server;
  }

  testWidgets('My Reports sits in Settings and opens the reports page', (t) async {
    await open(t);
    await t.tap(find.byKey(SettingsScreen.reportsKey));
    await settle(t);
    expect(find.text('REPORTS'), findsOneWidget);
    await drain(t);
  });

  testWidgets('P8 / P8b: every row of the mock, in its group, and no follow word', (t) async {
    await open(t);
    for (final r in _rows) {
      expect(find.text(r), findsWidgets, reason: r);
    }
    for (final label in [SettingsStrings.perksLabel, SettingsStrings.accountLabel, SettingsStrings.privacyLabel, SettingsStrings.notificationsLabel, SettingsStrings.supportLabel, SettingsStrings.aboutLabel]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.textContaining('ollow'), findsNothing);
    expect(find.textContaining('uddies'), findsNothing);
    expect(find.byType(PlainHeader), findsOneWidget);
    await drain(t);
  });

  testWidgets('free user (RC-17): Plus card with Get Plus; Travel mode and Plus badge carry the Plus tag, a tap opens the Plus sheet', (t) async {
    await open(t);
    expect(find.byKey(ProfilePlusCard.cardKey), findsOneWidget);
    expect(find.text(SettingsStrings.getPlus), findsOneWidget);
    expect(find.descendant(of: find.byKey(SettingsScreen.travelModeKey), matching: find.byKey(RowPlusTag.tagKey)), findsOneWidget);
    expect(find.descendant(of: find.byKey(SettingsScreen.badgeKey), matching: find.byKey(RowPlusTag.tagKey)), findsOneWidget);
    await t.tap(find.byKey(SettingsScreen.travelModeKey));
    await settle(t);
    expect(find.byKey(const ValueKey('plus_sheet_travelMode')), findsOneWidget);
    expect(find.text('FEED'), findsNothing);
    await drain(t);
  });

  group('X1-23 Plus card through PlusEntry', () {
    late kit.RecordingActions actions;
    setUp(() {
      actions = kit.RecordingActions();
      PlusGate.actions = actions;
    });
    tearDown(() => PlusGate.actions = const DefaultItemLimitActions());

    Finder inCard(String text) => find.descendant(of: find.byKey(ProfilePlusCard.cardKey), matching: find.text(text));

    testWidgets('payment off: no sell card on top of Settings', (t) async {
      kit.installSeeker(kit.SeekerMe.off());
      await open(t, me: meJson(planState: 'PaymentOff', canUpgrade: false));
      expect(find.byKey(ProfilePlusCard.cardKey), findsNothing);
      expect(find.text(SettingsStrings.getPlus), findsNothing);
      await drain(t);
    });

    testWidgets('free with Plus on sale: Get Plus opens Plans & Billing', (t) async {
      kit.installSeeker(kit.SeekerMe.free());
      await open(t);
      expect(inCard(SettingsStrings.getPlus), findsOneWidget);
      await t.tap(find.byKey(ProfilePlusCard.cardKey));
      await settle(t);
      expect(actions.calls, ['plans']);
      await drain(t);
    });

    testWidgets('on hold: the card says Fix payment and opens Google Play', (t) async {
      kit.installSeeker(kit.SeekerMe.onHold());
      await open(t, me: meJson(planState: 'OnHold', canUpgrade: true));
      expect(inCard(ItemLimitStrings.stripOnHold), findsOneWidget);
      expect(inCard(ItemLimitStrings.fixPayment), findsOneWidget);
      expect(find.text(SettingsStrings.getPlus), findsNothing);
      await t.tap(find.byKey(ProfilePlusCard.cardKey));
      await settle(t);
      expect(actions.calls, ['play']);
      await drain(t);
    });

    testWidgets('paused: the card says Resume and opens Google Play', (t) async {
      kit.installSeeker(kit.SeekerMe.onHold(paused: true));
      await open(t, me: meJson(planState: 'OnHold', canUpgrade: true));
      expect(inCard(ItemLimitStrings.stripPaused), findsOneWidget);
      expect(inCard(ItemLimitStrings.resume), findsOneWidget);
      expect(find.text(SettingsStrings.getPlus), findsNothing);
      await t.tap(find.byKey(ProfilePlusCard.cardKey));
      await settle(t);
      expect(actions.calls, ['play']);
      await drain(t);
    });
  });

  testWidgets('Plus member: the card reads Active and Manage; no Plus tags; Travel mode opens the events feed', (t) async {
    await open(t, me: meJson(isPlus: true, travelMode: true, views: true));
    expect(find.text(SettingsStrings.manage), findsOneWidget);
    expect(find.textContaining(SettingsStrings.plusActive), findsOneWidget);
    expect(find.byKey(RowPlusTag.tagKey), findsNothing);
    await t.tap(find.byKey(SettingsScreen.travelModeKey));
    await settle(t);
    expect(find.text('FEED'), findsOneWidget);
    await drain(t);
  });

  testWidgets('Plus badge switch: flips at once and sends PUT /social/me/plus-badge; a failure rolls back', (t) async {
    final server = await open(t, me: meJson(isPlus: true, showBadge: false));
    server.on('PUT', '/social/me/plus-badge', {});
    await t.tap(find.descendant(of: find.byKey(SettingsScreen.badgeKey), matching: find.byType(Switch3D)));
    await settle(t);
    expect(SocialMeController.to.plus.showBadge, isTrue);
    expect(server.calls('PUT', '/social/me/plus-badge').single.data, {'show': true});
    server.on('PUT', '/social/me/plus-badge', null, status: 500);
    await t.tap(find.descendant(of: find.byKey(SettingsScreen.badgeKey), matching: find.byType(Switch3D)));
    await settle(t);
    expect(SocialMeController.to.plus.showBadge, isTrue, reason: 'rolled back to on');
    await drain(t);
  });

  testWidgets('UIC-2: while the blocks count has not loaded the Blocked people row builds plain, no error widget', (t) async {
    await open(t);
    expect(t.takeException(), isNull);
    expect(find.byType(ErrorWidget), findsNothing);
    expect(find.byKey(SettingsScreen.blockedKey), findsOneWidget);
    expect(find.descendant(of: find.byKey(SettingsScreen.blockedKey), matching: find.text(SettingsStrings.blockedNone)), findsNothing);
    await drain(t);
  });

  testWidgets('UIC-13: Blocked people reads None when the count is 0, the count otherwise, and reloads when BuddyLive.blocks ticks', (t) async {
    final server = installServer();
    server.on('GET', '/social/me', meJson());
    server.on('GET', '/users/me/blocks', {'items': [], 'count': 0});
    Get.put(SocialMeController(), permanent: true);
    await pumpSocial(t, const SettingsScreen(), size: const Size(392, 3400), textScale: 1.0, pages: _pages);
    await settle(t);
    expect(find.descendant(of: find.byKey(SettingsScreen.blockedKey), matching: find.text(SettingsStrings.blockedNone)), findsOneWidget);
    server.on('GET', '/users/me/blocks', {'items': [], 'count': 3});
    BuddyLive.blocks.value++;
    await settle(t);
    expect(find.descendant(of: find.byKey(SettingsScreen.blockedKey), matching: find.text(SettingsStrings.blocked(3))), findsOneWidget);
    await drain(t);
  });

  testWidgets('V-SUB-07 PaymentOff: Plus is not on sale, so a free user sees no Plus badge row (no dead-end sheet)', (t) async {
    await open(t, me: meJson(planState: 'PaymentOff', canUpgrade: false));
    expect(find.byKey(SettingsScreen.badgeKey), findsNothing);
    expect(find.byKey(SettingsScreen.travelModeKey), findsOneWidget);
    await drain(t);
  });

  testWidgets('V-SUB-07: a Plus member keeps the Plus badge row even with PaymentOff', (t) async {
    await open(t, me: meJson(isPlus: true, planState: 'PaymentOff', canUpgrade: false));
    expect(find.byKey(SettingsScreen.badgeKey), findsOneWidget);
    await drain(t);
  });

  testWidgets('P8v Profile visibility: Everyone / Friends only, Save sends isPrivate', (t) async {
    final server = await open(t);
    server.on('PUT', '/social/me/privacy', {...(meJson()['profile'] as Map), 'isPrivate': true});
    await t.tap(find.byKey(SettingsScreen.visibilityKey));
    await settle(t);
    expect(find.text(SettingsStrings.friendsProfileLine), findsOneWidget);
    expect(find.byType(BigOptionRow), findsNWidgets(2));
    await t.tap(find.byKey(ValueSheet.optionKey(SettingsStrings.friendsOnly)));
    await t.tap(find.byKey(ValueSheet.saveKey));
    await settle(t);
    expect(server.calls('PUT', '/social/me/privacy').single.data, {'isPrivate': true});
    expect(find.descendant(of: find.byKey(SettingsScreen.visibilityKey), matching: find.text(SettingsStrings.friendsOnly)), findsOneWidget);
    await drain(t);
  });

  testWidgets('P10 Who can message me: Everyone or Friends only (Friends on the wire)', (t) async {
    final server = await open(t);
    server.on('PUT', '/social/me/privacy', {...(meJson()['profile'] as Map), 'messagePolicy': 'Friends'});
    await t.tap(find.byKey(SettingsScreen.policyKey));
    await settle(t);
    expect(find.text(SettingsStrings.everyoneMessageLine), findsOneWidget);
    await t.tap(find.byKey(ValueSheet.optionKey(MessagePolicies.friends)));
    await t.tap(find.byKey(ValueSheet.saveKey));
    await settle(t);
    expect(server.calls('PUT', '/social/me/privacy').single.data, {'messagePolicy': 'Friends'});
    await drain(t);
  });

  testWidgets('a refused privacy change rolls the row back and toasts', (t) async {
    final server = await open(t);
    server.on('PUT', '/social/me/privacy', null, status: 500);
    await t.tap(find.byKey(SettingsScreen.visibilityKey));
    await settle(t);
    await t.tap(find.byKey(ValueSheet.optionKey(SettingsStrings.friendsOnly)));
    await t.tap(find.byKey(ValueSheet.saveKey));
    await settle(t);
    expect(find.descendant(of: find.byKey(SettingsScreen.visibilityKey), matching: find.text(SettingsStrings.everyone)), findsOneWidget);
    await drain(t);
  });

  testWidgets('Safety tips opens the existing sheet; Notifications opens P9; a verified phone shows the pill', (t) async {
    Get.find<AuthController>().profilePhoneVerified.value = true;
    await open(t);
    expect(find.byKey(SettingsScreen.verifiedPillKey), findsOneWidget);
    expect(find.text(SocialStringsA.verified), findsOneWidget);
    await t.tap(find.byKey(SettingsScreen.safetyKey));
    await settle(t);
    expect(find.byKey(SafetyGuidelinesSheet.rowsKey), findsOneWidget);
    Navigator.of(t.element(find.byKey(SafetyGuidelinesSheet.rowsKey))).pop();
    await settle(t);
    await t.tap(find.byKey(SettingsScreen.notificationsKey));
    await settle(t);
    expect(find.text('NOTIFY'), findsOneWidget);
    await drain(t);
  });

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('P8 / P8b fit at ${sizeLabel(size)} @$scale', (t) async {
        await open(t, size: size, scale: scale);
        expect(t.takeException(), isNull);
        await drain(t);
      });
    }
  }
}
