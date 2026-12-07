import 'package:bakhli/design/extra/ext_plans.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/owner_core/plan/plan_card_state.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_sheet.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/plan_limits/locked_items_sheet.dart';
import 'package:bakhli/features/plan_limits/plan_state_strip.dart';
import 'package:bakhli/features/plan_limits/plus_gate.dart';
import 'package:bakhli/features/plan_limits/seeker_billing_parts.dart';
import 'package:bakhli/features/plan_limits/seeker_plan_copy.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_art.dart';
import 'package:bakhli/models/my_plan_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'plan_limits_kit.dart';

LimitData _d(ItemKind k, String state, {int used = 4, int limit = 4, int locked = 0, bool canUpgrade = true, DateTime? endsAt}) => LimitData(
      kind: k,
      limit: limit,
      used: used,
      locked: locked,
      freeLimit: k == ItemKind.event ? 2 : 4,
      paidLimit: k == ItemKind.event ? 6 : 10,
      canUpgrade: canUpgrade,
      planStateWire: state,
      endsAt: endsAt,
    );

void main() {
  group('limit sheet variants (arch/04 7.2, frames S8, S9, L1, L1b, L2)', () {
    for (final k in ItemKind.values) {
      final w = ItemLimitStrings.words(k);
      test('S8 / A: free at the cap offers Get Plus and Manage my plans ($w)', () {
        final v = LimitView.of(_d(k, 'Free', used: k == ItemKind.event ? 2 : 4, limit: k == ItemKind.event ? 2 : 4), const LimitFacts());
        expect(v.variant, LimitVariant.a);
        expect(v.title, 'You have ${k == ItemKind.event ? 2 : 4} $w');
        expect(v.body, 'Free accounts can have ${k == ItemKind.event ? 2 : 4} $w at a time. Get Bakhli Plus for ${k == ItemKind.event ? 6 : 10}, or delete one you no longer need.');
        expect((v.primary, v.secondary), (LimitAction.getPlus, LimitAction.manageMyPlans));
      });

      test('S9 / B: Plus at the cap has no Subscribe ($w)', () {
        for (final s in ['Plus', 'Trial', 'AdminGrant']) {
          final v = LimitView.of(_d(k, s, used: 10, limit: 10, canUpgrade: false), const LimitFacts());
          expect(v.variant, LimitVariant.b, reason: s);
          expect(v.body, ItemLimitStrings.plusAtCap(k));
          expect((v.primary, v.secondary), (LimitAction.manageMyPlans, LimitAction.close));
        }
      });

      test('L1 / C: cancelled names the end date from the refusal data ($w)', () {
        final v = LimitView.of(_d(k, 'Cancelled', used: 10, limit: 10, canUpgrade: false, endsAt: DateTime(2027, 1, 2)), const LimitFacts());
        expect(v.variant, LimitVariant.c);
        expect(v.body, startsWith('Your Plus ends on 2 Jan. After that you can have'));
        expect((v.primary, v.secondary), (LimitAction.resubscribe, LimitAction.manageMyPlans));
      });

      test('L1b / D: grace asks to fix the payment ($w)', () {
        final v = LimitView.of(_d(k, 'Grace', used: 10, limit: 10, canUpgrade: false), const LimitFacts());
        expect(v.variant, LimitVariant.d);
        expect(v.title, ItemLimitStrings.paymentIssue);
        expect(v.body, contains('${k == ItemKind.event ? 6 : 10} $w'));
        expect((v.primary, v.secondary), (LimitAction.fixPayment, LimitAction.notNow));
      });

      test('L2 / E and F: on hold and paused use the Free number ($w)', () {
        final hold = LimitView.of(_d(k, 'OnHold', used: 7, limit: 4), const LimitFacts());
        expect(hold.variant, LimitVariant.e);
        expect(hold.title, ItemLimitStrings.onHoldTitle);
        expect(hold.body, contains('up to ${k == ItemKind.event ? 2 : 4} $w'));
        expect(hold.primary, LimitAction.fixPayment);
        final paused = LimitView.of(_d(k, 'OnHold', used: 7, limit: 4), LimitFacts(paused: true, resumesAt: DateTime(2027, 1, 20)));
        expect(paused.variant, LimitVariant.f);
        expect(paused.body, startsWith('Paused until 20 Jan.'));
        expect(paused.primary, LimitAction.resumeInPlay);
      });

      test('G: ended with locked items asks to subscribe again ($w)', () {
        final v = LimitView.of(_d(k, 'Ended', locked: 3), const LimitFacts());
        expect(v.variant, LimitVariant.g);
        expect(v.body, ItemLimitStrings.lockedAtCap(k, 3));
        expect(v.primary, LimitAction.subscribeAgain);
      });

      test('H: a pending purchase wins over every state ($w)', () {
        final v = LimitView.of(_d(k, 'Free'), const LimitFacts(pending: true));
        expect((v.variant, v.title, v.primary, v.secondary), (LimitVariant.h, ItemLimitStrings.pendingTitle, null, null), reason: 'frame L2: pending has no button');
      });

      test('I: payment off or no paid plan on sale shows only the cap ($w)', () {
        expect(LimitView.of(_d(k, 'PaymentOff', canUpgrade: false), const LimitFacts()).variant, LimitVariant.i);
        expect(LimitView.of(_d(k, 'Free', canUpgrade: false), const LimitFacts()).variant, LimitVariant.i);
      });

      test('J: a missing Play price disables the button ($w)', () {
        final v = LimitView.of(_d(k, 'Free'), const LimitFacts(priceMissing: true));
        expect((v.variant, v.primary), (LimitVariant.j, LimitAction.priceUnavailable));
      });
    }

    test('every limit sheet has a title, a body and a primary (none only while pending) before, during and after a subscription (three states)', () {
      for (final k in ItemKind.values) {
        for (final s in PlanCardStates.wire.keys) {
          for (final f in const [LimitFacts(), LimitFacts(pending: true), LimitFacts(paused: true), LimitFacts(priceMissing: true)]) {
            final v = LimitView.of(_d(k, s), f);
            expect(v.title.trim(), isNotEmpty, reason: '$k $s');
            expect(v.body.trim(), isNotEmpty, reason: '$k $s');
            final p = v.primary;
            if (f.pending) {
              expect(p, isNull, reason: '$k $s pending');
            } else {
              expect(LimitView.label(p!), isNotEmpty);
            }
          }
        }
      }
    });

    test('numbers come from the data, never a constant', () {
      final v = LimitView.of(_d(ItemKind.plan, 'Free', used: 7, limit: 7).copyLimits(free: 7, paid: 21), const LimitFacts());
      expect(v.title, 'You have 7 plans');
      expect(v.body, contains('7 plans at a time'));
      expect(v.body, contains('for 21'));
    });

    test('the refusal samples build the sheet without a second call', () {
      final plan = LimitData.fromJson(sample('error_PlanLimitReached.json')['data'] as Map<String, dynamic>);
      expect(LimitView.of(plan, const LimitFacts()).variant, LimitVariant.a);
      final event = LimitData.fromJson(sample('limit_data_event_cancelled.json'));
      final v = LimitView.of(event, const LimitFacts());
      expect(v.variant, LimitVariant.c);
      expect(v.title, 'You have 6 events');
    });
  });

  group('Plus gate copy (L10, L10b, L11, features)', () {
    test('L10 free: open requests, Get Plus and See my requests', () {
      final v = PlusView.of(PlusFeatures.joinRequests, data: sample('error_JoinRequestLimit.json')['data'] as Map<String, dynamic>, paidValue: 10);
      expect(v.title, 'You have 3 open requests');
      expect(v.body, 'Wait for an answer, or cancel one. Bakhli Plus lets you have 10 open requests.');
      expect((v.primary, v.secondary), (PlusAction.getPlus, PlusAction.seeMyRequests));
    });

    test('L10b Plus at 10: no Get Plus', () {
      final v = PlusView.of(PlusFeatures.joinRequests, data: const {'open': 10, 'max': 10, 'canUpgrade': false});
      expect(v.body, ItemLimitStrings.joinPlus);
      expect((v.primary, v.secondary), (PlusAction.seeMyRequests, PlusAction.close));
    });

    test('L10 on hold: fix payment', () {
      final v = PlusView.of(PlusFeatures.joinRequests, data: const {'open': 3, 'max': 3, 'canUpgrade': true, 'planState': 'OnHold'});
      expect(v.body, ItemLimitStrings.joinOnHold(3));
      expect(v.primary, PlusAction.fixPayment);
    });

    test('V-SUB-05: L10 paused: Resume in Google Play, never a failed payment', () {
      final v = PlusView.of(PlusFeatures.joinRequests, data: const {'open': 3, 'max': 3, 'canUpgrade': true, 'planState': 'OnHold'}, paused: true);
      expect(v.body, ItemLimitStrings.joinPaused(3));
      expect(v.primary, PlusAction.resumeInPlay);
      expect(PlusView.label(v.primary), ItemLimitStrings.resumeInPlay);
      expect(v.body, isNot(contains('payment')));
    });

    test('V-SUB-05: Plus features while paused say resume, on hold keeps Fix payment', () {
      for (final f in [PlusFeatures.travelMode, PlusFeatures.profileViews, PlusFeatures.groupChat, PlusFeatures.nearMe, PlusFeatures.plusBadge, PlusFeatures.womenOnly]) {
        final paused = PlusView.of(f, limits: seekerLimits(state: 'OnHold'), paused: true);
        expect((paused.primary, paused.body), (PlusAction.resumeInPlay, '${ItemLimitStrings.featureLine(f)} ${ItemLimitStrings.resumeToUse}'), reason: f);
        expect(paused.body, isNot(contains('Fix your payment')));
        final held = PlusView.of(f, limits: seekerLimits(state: 'OnHold'));
        expect((held.primary, held.body), (PlusAction.fixPayment, '${ItemLimitStrings.featureLine(f)} ${ItemLimitStrings.fixToUse}'), reason: f);
      }
      expect(PlusView.of(PlusFeatures.travelMode, limits: seekerLimits(), paused: true).primary, PlusAction.getPlus, reason: 'paused only matters while on hold');
    });

    test('L11: new chats with the time they come back and the Plus number', () {
      final v = PlusView.of(PlusFeatures.newChats, data: sample('error_NewChatLimit.json')['data'] as Map<String, dynamic>, paidValue: 10);
      expect(v.title, ItemLimitStrings.chatsTitle);
      expect(v.body, contains('You can start chats with 3 new people a day.'));
      expect(v.body, contains('Available again at ${PlusTime.format(DateTime.utc(2026, 12, 2, 17, 44))}.'));
      expect(v.body, contains('Bakhli Plus lets you start 10 a day.'));
      expect((v.primary, v.secondary), (PlusAction.getPlus, PlusAction.notNow));
      final plus = PlusView.of(PlusFeatures.newChats, data: const {'limit': 10, 'used': 10, 'canUpgrade': false});
      expect(plus.primary, PlusAction.ok);
      expect(plus.body, isNot(contains('Bakhli Plus lets you')));
    });

    test('V2-SUB-11: L11 on hold: Fix payment with the chats line, never Get Plus', () {
      final data = sample('error_NewChatLimit.json')['data'] as Map<String, dynamic>;
      final v = PlusView.of(PlusFeatures.newChats, data: data, limits: seekerLimits(state: 'OnHold'), paidValue: 10);
      expect(v.title, ItemLimitStrings.chatsTitle);
      expect(v.body, contains('You can start chats with 3 new people a day.'));
      expect(v.body, contains(ItemLimitStrings.chatsOnHold));
      expect(v.body, isNot(contains('Bakhli Plus lets you')));
      expect((v.primary, v.secondary), (PlusAction.fixPayment, PlusAction.notNow));
      expect(PlusView.label(v.primary), ItemLimitStrings.fixPayment);
    });

    test('V2-SUB-11: L11 paused: Resume in Google Play with the chats line, no payment words', () {
      final data = sample('error_NewChatLimit.json')['data'] as Map<String, dynamic>;
      final v = PlusView.of(PlusFeatures.newChats, data: data, limits: seekerLimits(state: 'OnHold'), paidValue: 10, paused: true);
      expect(v.body, contains(ItemLimitStrings.chatsPaused));
      expect(v.body, isNot(contains('payment')));
      expect(v.body, isNot(contains('Bakhli Plus lets you')));
      expect((v.primary, v.secondary), (PlusAction.resumeInPlay, PlusAction.notNow));
    });

    test('each Plus feature has its own line; held users fix the payment; no upgrade = OK only', () {
      for (final f in [PlusFeatures.travelMode, PlusFeatures.profileViews, PlusFeatures.groupChat, PlusFeatures.nearMe, PlusFeatures.plusBadge, PlusFeatures.womenOnly]) {
        final v = PlusView.of(f, limits: seekerLimits());
        expect(v.title, ItemLimitStrings.plusFeatureTitle, reason: f);
        expect(v.body, ItemLimitStrings.featureLine(f));
        expect(v.primary, PlusAction.getPlus);
        expect(PlusView.of(f, limits: seekerLimits(state: 'OnHold')).primary, PlusAction.fixPayment);
        expect(PlusView.of(f, limits: seekerLimits(canUpgrade: false)).primary, PlusAction.ok);
      }
      expect(PlusFeatures.all.length, 8);
    });

    test('time reads like the frame: 3 Dec, 5:44 AM', () {
      expect(PlusTime.format(DateTime(2026, 12, 3, 5, 44)), '3 Dec, 5:44 AM');
      expect(PlusTime.format(DateTime(2026, 12, 3, 12, 5)), '3 Dec, 12:05 PM');
      expect(PlusTime.format(DateTime(2026, 12, 3, 0, 1)), '3 Dec, 12:01 AM');
    });
  });

  group('locked banner, strips and when lines', () {
    test('banner words per mix of plans and events', () {
      expect(ItemLimitStrings.lockedBanner(3, 0), '3 plans are locked. Subscribe to unlock or delete them.');
      expect(ItemLimitStrings.lockedBanner(1, 0), '1 plan is locked. Subscribe to unlock or delete them.');
      expect(ItemLimitStrings.lockedBanner(0, 2), '2 events are locked. Subscribe to unlock or delete them.');
      expect(ItemLimitStrings.lockedBanner(3, 1), '3 plans and 1 event are locked. Subscribe to unlock or delete them.');
      expect(ItemLimitStrings.lockedBanner(0, 0, 1), '1 ride is locked. Subscribe to unlock or delete them.');
      expect(ItemLimitStrings.lockedBanner(1, 1, 2), '1 plan, 1 event and 2 rides are locked. Subscribe to unlock or delete them.');
    });

    test('V-SUB-04: over-limit banner words (no Subscribe in the sentence)', () {
      expect(ItemLimitStrings.lockedBannerOverLimit(4, 0), '4 plans are locked. Delete a plan to unlock one.');
      expect(ItemLimitStrings.lockedBannerOverLimit(0, 1), '1 event is locked. Delete an event to unlock one.');
      expect(ItemLimitStrings.lockedBannerOverLimit(2, 1), '2 plans and 1 event are locked. Delete a plan or an event to unlock one.');
      expect(ItemLimitStrings.deleteToUnlock(ItemKind.event), 'Delete an event to unlock this one');
      expect(ItemLimitStrings.deleteToUnlock(ItemKind.plan), 'Delete a plan to unlock this one');
      expect(ItemLimitStrings.lockedBannerOverLimit(0, 0, 1), '1 ride is locked. Delete a ride to unlock one.');
      expect(ItemLimitStrings.deleteToUnlock(ItemKind.ride), 'Delete a ride to unlock this one');
    });

    test('V-SUB-14: the ending strip shows for a women-only item even under the Free number', () {
      final now = DateTime(2026, 12, 28);
      expect(StripView.of(seekerLimits(state: 'Cancelled', plansUsed: 2, womenOnlyOpen: true), SeekerMe.cancelled(), now: now)!.kind, StripKind.ending);
      expect(StripView.of(seekerLimits(state: 'Cancelled', plansUsed: 2), SeekerMe.cancelled(), now: now), isNull);
      expect(StripView.of(seekerLimits(state: 'Cancelled', plansUsed: 2, womenOnlyOpen: true), SeekerMe.cancelled(), now: DateTime(2026, 12, 1)), isNull, reason: 'more than 7 days left');
    });

    test('L8 strip per state; none while active, free or trial', () {
      final now = DateTime(2026, 12, 28);
      expect(StripView.of(seekerLimits(state: 'Plus'), SeekerMe.plus()), isNull);
      expect(StripView.of(seekerLimits(), SeekerMe.free()), isNull);
      expect(StripView.of(seekerLimits(state: 'Grace'), SeekerMe.grace())!.kind, StripKind.grace);
      expect(StripView.of(seekerLimits(state: 'OnHold'), SeekerMe.onHold())!.text, ItemLimitStrings.stripOnHold);
      expect(StripView.of(seekerLimits(state: 'OnHold'), SeekerMe.onHold(paused: true))!.action, ItemLimitStrings.resume);
      expect(StripView.of(seekerLimits(state: 'Ended'), SeekerMe.ended())!.text, ItemLimitStrings.stripEnded);
      final ending = StripView.of(seekerLimits(state: 'Cancelled', plansUsed: 7), SeekerMe.cancelled(), now: now);
      expect(ending!.text, 'Bakhli Plus ends on 2 Jan');
      expect(StripView.of(seekerLimits(state: 'Cancelled', plansUsed: 3), SeekerMe.cancelled(), now: now), isNull, reason: 'nothing would lock');
      expect(StripView.of(seekerLimits(state: 'Cancelled', plansUsed: 7), SeekerMe.cancelled(), now: DateTime(2026, 12, 1)), isNull, reason: 'more than 7 days left');
      expect(StripView.of(SeekerItemLimits.unknown, SeekerMe.grace()), isNull);
    });

    test('locked row when lines: exact, rough and event', () {
      expect(ItemWhen.ofMap(const {'mode': 'exact', 'startDate': '2026-12-20', 'endDate': '2026-12-22'}), '20 – 22 Dec');
      expect(ItemWhen.ofMap(const {'mode': 'rough', 'months': 2}), OutingStrings.withinMonths(2));
      expect(ItemWhen.ofMap(const {'mode': 'at', 'eventAt': '2026-12-28T10:00:00'}), '28 Dec');
    });
  });

  group('Seeker Plans & Billing copy (S1-S5b)', () {
    test('profile line and pill per state', () {
      expect(const SeekerPlanCopy().profileLine(SeekerMe.free()), 'Free plan');
      expect(const SeekerPlanCopy().profileLine(SeekerMe.plus()), 'Renews on 2 Jan 2027');
      expect(const SeekerPlanCopy().profileLine(SeekerMe.cancelled()), 'Plus till 2 Jan 2027');
      expect(const SeekerPlanCopy().profileLine(SeekerMe.grace()), 'Payment issue');
      expect(const SeekerPlanCopy().profileLine(SeekerMe.onHold()), 'Payment on hold');
      expect(const SeekerPlanCopy().profileLine(SeekerMe.onHold(paused: true)), 'Paused. Resumes on 20 Jan 2027');
      expect(const SeekerPlanCopy().profileLine(SeekerMe.ended()), 'Subscription ended');
      expect(SeekerPlanCopy.pill(SeekerMe.free()), SeekerPlanPill.upgrade);
      expect(SeekerPlanCopy.pill(SeekerMe.ended()), SeekerPlanPill.upgrade);
      expect(SeekerPlanCopy.pill(SeekerMe.plus()), SeekerPlanPill.manage);
      expect(SeekerPlanCopy.pill(SeekerMe.grant()), SeekerPlanPill.manage);
      expect(SeekerPlanCopy.pill(SeekerMe.grace()), SeekerPlanPill.fix);
      expect(SeekerPlanCopy.pill(SeekerMe.onHold()), SeekerPlanPill.fix);
    });

    test('the locked note names a locked ride, alone or with a plan', () {
      expect(ItemLimitStrings.lockedNote(0, 0, 1), '1 ride is locked. Delete them or subscribe again to unlock.');
      expect(ItemLimitStrings.lockedNote(1, 0, 1), '1 plan and 1 ride are locked. Delete them or subscribe again to unlock.');
      final v = PlanValues.fromCatalog([seekerFreePlan(), seekerPlusPlan()]);
      installMe(seekerLimits(state: 'Ended', ridesUsed: 1, ridesLocked: 1));
      addTearDown(Get.reset);
      expect(const SeekerPlanCopy().subNote(PlanCardState.ended, SeekerMe.ended(), v), ItemLimitStrings.lockedNote(0, 0, 1));
      Get.reset();
      installMe(seekerLimits(state: 'Ended', plansUsed: 4, plansLocked: 1, ridesUsed: 1, ridesLocked: 1));
      expect(const SeekerPlanCopy().subNote(PlanCardState.ended, SeekerMe.ended(), v), ItemLimitStrings.lockedNote(1, 0, 1));
    });

    test('compare rows come from the catalog keys of the frame (S1)', () {
      final v = PlanValues.fromCatalog([seekerFreePlan(), seekerPlusPlan()]);
      final rows = const SeekerPlanCopy().compareRows(v);
      final labels = [for (final r in rows) r.label];
      expect(labels, [
        ItemLimitStrings.rowPlans,
        ItemLimitStrings.rowEvents,
        ItemLimitStrings.rowRides,
        ItemLimitStrings.rowFriendRequests,
        ItemLimitStrings.rowJoinRequests,
        ItemLimitStrings.rowNewChats,
        ItemLimitStrings.rowWomenOnly,
        ItemLimitStrings.rowProfileViews,
        ItemLimitStrings.rowTravelMode,
        ItemLimitStrings.rowPeopleNear,
        ItemLimitStrings.rowPlusBadge,
      ]);
      expect([for (final c in rows[9].cells) c.kind], [PlanCellKind.no, PlanCellKind.yes], reason: 'People Near You: Free no, Plus yes');
      expect([for (final c in rows.first.cells) c.text], ['4', '10']);
      expect([for (final c in rows[2].cells) c.text], ['1', '6'], reason: 'Bike Rides: Free 1, Plus 6');
      expect(rows[2].art, HubArt.motorcycle);
      expect([for (final c in rows[7].cells) c.text], [ItemLimitStrings.countWord, ItemLimitStrings.seeWho]);
      expect(SeekerPlanCopy.haveLines(v).first, '10 plans, 6 events and 6 bike rides');
      expect(ItemLimitStrings.havePlansEvents(6, 6, null), '6 plans and 6 events', reason: 'an old catalog without the ride key');
      expect(ItemLimitStrings.plusActiveBody(6, 6, 6), 'You can now create up to 6 plans, 6 events and 6 bike rides, and see who viewed you.');
    });

    test('current-plan card text, tag and tone per state', () {
      PlusCardView? of(MyPlanModel me) => PlusCardView.of(PlanCardStates.ofPlan(me), me, price: '₹199');
      expect(of(SeekerMe.plus())!.sub, 'Renews on 2 Jan 2027 · ₹199 / month');
      expect(of(SeekerMe.plus())!.tag, ItemLimitStrings.tagActive);
      expect(of(SeekerMe.cancelled())!.sub, 'Ends on 2 Jan 2027');
      expect(of(SeekerMe.ended())!.tag, ItemLimitStrings.tagEnded);
      expect(of(SeekerMe.grace())!.sub, ItemLimitStrings.couldNotRenew);
      expect(of(SeekerMe.onHold())!.tag, ItemLimitStrings.tagOnHold);
      expect(of(SeekerMe.onHold(paused: true))!.tag, ItemLimitStrings.tagPaused);
      expect(of(SeekerMe.free()), isNull);
    });

    test('the Seeker copy is registered for the shared screen', () {
      expect(PlanCopies.of('Seeker'), isA<SeekerPlanCopy>());
    });
  });

  test('the read-only member copy has no billing word', () {
    for (final k in ItemKind.values) {
      for (final line in [ItemLimitStrings.readOnlyPage(k), ItemLimitStrings.readOnlyShort(k), ItemLimitStrings.chatReadOnly, ItemLimitStrings.tagReadOnly]) {
        for (final w in billingWords) {
          expect(line.contains(w), isFalse, reason: '"$line" says "$w"');
        }
      }
    }
  });

  test('OutingKind is the limit kind (one enum)', () {
    expect(OutingKind.event, ItemKind.event);
  });
}

extension on LimitData {
  LimitData copyLimits({required int free, required int paid}) => LimitData(
        kind: kind,
        limit: limit,
        used: used,
        locked: locked,
        freeLimit: free,
        paidLimit: paid,
        canUpgrade: canUpgrade,
        planStateWire: planStateWire,
        endsAt: endsAt,
      );
}
