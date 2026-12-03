import 'dart:async';

import 'package:bakhli/design/extra/sheet_close_button.dart';
import 'package:bakhli/features/plan_limits/item_limit_gate.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_sheet.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/plan_limits/plus_gate.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/five_sizes.dart';
import 'plan_limits_kit.dart';

// ItemLimitGate = the old TripLimitGate.ensureSlot moved to plan_limits (RR-11): same single-flight shape, but it reads
// `/social/me.limits` (RR-2: no `/trips/slots`, no HTTP call) and opens ItemLimitSheet (frames S8, S9, L1, L1b, L2).
void main() {
  useBuddyRenderScale();

  late RecordingActions actions;
  late int limitReads;

  setUp(() {
    actions = RecordingActions();
    limitReads = 0;
    ItemLimitGate.debugReset();
    ItemLimitGate.actions = actions;
    ItemLimitGate.facts = () => const LimitFacts();
    PlusGate.actions = actions;
  });

  tearDown(() {
    ItemLimitGate.debugReset();
    Get.reset();
  });

  void useLimits(SeekerItemLimits l) => ItemLimitGate.limits = () {
        limitReads++;
        return l;
      };

  group('gate', () {
    test('under the limit opens the flow; the only read is the cached limits', () async {
      useLimits(seekerLimits(plansUsed: 3));
      expect(await ItemLimitGate.ensureCanCreate(ItemKind.plan), isTrue);
      expect(limitReads, 1);
      expect(actions.calls, isEmpty);
    });

    test('unknown limits never block (the server enforces)', () async {
      useLimits(SeekerItemLimits.unknown);
      expect(await ItemLimitGate.ensureCanCreate(ItemKind.event), isTrue);
    });

    test('plans and events count apart (used >= limit per kind)', () async {
      useLimits(seekerLimits(plansUsed: 4, eventsUsed: 1));
      expect(await ItemLimitGate.ensureCanCreate(ItemKind.event), isTrue);
    });

    testWidgets('at the limit: the sheet opens and the flow does not', (t) async {
      useLimits(seekerLimits(plansUsed: 4));
      bool? result;
      await pumpAt(t, opener((c) async => result = await ItemLimitGate.ensureCanCreate(ItemKind.plan, c)));
      await openIt(t);
      expect(find.byKey(const ValueKey('limit_sheet_a')), findsOneWidget);
      expect(find.text('You have 4 plans'), findsOneWidget);
      await t.tap(find.text(ItemLimitStrings.manageMyPlans));
      await settle(t);
      expect(result, isFalse);
      expect(actions.calls, ['mine:plan']);
    });

    testWidgets('a second tap while the sheet is up is ignored (single flight)', (t) async {
      useLimits(seekerLimits(plansUsed: 4));
      final results = <bool>[];
      await pumpAt(t, opener((c) async {
        unawaited(ItemLimitGate.ensureCanCreate(ItemKind.plan, c).then(results.add));
        results.add(await ItemLimitGate.ensureCanCreate(ItemKind.plan, c));
      }));
      await openIt(t);
      expect(results, [false]);
      expect(find.byKey(const ValueKey('limit_sheet_a')), findsOneWidget);
    });

    testWidgets('Get Plus opens Plans & Billing', (t) async {
      useLimits(seekerLimits(plansUsed: 4));
      await pumpAt(t, opener((c) => ItemLimitGate.ensureCanCreate(ItemKind.plan, c)));
      await openIt(t);
      await t.tap(find.byKey(const ValueKey('plan_sheet_primary')));
      await settle(t);
      expect(actions.calls, ['plans']);
      expect(find.byKey(const ValueKey('limit_sheet_a')), findsNothing);
    });
  });

  group('server refusals', () {
    testWidgets('PlanLimitReached opens the sheet from the refusal data and refreshes /social/me', (t) async {
      final me = installMe(seekerLimits());
      final s = sample('error_PlanLimitReached.json');
      await pumpAt(t, opener((c) => ItemLimitGate.handleRefusal(s['type'] as String, s['data'] as Map<String, dynamic>, context: c)));
      await openIt(t);
      expect(find.byKey(const ValueKey('limit_sheet_a')), findsOneWidget);
      expect(me.invalidations, 1);
    });

    testWidgets('EventLimitReached in the cancelled state opens L1', (t) async {
      installMe(seekerLimits(state: 'Cancelled'));
      final d = sample('error_EventLimitReached.json');
      await pumpAt(t, opener((c) => ItemLimitGate.handleRefusal(d['type'] as String, sample('limit_data_event_cancelled.json'), context: c, kind: ItemKind.event)));
      await openIt(t);
      expect(find.byKey(const ValueKey('limit_sheet_c')), findsOneWidget);
      await t.tap(find.text(ItemLimitStrings.resubscribe));
      await settle(t);
      expect(actions.calls, ['play']);
    });

    testWidgets('PlusRequired opens the Plus sheet for women-only', (t) async {
      installMe(seekerLimits());
      final s = sample('error_PlusRequired.json');
      await pumpAt(t, opener((c) => ItemLimitGate.handleRefusal(s['type'] as String, s['data'] as Map<String, dynamic>, context: c)));
      await openIt(t);
      expect(find.byKey(const ValueKey('plus_sheet_womenOnly')), findsOneWidget);
      expect(find.text(ItemLimitStrings.plusFeatureTitle), findsOneWidget);
    });

    testWidgets('JoinRequestLimit and NewChatLimit open L10 and L11', (t) async {
      installMe(seekerLimits());
      final j = sample('error_JoinRequestLimit.json');
      await pumpAt(t, opener((c) => ItemLimitGate.handleRefusal(j['type'] as String, j['data'] as Map<String, dynamic>, context: c)));
      await openIt(t);
      expect(find.byKey(const ValueKey('plus_sheet_joinRequests')), findsOneWidget);
      await t.tap(find.text(ItemLimitStrings.seeMyRequests));
      await settle(t);
      expect(actions.calls, ['requests']);
      expect(actions.requestsKind, ItemKind.plan);
      actions.calls.clear();
      await pumpAt(t, opener((c) => ItemLimitGate.handleRefusal(j['type'] as String, j['data'] as Map<String, dynamic>, context: c, kind: ItemKind.event)));
      await openIt(t);
      await t.tap(find.text(ItemLimitStrings.seeMyRequests));
      await settle(t);
      expect(actions.requestsKind, ItemKind.event, reason: 'a refused event join opens My Events');
      final n = sample('error_NewChatLimit.json');
      await pumpAt(t, opener((c) => ItemLimitGate.handleRefusal(n['type'] as String, n['data'] as Map<String, dynamic>, context: c)));
      await openIt(t);
      expect(find.byKey(const ValueKey('plus_sheet_newChats')), findsOneWidget);
    });

    testWidgets('ItemLockedByPlan and OutingReadOnly are handled with a toast (no sheet)', (t) async {
      final l = sample('error_ItemLockedByPlan.json');
      final results = <bool>[];
      await pumpAt(t, opener((c) async {
        results.add(await ItemLimitGate.handleRefusal(l['type'] as String, l['data'] as Map<String, dynamic>, context: c));
        results.add(await ItemLimitGate.handleRefusal('OutingReadOnly', const {}, context: c));
      }));
      await openIt(t);
      expect(results, [true, true]);
      expect(find.byType(BottomSheet), findsNothing);
      await t.pump(const Duration(seconds: 6));
    });

    test('types of other lanes are left to them', () async {
      expect(await ItemLimitGate.handleRefusal('TripFull', const {}), isFalse);
      expect(await ItemLimitGate.handleFailure(const OutingOffline()), isFalse);
    });
  });

  group('sheet: every variant fits from 320 x 568 to a tablet at text 1.3', () {
    final cases = <String, (LimitData, LimitFacts)>{
      'a': (LimitData(kind: ItemKind.plan, limit: 4, used: 4, freeLimit: 4, paidLimit: 10, canUpgrade: true, planStateWire: 'Free'), const LimitFacts()),
      'b': (LimitData(kind: ItemKind.plan, limit: 10, used: 10, freeLimit: 4, paidLimit: 10, planStateWire: 'Plus'), const LimitFacts()),
      'c': (LimitData(kind: ItemKind.event, limit: 6, used: 6, freeLimit: 2, paidLimit: 6, planStateWire: 'Cancelled', endsAt: DateTime(2027, 1, 2)), const LimitFacts()),
      'd': (LimitData(kind: ItemKind.plan, limit: 10, used: 10, freeLimit: 4, paidLimit: 10, planStateWire: 'Grace'), const LimitFacts()),
      'e': (LimitData(kind: ItemKind.plan, limit: 4, used: 7, freeLimit: 4, paidLimit: 10, canUpgrade: true, planStateWire: 'OnHold'), const LimitFacts()),
      'f': (LimitData(kind: ItemKind.plan, limit: 4, used: 7, freeLimit: 4, paidLimit: 10, planStateWire: 'OnHold'), LimitFacts(paused: true, resumesAt: DateTime(2027, 1, 20))),
      'g': (LimitData(kind: ItemKind.plan, limit: 4, used: 4, locked: 3, freeLimit: 4, paidLimit: 10, canUpgrade: true, planStateWire: 'Ended'), const LimitFacts()),
      'h': (LimitData(kind: ItemKind.plan, limit: 4, used: 4, freeLimit: 4, paidLimit: 10, canUpgrade: true, planStateWire: 'Free'), const LimitFacts(pending: true)),
      'i': (LimitData(kind: ItemKind.plan, limit: 4, used: 4, freeLimit: 4, paidLimit: 10, planStateWire: 'PaymentOff'), const LimitFacts()),
      'j': (LimitData(kind: ItemKind.plan, limit: 4, used: 4, freeLimit: 4, paidLimit: 10, canUpgrade: true, planStateWire: 'Free'), const LimitFacts(priceMissing: true)),
    };
    for (final e in cases.entries) {
      testSevenSizes('variant ${e.key}', () => opener((c) => ItemLimitSheet.show(c, e.value.$1, facts: e.value.$2, actions: RecordingActions())),
          sizes: const [Size(320, 568), Size(360, 800), Size(800, 1280)], check: (t, size, scale) async {
        await openIt(t);
        expect(find.byKey(ValueKey('limit_sheet_${e.key}')), findsOneWidget);
        if (e.key == 'h') {
          expect(find.byKey(const ValueKey('plan_sheet_primary')), findsNothing, reason: 'frame L2: pending has no button');
          expect(t.getRect(find.byType(SheetCloseButton)).top, greaterThanOrEqualTo(0));
        } else {
          final primary = t.getRect(find.byKey(const ValueKey('plan_sheet_primary')));
          expect(primary.bottom, lessThanOrEqualTo(size.height), reason: 'the button is on screen');
        }
        expect(find.byKey(const ValueKey('plan_sheet_body')), findsOneWidget);
      });
    }

    testWidgets('V-SUB-10 H: pending has no button and closes by its close', (t) async {
      final a = RecordingActions();
      await pumpAt(t, opener((c) => ItemLimitSheet.show(c, cases['h']!.$1, facts: cases['h']!.$2, actions: a)));
      await openIt(t);
      expect(find.text(ItemLimitStrings.pendingBody), findsOneWidget);
      expect(find.byKey(const ValueKey('plan_sheet_primary')), findsNothing);
      expect(find.byKey(const ValueKey('plan_sheet_secondary')), findsNothing);
      expect(find.text(ItemLimitStrings.ok), findsNothing);
      await t.tap(find.byType(SheetCloseButton));
      await settle(t);
      expect(find.byKey(const ValueKey('limit_sheet_h')), findsNothing);
      expect(a.calls, isEmpty);
    });

    testWidgets('J: the disabled button does nothing', (t) async {
      final a = RecordingActions();
      await pumpAt(t, opener((c) => ItemLimitSheet.show(c, cases['j']!.$1, facts: cases['j']!.$2, actions: a)));
      await openIt(t);
      expect(find.text(ItemLimitStrings.priceUnavailable), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('plan_sheet_primary')), warnIfMissed: false);
      await settle(t);
      expect(a.calls, isEmpty);
      expect(find.byKey(const ValueKey('limit_sheet_j')), findsOneWidget);
    });
  });
}
