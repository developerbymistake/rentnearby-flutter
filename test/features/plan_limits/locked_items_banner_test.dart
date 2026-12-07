import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/plan_limits/locked_items_banner.dart';
import 'package:bakhli/features/plan_limits/locked_items_sheet.dart';
import 'package:bakhli/features/plan_limits/plan_state_strip.dart';
import 'package:bakhli/features/plan_limits/usage_meters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/five_sizes.dart';
import 'plan_limits_kit.dart';

// L6 banner, L8 strips and the S1b / S2 usage meters; placed by APP-2 (Trips tab) and APP-3 (own Profile).
void main() {
  useBuddyRenderScale();

  late RecordingActions actions;

  setUp(() {
    actions = RecordingActions();
    LockedItemsSheet.actions = actions;
    PlanStateStrip.actions = actions;
    LockedItemsSheet.load = () async => OutingOk(LockedItems.fromJson(sample('locked_items.json')));
  });

  tearDown(Get.reset);

  Widget place() => const Scaffold(body: SingleChildScrollView(child: Column(children: [PlanStateStrip(), LockedItemsBanner()])));

  group('L6 locked banner', () {
    testSevenSizes('shows the count with Subscribe and Delete', () {
      installSeeker(SeekerMe.ended());
      installMe(seekerLimits(state: 'Ended', plansLocked: 3));
      return place();
    }, check: (t, size, scale) async {
      expect(find.byKey(const ValueKey('locked_items_banner')), findsOneWidget);
      expect(find.text(ItemLimitStrings.lockedBanner(3, 0)), findsOneWidget);
      expect(find.text(ItemLimitStrings.subscribe), findsOneWidget);
      expect(find.text(ItemLimitStrings.delete), findsOneWidget);
    });

    testWidgets('V2-SUB-03: L6 / L8 Subscribe and Delete sit side by side under the text', (t) async {
      installSeeker(SeekerMe.ended());
      installMe(seekerLimits(state: 'Ended', plansLocked: 3));
      await pumpAt(t, place(), size: const Size(320, 640));
      final sub = t.getRect(find.text(ItemLimitStrings.subscribe));
      final del = t.getRect(find.text(ItemLimitStrings.delete));
      expect(sub.center.dy, closeTo(del.center.dy, 0.5), reason: 'one row, not stacked');
      expect(del.left, greaterThan(sub.right), reason: 'Delete beside Subscribe');
    });

    testWidgets('hidden while nothing is locked', (t) async {
      installMe(seekerLimits());
      await pumpAt(t, place());
      expect(find.byKey(const ValueKey('locked_items_banner')), findsNothing);
    });

    testWidgets('updates in place when /social/me changes (resubscribe unlocks)', (t) async {
      final me = installMe(seekerLimits(state: 'Ended', plansLocked: 2));
      await pumpAt(t, place());
      expect(find.byKey(const ValueKey('locked_items_banner')), findsOneWidget);
      me.set(seekerLimits(state: 'Plus'));
      await t.pump();
      expect(find.byKey(const ValueKey('locked_items_banner')), findsNothing);
    });

    testWidgets('Subscribe opens Plans & Billing, Delete opens the locked items sheet', (t) async {
      installMe(seekerLimits(state: 'Ended', plansLocked: 1, eventsLocked: 1));
      await pumpAt(t, place());
      await t.tap(find.text(ItemLimitStrings.subscribe));
      await settle(t);
      expect(actions.calls, ['plans']);
      await t.tap(find.text(ItemLimitStrings.delete));
      await settle(t);
      expect(find.text(ItemLimitStrings.lockedSheetTitle), findsOneWidget);
    });

    testWidgets('no Plus on sale: only Delete', (t) async {
      installMe(seekerLimits(state: 'Ended', plansLocked: 1, canUpgrade: false));
      await pumpAt(t, place());
      expect(find.text(ItemLimitStrings.subscribe), findsNothing);
      expect(find.text(ItemLimitStrings.delete), findsOneWidget);
      expect(find.text(ItemLimitStrings.lockedBannerOverLimit(1, 0)), findsOneWidget);
    });

    testSevenSizes('V-SUB-04: entitled + locked after a bounded unlock: over-limit words, no Subscribe', () {
      installSeeker(SeekerMe.plus());
      installMe(seekerLimits(state: 'Plus', plansUsed: 10, plansLocked: 4));
      return place();
    }, check: (t, size, scale) async {
      expect(find.byKey(const ValueKey('locked_items_banner')), findsOneWidget);
      expect(find.text('4 plans are locked. Delete a plan to unlock one.'), findsOneWidget);
      expect(find.textContaining('Subscribe'), findsNothing);
      expect(find.text(ItemLimitStrings.delete), findsOneWidget);
    });
  });

  group('L8 plan-state strip', () {
    final states = {
      'grace': (SeekerMe.grace(), seekerLimits(state: 'Grace'), ItemLimitStrings.stripGrace, ItemLimitStrings.fixPayment),
      'onHold': (SeekerMe.onHold(), seekerLimits(state: 'OnHold'), ItemLimitStrings.stripOnHold, ItemLimitStrings.fixPayment),
      'paused': (SeekerMe.onHold(paused: true), seekerLimits(state: 'OnHold'), ItemLimitStrings.stripPaused, ItemLimitStrings.resume),
      'ended': (SeekerMe.ended(), seekerLimits(state: 'Ended'), ItemLimitStrings.stripEnded, ItemLimitStrings.getPlus),
    };
    for (final e in states.entries) {
      testSevenSizes('${e.key}: one line, one action', () {
        installSeeker(e.value.$1);
        installMe(e.value.$2);
        return place();
      }, sizes: const [Size(320, 568), Size(411, 891), Size(800, 1280)], check: (t, size, scale) async {
        expect(find.byKey(ValueKey('plan_strip_${e.key}')), findsOneWidget);
        expect(find.text(e.value.$3), findsOneWidget);
        expect(find.text(e.value.$4), findsOneWidget);
      });
    }

    testWidgets('hidden while active, free or trial', (t) async {
      installSeeker(SeekerMe.plus());
      installMe(seekerLimits(state: 'Plus'));
      await pumpAt(t, place());
      expect(find.byType(PlanStateStrip), findsOneWidget);
      expect(find.byKey(const ValueKey('plan_strip_grace')), findsNothing);
      expect(find.textContaining('Bakhli Plus'), findsNothing);
    });

    testWidgets('a tap fixes the payment in Google Play; Ended opens Plans & Billing', (t) async {
      installSeeker(SeekerMe.grace());
      installMe(seekerLimits(state: 'Grace'));
      await pumpAt(t, place());
      await t.tap(find.byKey(const ValueKey('plan_strip_grace')));
      Get.reset();
      installSeeker(SeekerMe.ended());
      installMe(seekerLimits(state: 'Ended', plansLocked: 3));
      await pumpAt(t, place());
      await t.tap(find.byKey(const ValueKey('plan_strip_ended')));
      await settle(t);
      expect(actions.calls, ['play', 'plans']);
      expect(find.byKey(const ValueKey('locked_items_banner')), findsOneWidget, reason: 'L6 draws the Ended strip above the locked banner');
    });
  });

  group('usage meters (S1b, S2, S4)', () {
    testSevenSizes('free: 3 of 4 plans, 1 of 2 events', () => const Scaffold(body: UsageMeters(limits: null)), check: (t, size, scale) async {
      expect(find.byKey(const ValueKey('usage_meters')), findsNothing, reason: 'no /social/me yet: nothing is guessed');
    }, sizes: const [Size(320, 568)]);

    testSevenSizes('numbers from /social/me', () {
      installMe(seekerLimits());
      return const Scaffold(body: UsageMeters());
    }, check: (t, size, scale) async {
      expect(find.text('3 of 4'), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);
    });

    testWidgets('expired: open and locked counts', (t) async {
      await pumpAt(t, Scaffold(body: UsageMeters(limits: seekerLimits(state: 'Ended', plansUsed: 4, plansLocked: 3, eventsUsed: 2, eventsLocked: 1))));
      expect(find.text('4 of 4 open, 3 locked'), findsOneWidget);
      expect(find.text('2 of 2 open, 1 locked'), findsOneWidget);
    });

    testWidgets('the Bike Rides meter reads its own numbers', (t) async {
      await pumpAt(t, Scaffold(body: UsageMeters(limits: seekerLimits(state: 'Ended', ridesUsed: 1, ridesLocked: 1))));
      expect(find.text(ItemLimitStrings.rowRides), findsOneWidget);
      expect(find.text('1 of 1 open, 1 locked'), findsOneWidget);
    });
  });
}
