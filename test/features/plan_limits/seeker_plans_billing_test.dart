import 'package:bakhli/controllers/plan_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/models/my_plan_model.dart';
import 'package:bakhli/models/plan_purchase_result.dart';
import 'package:bakhli/models/store_product.dart';
import 'package:bakhli/screens/plans_billing_screen.dart';
import 'package:bakhli/features/plan_limits/seeker_billing_parts.dart';
import 'package:bakhli/screens/terms_of_service_screen.dart';
import 'package:bakhli/widgets/plan_words.dart';
import 'package:bakhli/widgets/purchase_status_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/five_sizes.dart';
import '../../support/keyboard_probe.dart';
import 'plan_limits_kit.dart';

// The screen list is lazy: an item below the fold is not built until scrolled to.
Future<void> _scrollTo(WidgetTester t, Finder target) async {
  await t.scrollUntilVisible(target, 200, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
  await settle(t);
}

// The EXISTING Plans & Billing screen for a Seeker (arch/04 7.5, frames S1-S5b): one 1-month plan, no cycle rows.
void main() {
  useBuddyRenderScale();

  tearDown(Get.reset);

  void install(MyPlanModel me, SeekerItemLimits l, {String? price = '₹199', StoreOffer? trial, int trialDays = 0}) {
    installSeeker(me, price: price, trial: trial, trialDays: trialDays);
    installMe(l);
  }

  group('S1 / S1b never subscribed', () {
    testSevenSizes('hero, Free vs Plus table, usage, perks, links and the pinned bar', () {
      install(SeekerMe.free(), seekerLimits());
      return const PlansBillingScreen();
    }, check: (t, size, scale) async {
      await settle(t);
      expect(find.byKey(const ValueKey('plus_hero')), findsOneWidget);
      expect(find.text(ItemLimitStrings.plusName), findsWidgets);
      expect(find.text(ItemLimitStrings.renewsMonthly), findsOneWidget);
      expect(find.text(ItemLimitStrings.getPlus), findsOneWidget);
      expect(find.textContaining('months'), findsNothing, reason: 'one cycle only');
      expect(find.textContaining('Save '), findsNothing);
    });

    for (final (name, me, l) in [
      ('free', SeekerMe.free(), seekerLimits()),
      ('Plus', SeekerMe.plus(), seekerLimits(state: 'Plus')),
      ('expired', SeekerMe.ended(), seekerLimits(state: 'Ended')),
    ]) {
      testWidgets('UIC2-12: the Seeker header is back, title and History only, no tagline ($name)', (t) async {
        install(me, l);
        await pumpAt(t, const PlansBillingScreen(), size: const Size(392, 2600));
        final header = find.byKey(const ValueKey('plans_header'));
        expect(find.descendant(of: header, matching: find.text(PlanWords.title)), findsOneWidget);
        expect(find.descendant(of: header, matching: find.text(ItemLimitStrings.plusTagline)), findsNothing);
        if (name == 'free') expect(find.text(ItemLimitStrings.plusTagline), findsOneWidget, reason: 'the tagline lives only in the S1 hero');
      });
    }

    testWidgets('UIC-10: the table head is "What you get | Free | Plus" with no BEST pill', (t) async {
      install(SeekerMe.free(), seekerLimits());
      await pumpAt(t, const PlansBillingScreen(), size: const Size(392, 2600));
      expect(find.text(ItemLimitStrings.whatYouGetHead), findsOneWidget);
      expect(find.text(ItemLimitStrings.plus), findsWidgets);
      expect(find.text('BEST'), findsNothing);
    });

    testWidgets('V-SUB-03: Free (ended over 30 days ago, or hold ended straight as expired) with locked items keeps the red note and Manage locked plans', (t) async {
      install(SeekerMe.free(), seekerLimits(plansUsed: 4, plansLocked: 3, eventsUsed: 2, eventsLocked: 1));
      await pumpAt(t, const PlansBillingScreen(), size: const Size(392, 2600));
      expect(find.byKey(const ValueKey('plus_hero')), findsOneWidget);
      expect(find.text('4 of 4 open, 3 locked'), findsOneWidget);
      expect(find.text(ItemLimitStrings.lockedNote(3, 1)), findsOneWidget);
      expect(find.byKey(const ValueKey('plans_manage_locked')), findsOneWidget);
    });

    testWidgets('only a ride locked: the red note names the ride', (t) async {
      install(SeekerMe.free(), seekerLimits(ridesUsed: 1, ridesLocked: 1));
      await pumpAt(t, const PlansBillingScreen(), size: const Size(392, 2600));
      expect(find.text(ItemLimitStrings.lockedNote(0, 0, 1)), findsOneWidget);
      expect(find.text(ItemLimitStrings.lockedNote(0, 0)), findsNothing);
      expect(find.text(ItemLimitStrings.rowRides), findsWidgets, reason: 'ride meter and the Free vs Plus row');
    });

    testWidgets('V-SUB-03: Free with nothing locked has no locked note', (t) async {
      install(SeekerMe.free(), seekerLimits());
      await pumpAt(t, const PlansBillingScreen(), size: const Size(392, 2600));
      expect(find.byKey(const ValueKey('plans_manage_locked')), findsNothing);
    });

    testWidgets('the scrolled part: usage meters, three perk cards, coupon and restore, fine print', (t) async {
      install(SeekerMe.free(), seekerLimits());
      await pumpAt(t, const PlansBillingScreen(), size: const Size(392, 2600));
      expect(find.text('3 of 4'), findsOneWidget);
      final perks = find.byKey(const ValueKey('plus_perks'));
      await _scrollTo(t, perks);
      for (final title in const [ItemLimitStrings.perkTravelMode, ItemLimitStrings.perkProfileViews, ItemLimitStrings.perkBadge]) {
        expect(find.descendant(of: perks, matching: find.text(title)), findsOneWidget, reason: 'S1b perk card $title');
      }
      await _scrollTo(t, find.byKey(const ValueKey('plus_restore_link')));
      expect(find.byKey(const ValueKey('plus_coupon_link')), findsOneWidget);
      expect(find.byKey(const ValueKey('plus_restore_link')), findsOneWidget);
      expect(find.text(ItemLimitStrings.finePrint), findsOneWidget);
    });

    for (final size in const [Size(320, 640), Size(392, 800)]) {
      testWidgets('V2-SUB-03: S1b "Have a coupon?" and "Restore purchases" are one centred row (${sizeLabel(size)})', (t) async {
        install(SeekerMe.free(), seekerLimits());
        await pumpAt(t, const PlansBillingScreen(), size: size);
        final coupon = find.byKey(const ValueKey('plus_coupon_link'));
        final restore = find.byKey(const ValueKey('plus_restore_link'));
        await _scrollTo(t, restore);
        final a = t.getRect(coupon);
        final b = t.getRect(restore);
        expect(a.center.dy, closeTo(b.center.dy, 0.5), reason: 'one row');
        expect(b.left, greaterThan(a.right), reason: 'coupon first, restore beside it');
        expect((a.left + b.right) / 2, closeTo(size.width / 2, 1), reason: 'the row is centred');
      });
    }

    testWidgets('Plans & Billing ends with the Privacy Policy and Terms of Service links', (t) async {
      install(SeekerMe.free(), seekerLimits());
      await pumpAt(t, const PlansBillingScreen());
      await _scrollTo(t, find.byKey(PlanLegalLinks.termsKey));
      expect(find.byKey(PlanLegalLinks.privacyKey), findsOneWidget);
      await t.tap(find.byKey(PlanLegalLinks.termsKey));
      await settle(t);
      await settle(t);
      expect(find.byType(TermsOfServiceScreen), findsOneWidget);
    });

    testWidgets('Get Plus buys the one-month plan (cycle 1)', (t) async {
      install(SeekerMe.free(), seekerLimits());
      await pumpAt(t, const PlansBillingScreen());
      await t.tap(find.text(ItemLimitStrings.getPlus));
      await settle(t);
      final plans = Get.find<PlanController>() as SeekerPlans;
      expect(plans.purchases, [('seeker_plus', 1, false)]);
    });

    testWidgets('the trial button shows only with a trial offer and trial days', (t) async {
      install(SeekerMe.free(trial: true), seekerLimits(),
          trial: StoreOffer(
              productId: 'seeker_plus', basePlanId: 'cycle-1m', offerId: 'trial', offerToken: 't', price: StorePrice(formatted: '₹0', raw: 0, currencyCode: 'INR', billingPeriod: 'P1M'), isTrial: true, trialDays: 7),
          trialDays: 7);
      await pumpAt(t, const PlansBillingScreen());
      expect(find.text(ItemLimitStrings.startFreeTrial), findsOneWidget);
      Get.reset();
      install(SeekerMe.free(), seekerLimits());
      await pumpAt(t, const PlansBillingScreen());
      expect(find.text(ItemLimitStrings.startFreeTrial), findsNothing);
    });

    testWidgets('Play price not loaded: the bar says Price unavailable and the button is off', (t) async {
      install(SeekerMe.free(), seekerLimits(), price: null);
      await pumpAt(t, const PlansBillingScreen());
      expect(find.text(ItemLimitStrings.priceUnavailable), findsOneWidget);
      await t.tap(find.text(ItemLimitStrings.getPlus), warnIfMissed: false);
      await settle(t);
      expect((Get.find<PlanController>() as SeekerPlans).purchases, isEmpty);
    });
  });

  group('S1c coupon and restore', () {
    for (final size in const [Size(320, 640), Size(360, 800), Size(411, 891)]) {
      testWidgets('coupon field opens under the header; keyboard moves only the pinned bar (${sizeLabel(size)})', (t) async {
        install(SeekerMe.free(), seekerLimits());
        await pumpAt(t, const PlansBillingScreen(), size: size);
        await _scrollTo(t, find.byKey(const ValueKey('plus_coupon_link')));
        await t.tap(find.byKey(const ValueKey('plus_coupon_link')));
        await settle(t);
        await t.drag(find.byType(ListView).first, const Offset(0, 4000));
        await settle(t);
        expect(find.byKey(const ValueKey('plans_coupon_field')), findsOneWidget);
        await probeKeyboard(t, header: find.byKey(const ValueKey('plans_header')), cta: find.text(ItemLimitStrings.getPlus), field: find.byKey(const ValueKey('plans_coupon_field')));
      });
    }

    testWidgets('Nothing to restore is a sheet, not a toast', (t) async {
      install(SeekerMe.free(), seekerLimits());
      await pumpAt(t, const PlansBillingScreen());
      final plans = Get.find<PlanController>();
      plans.activePurchase.value = const PurchaseStatus(
        purchaseId: '',
        status: PlanController.nothingToRestore,
        planName: 'Bakhli Plus',
        grantedDays: 0,
        endsAt: null,
        failureReason: null,
        grantBlockedReason: null,
        provider: 'Play',
      );
      await settle(t);
      expect(find.byType(PurchaseStatusSheet), findsOneWidget);
      expect(find.text(ItemLimitStrings.nothingToRestore), findsOneWidget);
      expect(find.text(ItemLimitStrings.gotIt), findsOneWidget, reason: 'S1c button reads Got it');
    });
  });

  group('S2-S5b with a subscription', () {
    final cases = <String, (MyPlanModel, SeekerItemLimits, String, String?)>{
      'S2 active': (SeekerMe.plus(), seekerLimits(state: 'Plus', plansUsed: 7, eventsUsed: 2), ItemLimitStrings.tagActive, PlanWords.manageInPlay),
      'S3 cancelled': (SeekerMe.cancelled(), seekerLimits(state: 'Cancelled', plansUsed: 7, eventsUsed: 2), ItemLimitStrings.tagCancelled, ItemLimitStrings.resubscribe),
      'S4 expired': (SeekerMe.ended(), seekerLimits(state: 'Ended', plansUsed: 4, plansLocked: 3, eventsUsed: 2, eventsLocked: 1), ItemLimitStrings.tagEnded, ItemLimitStrings.resubscribe),
      'S5 grace': (SeekerMe.grace(), seekerLimits(state: 'Grace', plansUsed: 7, eventsUsed: 2), ItemLimitStrings.tagIssue, ItemLimitStrings.fixPayment),
      'S5b on hold': (SeekerMe.onHold(), seekerLimits(state: 'OnHold'), ItemLimitStrings.tagOnHold, ItemLimitStrings.fixPayment),
      'S5b paused': (SeekerMe.onHold(paused: true), seekerLimits(state: 'OnHold'), ItemLimitStrings.tagPaused, ItemLimitStrings.resumeInPlay),
      'admin grant': (SeekerMe.grant(), seekerLimits(state: 'AdminGrant'), ItemLimitStrings.tagActive, null),
    };
    for (final e in cases.entries) {
      testSevenSizes(e.key, () {
        install(e.value.$1, e.value.$2);
        return const PlansBillingScreen();
      }, sizes: const [Size(320, 568), Size(360, 800), Size(800, 1280)], check: (t, size, scale) async {
        await settle(t);
        expect(find.byKey(ValueKey('plus_current_${e.value.$3}')), findsOneWidget);
        expect(find.byKey(const ValueKey('plus_hero')), findsNothing);
        if (e.value.$4 != null) expect(find.text(e.value.$4!), findsOneWidget);
      });
    }

    testWidgets('S2: "You have" list, usage at the paid level, Manage opens Google Play', (t) async {
      install(SeekerMe.plus(), seekerLimits(state: 'Plus', plansUsed: 7, eventsUsed: 2));
      await pumpAt(t, const PlansBillingScreen(), size: const Size(392, 1600));
      expect(find.text('7 of 10'), findsOneWidget);
      expect(find.text('10 plans, 6 events and 6 bike rides'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('plans_seeker_cta')));
      expect((Get.find<PlanController>() as SeekerPlans).manageCalls, 1);
    });

    testWidgets('S3: the amber note says what happens after the end date', (t) async {
      install(SeekerMe.cancelled(), seekerLimits(state: 'Cancelled', plansUsed: 7, eventsUsed: 2));
      await pumpAt(t, const PlansBillingScreen(), size: const Size(392, 1600));
      expect(find.text(ItemLimitStrings.afterEnd('2 Jan', 4, 2, 1)), findsOneWidget);
    });

    testWidgets('S4: locked counts, red note, Manage locked plans, Resubscribe buys again', (t) async {
      install(SeekerMe.ended(), seekerLimits(state: 'Ended', plansUsed: 4, plansLocked: 3, eventsUsed: 2, eventsLocked: 1));
      await pumpAt(t, const PlansBillingScreen(), size: const Size(392, 1600));
      expect(find.text('4 of 4 open, 3 locked'), findsOneWidget);
      expect(find.text(ItemLimitStrings.lockedNote(3, 1)), findsOneWidget);
      final manage = find.byKey(const ValueKey('plans_manage_locked'));
      expect(manage, findsOneWidget);
      final r = t.getRect(manage);
      expect(r.center.dx, closeTo(392 / 2, 1), reason: 'S4 link is centred');
      expect(r.left, greaterThanOrEqualTo(DS.s(20)), reason: 'inside the page padding');
      expect(r.width, lessThan(392 / 2), reason: 'the link hugs its text');
      await t.tap(find.text(ItemLimitStrings.resubscribe));
      await settle(t);
      expect((Get.find<PlanController>() as SeekerPlans).purchases, [('seeker_plus', 1, false)]);
    });

    testWidgets('S5b: Fix payment opens Google Play, no Buy button', (t) async {
      install(SeekerMe.onHold(), seekerLimits(state: 'OnHold'));
      await pumpAt(t, const PlansBillingScreen(), size: const Size(392, 1600));
      expect(find.text(ItemLimitStrings.onHoldNote), findsOneWidget);
      expect(find.text(ItemLimitStrings.getPlus), findsNothing);
      await t.tap(find.text(ItemLimitStrings.fixPayment));
      expect((Get.find<PlanController>() as SeekerPlans).manageCalls, 1);
    });

    testWidgets('payment off: Plus is not available, no bar', (t) async {
      install(SeekerMe.off(), seekerLimits(state: 'PaymentOff'));
      await pumpAt(t, const PlansBillingScreen());
      expect(find.text(ItemLimitStrings.paidPlansComing), findsOneWidget);
      expect(find.text(ItemLimitStrings.getPlus), findsNothing);
    });
  });
}
