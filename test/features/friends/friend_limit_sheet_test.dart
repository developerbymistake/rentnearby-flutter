import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/friends/friends_strings.dart';
import 'package:bakhli/features/friends/models/friend_models.dart';
import 'package:bakhli/features/friends/widgets/countdown_text.dart';
import 'package:bakhli/features/friends/widgets/friend_limit_sheet.dart';
import 'package:bakhli/features/plan_limits/item_limit_actions.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/plan_limits/plus_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/five_sizes.dart';
import '../plan_limits/plan_limits_kit.dart' as kit;
import '../social/shared/social_test_support.dart';

final _server = DateTime.utc(2026, 12, 2, 6, 15);
DateTime _deviceNow() => DateTime.utc(2026, 12, 2, 6, 15);

FriendLimitData _daily({bool canUpgrade = true}) =>
    FriendLimitData(used: 2, max: 2, availableAt: DateTime.utc(2026, 12, 2, 18, 7), serverNow: _server, canUpgrade: canUpgrade);

Widget _sheet(FriendLimitVariant v, FriendLimitData d) => Scaffold(
      body: Align(alignment: Alignment.bottomCenter, child: FriendLimitSheet(variant: v, data: d, now: _deviceNow)),
    );

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  tearDown(Get.reset);

  test('countdown maths and format on the server clock', () {
    expect(FriendsStrings.countdown(const Duration(hours: 11, minutes: 52, seconds: 30)), '11h 52m');
    expect(FriendsStrings.countdown(const Duration(minutes: 5)), '5m');
    expect(FriendsStrings.countdown(Duration.zero), '1m');
    final skew = const Duration(minutes: 10);
    expect(CountdownText.leftOf(DateTime.utc(2026, 1, 1, 12), skew, DateTime.utc(2026, 1, 1, 11)), const Duration(minutes: 50));
    expect(CountdownText.leftOf(DateTime.utc(2026, 1, 1, 12), skew, DateTime.utc(2026, 1, 1, 13)), Duration.zero);
  });

  test('variant follows canUpgrade (Free 2 / Plus 10 come from the server)', () {
    expect(FriendLimitSheet.dailyVariantOf(_daily()), FriendLimitVariant.dailyFree);
    expect(FriendLimitSheet.dailyVariantOf(_daily(canUpgrade: false)), FriendLimitVariant.dailyPlus);
  });

  testWidgets('free: limit line, live countdown, perks, Get Plus and Not now', (t) async {
    await pumpSocial(t, _sheet(FriendLimitVariant.dailyFree, _daily()));
    expect(find.text(FriendsStrings.limitTitle), findsOneWidget);
    expect(find.text(FriendsStrings.limitBody(2)), findsOneWidget);
    expect(find.text('11h 52m.'), findsOneWidget);
    expect(find.text(FriendsStrings.rowViews), findsOneWidget);
    expect(find.byKey(FriendLimitSheet.plusKey), findsOneWidget);
    expect(find.text(FriendsStrings.notNow), findsOneWidget);
    expect(t.widget<ArtSheet>(find.byKey(FriendLimitSheet.sheetKey)).art, ListingArt.alarmClock);
  });

  group('X1-23 P7 button through PlusEntry', () {
    late kit.RecordingActions actions;
    setUp(() {
      actions = kit.RecordingActions();
      PlusGate.actions = actions;
    });
    tearDown(() => PlusGate.actions = const DefaultItemLimitActions());

    testWidgets('payment off: no Get Plus, OK only', (t) async {
      kit.installSeeker(kit.SeekerMe.off());
      kit.installMe(kit.seekerLimits(state: 'PaymentOff', canUpgrade: false));
      final d = _daily(canUpgrade: false);
      expect(FriendLimitSheet.dailyVariantOf(d), FriendLimitVariant.dailyPlus);
      await pumpSocial(t, _sheet(FriendLimitVariant.dailyFree, d));
      expect(find.byKey(FriendLimitSheet.plusKey), findsNothing);
      expect(find.text(FriendsStrings.getPlus), findsNothing);
      expect(find.text(FriendsStrings.rowViews), findsNothing);
      expect(find.byKey(FriendLimitSheet.closeKey), findsOneWidget);
    });

    testWidgets('free with Plus on sale: Get Plus opens Plans & Billing', (t) async {
      kit.installSeeker(kit.SeekerMe.free());
      kit.installMe(kit.seekerLimits());
      await pumpSocial(t, _sheet(FriendLimitSheet.dailyVariantOf(_daily()), _daily()));
      expect(find.descendant(of: find.byKey(FriendLimitSheet.plusKey), matching: find.text(FriendsStrings.getPlus)), findsOneWidget);
      await t.tap(find.byKey(FriendLimitSheet.plusKey));
      await settle(t);
      expect(actions.calls, ['plans']);
    });

    for (final paused in [false, true]) {
      testWidgets('${paused ? 'paused: Resume in Google Play' : 'on hold: Fix payment'}, no Plus perks, opens Google Play', (t) async {
        kit.installSeeker(kit.SeekerMe.onHold(paused: paused));
        kit.installMe(kit.seekerLimits(state: 'OnHold'));
        final d = _daily();
        expect(FriendLimitSheet.dailyVariantOf(d), FriendLimitVariant.dailyFree);
        await pumpSocial(t, _sheet(FriendLimitSheet.dailyVariantOf(d), d));
        final label = paused ? ItemLimitStrings.resumeInPlay : ItemLimitStrings.fixPayment;
        expect(find.descendant(of: find.byKey(FriendLimitSheet.plusKey), matching: find.text(label)), findsOneWidget);
        expect(find.text(FriendsStrings.getPlus), findsNothing);
        expect(find.text(FriendsStrings.rowViews), findsNothing);
        expect(find.text(FriendsStrings.trySooner), findsNothing);
        await t.tap(find.byKey(FriendLimitSheet.plusKey));
        await settle(t);
        expect(actions.calls, ['play']);
      });
    }
  });

  testWidgets('Plus at the cap: the cap and OK only, no Plus upsell', (t) async {
    await pumpSocial(t, _sheet(FriendLimitVariant.dailyPlus, FriendLimitData(used: 10, max: 10, availableAt: DateTime.utc(2026, 12, 2, 7), serverNow: _server)));
    expect(find.text(FriendsStrings.limitBody(10)), findsOneWidget);
    expect(find.byKey(FriendLimitSheet.plusKey), findsNothing);
    expect(find.text(FriendsStrings.trySooner), findsNothing);
    expect(find.byKey(FriendLimitSheet.closeKey), findsOneWidget);
  });

  testWidgets('waiting cap: count, Sent requests and OK', (t) async {
    await pumpSocial(t, _sheet(FriendLimitVariant.waiting, const FriendLimitData(waiting: 20, max: 20)));
    expect(find.text(FriendsStrings.waitingTitle), findsOneWidget);
    expect(find.text(FriendsStrings.waitingBody(20)), findsOneWidget);
    expect(find.byKey(FriendLimitSheet.sentKey), findsOneWidget);
  });

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('P7 sheet fits at ${sizeLabel(size)} @$scale', (t) async {
        await pumpAtSize(t, _sheet(FriendLimitVariant.dailyFree, _daily()), size, textScale: scale);
        expect(t.takeException(), isNull);
      });
    }
  }
}
