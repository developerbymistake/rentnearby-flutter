import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/outings/create/create_limits.dart';
import 'package:bakhli/features/outings/create/plan_quick_picks.dart';
import 'package:bakhli/features/outings/create/who_rule.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/dates/travel_quick_picks.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_rules.dart';
import 'package:bakhli/features/owner_core/plan/plan_card_state.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('plan quick picks on every weekday', () {
    for (var i = 0; i < 7; i++) {
      final today = DateTime(2026, 11, 30).add(Duration(days: i));
      test('from ${today.weekday} (${today.toIso8601String().substring(0, 10)})', () {
        final w = PlanQuickPicks.thisWeekend(today);
        expect(w.start.isBefore(today), isFalse, reason: 'never in the past');
        expect(w.start.weekday == DateTime.saturday || w.start.weekday == DateTime.sunday, isTrue);
        expect(w.start.weekday, DateTime.saturday);
        expect(w.end.difference(w.start).inDays, 1);
        expect(OutingRules.isValidExactRange(w.start, w.end, today), isTrue);
        final n = PlanQuickPicks.nextWeek(today);
        expect(n.start.weekday, DateTime.monday);
        expect(n.start.isAfter(today), isTrue);
        expect(n.end.difference(n.start).inDays, 4);
        expect(OutingRules.isValidExactRange(n.start, n.end, today), isTrue, reason: 'inside the 5-night cap');
        expect(PlanQuickPicks.matching(w.start, w.end, today), PlanQuickPicks.weekendId);
        expect(PlanQuickPicks.matching(n.start, n.end, today), PlanQuickPicks.nextWeekId);
      });
    }

    test('Saturday gives today and tomorrow, Sunday gives the next weekend', () {
      final sat = DateTime(2026, 12, 5);
      expect(PlanQuickPicks.thisWeekend(sat).start, sat);
      expect(PlanQuickPicks.thisWeekend(sat).end, DateTime(2026, 12, 6));
      final sun = DateTime(2026, 12, 6);
      expect(PlanQuickPicks.thisWeekend(sun).start, DateTime(2026, 12, 12));
      expect(PlanQuickPicks.thisWeekend(sun).end, DateTime(2026, 12, 13));
      expect(PlanQuickPicks.matching(DateTime(2026, 12, 1), DateTime(2026, 12, 2), sat), isNull);
    });

    test('Trips create and travel details share one rule', () {
      for (var i = 0; i < 7; i++) {
        final d = DateTime(2026, 11, 30).add(Duration(days: i));
        expect(TravelQuickPicks.weekend(d).start, PlanQuickPicks.thisWeekend(d).start);
        expect(TravelQuickPicks.weekend(d).end, PlanQuickPicks.thisWeekend(d).end);
        expect(TravelQuickPicks.nextWeek(d).start, PlanQuickPicks.nextWeek(d).start);
      }
    });
  });

  group('Who step mirrors gender_rule_table.json', () {
    final table = jsonDecode(File('test/contract_samples/outings/gender_rule_table.json').readAsStringSync()) as Map<String, dynamic>;
    final rows = (table['create'] as List).cast<Map<String, dynamic>>();

    for (final r in rows) {
      final gender = r['creatorGender'] as String;
      final join = JoinGender.parse(r['joinGender']);
      final plus = r['hasPlus'] as bool;
      test('$gender picks ${join.wire} with Plus $plus -> ${r['allowed']}', () {
        final v = WhoView(gender: gender, hasPlus: plus, planState: plus ? PlanCardState.plus : PlanCardState.free);
        expect(v.allows(join), r['allowed']);
        final t = v.tap(join);
        if (r['allowed'] == true) {
          expect(t, WhoTap.selected);
        } else if (r['errorType'] == 'PlusRequired') {
          expect(t, WhoTap.needsPlus);
        } else {
          expect(t, switch (r['reason']) {
            'men' => WhoTap.menCannotWomen,
            'women' => WhoTap.womenCannotMen,
            _ => WhoTap.needsGender,
          });
        }
      });
    }

    test('card locks per creator (frames 6, 6b, 6c)', () {
      const man = WhoView(gender: 'Male', hasPlus: true, planState: PlanCardState.plus);
      expect([man.menLocked, man.womenLocked, man.womenTag], [false, true, false], reason: 'a man never makes a women-only plan, with or without Plus');
      const woman = WhoView(gender: 'Female', hasPlus: false, planState: PlanCardState.free);
      expect([woman.menLocked, woman.womenLocked, woman.womenTag], [true, false, true]);
      for (final v in const [
        WhoView(gender: 'Female', hasPlus: false, planState: PlanCardState.onHold),
        WhoView(gender: 'Female', hasPlus: false, planState: PlanCardState.onHold, paused: true),
        WhoView(gender: 'Female', hasPlus: false, planState: PlanCardState.free, pending: true),
      ]) {
        expect([v.womenLocked, v.womenTag], [true, true], reason: 'L9: on hold, paused or pending locks Women and keeps PLUS (${v.note})');
      }
      expect(const WhoView(gender: 'Female', hasPlus: true, planState: PlanCardState.plus, paused: true).womenLocked, isFalse);
      const other = WhoView(gender: 'Other', hasPlus: true, planState: PlanCardState.plus);
      expect([other.menLocked, other.womenLocked, other.note], [true, true, WhoNote.genderMissing]);
      const empty = WhoView(gender: '', hasPlus: false, planState: PlanCardState.free);
      expect(empty.note, WhoNote.genderMissing);
      const unknown = WhoView(gender: null, hasPlus: false, planState: PlanCardState.unknown);
      expect([unknown.menLocked, unknown.womenLocked, unknown.tap(JoinGender.women)], [false, false, WhoTap.selected], reason: 'profile not loaded: server decides');
    });

    test('the Women line per planState (L9 copy table)', () {
      WhoNote noteFor(PlanCardState s, bool plus) => WhoView(gender: 'Female', hasPlus: plus, planState: s).note;
      for (final s in [PlanCardState.free, PlanCardState.ended, PlanCardState.paymentOff, PlanCardState.unknown]) {
        expect(noteFor(s, false), WhoNote.womenIsPlus, reason: '$s without the key -> See Plus');
      }
      expect(noteFor(PlanCardState.onHold, false), WhoNote.onHold, reason: 'on hold -> Fix payment');
      for (final s in [PlanCardState.plus, PlanCardState.trial, PlanCardState.cancelled, PlanCardState.grace, PlanCardState.adminGrant]) {
        expect(noteFor(s, true), WhoNote.info, reason: '$s with the key -> Women selectable');
      }
      expect(const WhoView(gender: 'Male', hasPlus: false, planState: PlanCardState.free).note, WhoNote.info);
    });

    test('Plus not on sale: no PLUS tag and no See Plus line, Women stays locked', () {
      const v = WhoView(gender: 'Female', hasPlus: false, planState: PlanCardState.free, canUpgrade: false);
      expect(v.note, WhoNote.info);
      expect(v.womenTag, isFalse);
      expect(v.allows(JoinGender.women), isFalse);
      const held = WhoView(gender: 'Female', hasPlus: false, planState: PlanCardState.onHold, canUpgrade: false);
      expect(held.note, WhoNote.onHold, reason: 'a held payment is still fixable');
    });

    test('paused in Google Play -> paused line, on hold keeps Fix payment (V-SUB-05)', () {
      const paused = WhoView(gender: 'Female', hasPlus: false, planState: PlanCardState.onHold, paused: true);
      expect(paused.note, WhoNote.paused);
      const held = WhoView(gender: 'Female', hasPlus: false, planState: PlanCardState.onHold);
      expect(held.note, WhoNote.onHold);
      expect(const WhoView(gender: 'Female', hasPlus: true, planState: PlanCardState.plus, paused: true).note, WhoNote.info);
      expect(const WhoView(gender: 'Male', hasPlus: false, planState: PlanCardState.onHold, paused: true).note, WhoNote.info);
    });

    test('purchase pending -> pending line, not See Plus (V-SUB-06, frame L9)', () {
      for (final s in [PlanCardState.free, PlanCardState.onHold, PlanCardState.ended]) {
        expect(WhoView(gender: 'Female', hasPlus: false, planState: s, pending: true).note, WhoNote.pending, reason: '$s');
      }
      const v = WhoView(gender: 'Female', hasPlus: false, planState: PlanCardState.free, pending: true);
      expect(v.allows(JoinGender.women), isFalse, reason: 'Women unlocks only when the server grants Plus');
      expect(const WhoView(gender: 'Female', hasPlus: true, planState: PlanCardState.plus, pending: true).note, WhoNote.info);
      expect(const WhoView(gender: '', hasPlus: false, planState: PlanCardState.free, pending: true).note, WhoNote.genderMissing);
    });
  });

  group('limit refusals go to the limit seam with the contract data', () {
    test('PlanLimitReached', () {
      const f = OutingLimitReached(OutingErrorTypes.planLimitReached, 409,
          LimitData(kind: ItemKind.plan, limit: 2, used: 2, freeLimit: 2, paidLimit: 10, canUpgrade: true, planStateWire: 'Free'));
      expect(CreateLimits.handles(f), isTrue);
      expect(CreateLimits.dataOf(f), {
        'kind': 'plan',
        'limit': 2,
        'used': 2,
        'locked': 0,
        'freeLimit': 2,
        'paidLimit': 10,
        'canUpgrade': true,
        'planState': 'Free',
      });
    });

    test('PlusRequired and ItemLockedByPlan; others are not limits', () {
      expect(CreateLimits.dataOf(const OutingPlusRequired(403, PlusRequiredData(feature: 'womenOnly', canUpgrade: true, planStateWire: 'Free'))),
          {'feature': 'womenOnly', 'canUpgrade': true, 'planState': 'Free'});
      expect(CreateLimits.dataOf(const OutingLocked(409, ItemLockedData(kind: ItemKind.event, lockReason: ItemLockReason.plan)))!['lockReason'], 'plan');
      expect(CreateLimits.handles(const OutingOffline()), isFalse);
      expect(CreateLimits.handles(const OutingGenderRefused(OutingErrorTypes.genderRuleRefused, 403, joinGender: 'F')), isFalse);
    });
  });
}
