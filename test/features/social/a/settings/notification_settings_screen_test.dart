import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/social/a/settings/notification_settings_screen.dart';
import 'package:bakhli/features/social/a/settings/notification_switches.dart';
import 'package:bakhli/features/social/a/settings/settings_parts.dart';
import 'package:bakhli/features/social/a/settings/settings_strings.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../../support/buddy_render.dart';
import '../../../../support/five_sizes.dart';
import '../../../friends/friends_test_kit.dart';
import '../../shared/social_test_support.dart';

Switch3D _switch(WidgetTester t, Key k) => t.widget<Switch3D>(find.byKey(k));

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
  });
  tearDown(Get.reset);

  Future<SocialFakeServer> open(WidgetTester t, {Map<String, dynamic>? me, Size size = const Size(392, 1400), double scale = 1.0}) async {
    final server = installServer();
    server.on('GET', '/social/me', me ?? meJson());
    Get.put(SocialMeController(), permanent: true);
    await pumpSocial(t, const NotificationSettingsScreen(), size: size, textScale: scale);
    return server;
  }

  testWidgets('P9: five switches with the new words and the footer; no follow line', (t) async {
    await open(t);
    for (final s in [SettingsStrings.notifyMessages, SettingsStrings.notifyFriends, SettingsStrings.notifyPlans, SettingsStrings.notifyNear, SettingsStrings.notifyViews]) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(find.text(SettingsStrings.notifyFooter), findsOneWidget);
    expect(find.textContaining('ollow'), findsNothing);
  });

  testWidgets('free user: the near row shows the tag, stays off and opens the Plus sheet; Profile views is open', (t) async {
    await open(t);
    expect(t.takeException(), isNull, reason: 'UIC-1: a locked switch is built without Obx');
    expect(find.byType(ErrorWidget), findsNothing);
    expect(find.byKey(RowPlusTag.tagKey), findsOneWidget);
    expect(_switch(t, NotificationSwitches.nearbyKey).value, isFalse);
    expect(_switch(t, NotificationSwitches.viewsKey).value, isTrue);
    expect(_switch(t, NotificationSwitches.viewsKey).onChanged, isNotNull);
    expect(find.text('Once a day, how many viewed you'), findsOneWidget);
    await drain(t);
  });

  testWidgets('free user turns the daily Profile views push off: only its key is sent, no Plus sheet', (t) async {
    final server = await open(t);
    final profile = Map<String, dynamic>.from(meJson()['profile'] as Map);
    server.on('PUT', '/social/me/privacy', {...profile, 'notifyProfileViews': false});
    await t.tap(find.byKey(NotificationSwitches.viewsKey));
    await settle(t);
    expect(server.calls('PUT', '/social/me/privacy').single.data, {'notifyProfileViews': false});
    expect(_switch(t, NotificationSwitches.viewsKey).value, isFalse);
    expect(find.byKey(const ValueKey('plus_sheet_profileViews')), findsNothing);
    await drain(t);
  });

  testWidgets('owner decision 3: the near row says near you, never your city, and its Plus sheet says the same', (t) async {
    await open(t);
    expect(SettingsStrings.notifyNearLine, 'New ones near you');
    expect(find.text(SettingsStrings.notifyNearLine), findsOneWidget);
    expect(find.textContaining('your city'), findsNothing);
    await t.tap(find.byKey(NotificationSwitches.nearbyKey));
    await settle(t);
    expect(find.byKey(const ValueKey('plus_sheet_nearMe')), findsOneWidget);
    expect(find.text('Hear about new plans and events near you with Bakhli Plus.'), findsOneWidget);
    await drain(t);
  });

  testWidgets('a switch flips at once and sends only its key; a failure rolls it back', (t) async {
    final server = await open(t);
    final profile = Map<String, dynamic>.from(meJson()['profile'] as Map);
    server.on('PUT', '/social/me/privacy', {...profile, 'notifyFriends': false});
    await t.tap(find.byKey(NotificationSwitches.friendsKey));
    await t.pump();
    expect(_switch(t, NotificationSwitches.friendsKey).value, isFalse, reason: 'optimistic');
    await settle(t);
    expect(server.calls('PUT', '/social/me/privacy').single.data, {'notifyFriends': false});
    server.on('PUT', '/social/me/privacy', null, status: 500);
    await t.tap(find.byKey(NotificationSwitches.plansKey));
    await settle(t);
    expect(_switch(t, NotificationSwitches.plansKey).value, isTrue, reason: 'rolled back');
    await drain(t);
  });

  testWidgets('V-SUB-07 PaymentOff: Near me granted by the server (limits.nearMe) is an open switch, no Plus tag', (t) async {
    await open(t, me: meJson(nearMe: true, planState: 'PaymentOff', canUpgrade: false));
    expect(t.takeException(), isNull);
    expect(find.descendant(of: find.byKey(NotificationSwitches.nearbyKey), matching: find.byKey(RowPlusTag.tagKey)), findsNothing);
    expect(_switch(t, NotificationSwitches.nearbyKey).onChanged, isNotNull);
    expect(find.byKey(RowPlusTag.tagKey), findsNothing);
    await t.tap(find.byKey(NotificationSwitches.nearbyKey));
    await settle(t);
    expect(find.byKey(const ValueKey('plus_sheet_nearMe')), findsNothing);
    await drain(t);
  });

  testWidgets('Plus member: no tag, Profile views works', (t) async {
    await open(t, me: meJson(isPlus: true, views: true));
    expect(find.byKey(RowPlusTag.tagKey), findsNothing);
    expect(_switch(t, NotificationSwitches.viewsKey).onChanged, isNotNull);
  });

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('P9 fits at ${sizeLabel(size)} @$scale', (t) async {
        await open(t, size: size, scale: scale);
        expect(t.takeException(), isNull);
      });
    }
  }
}
