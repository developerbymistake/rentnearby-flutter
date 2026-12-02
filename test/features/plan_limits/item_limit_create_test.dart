import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/plan_limits/item_limit_gate.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import 'plan_limits_kit.dart';

// The create entry (Trips tab start cards, APP-2) asks the gate first; the submit (APP-1) hands a server refusal back to it.
// Same numbers either way: the pre-check builds LimitData from /social/me, the refusal carries it.
void main() {
  useBuddyRenderScale();

  late RecordingActions actions;

  setUp(() {
    actions = RecordingActions();
    ItemLimitGate.debugReset();
    ItemLimitGate.actions = actions;
    ItemLimitGate.facts = () => const LimitFacts();
  });

  tearDown(() {
    ItemLimitGate.debugReset();
    Get.reset();
  });

  test('the pre-check data equals the refusal data of the contract sample', () {
    final me = seekerLimits(plansUsed: 4);
    final pre = LimitData.fromLimits(ItemKind.plan, me);
    final server = LimitData.fromJson(sample('error_PlanLimitReached.json')['data'] as Map<String, dynamic>);
    expect((pre.kind, pre.limit, pre.used, pre.locked, pre.freeLimit, pre.paidLimit, pre.canUpgrade, pre.planStateWire),
        (server.kind, server.limit, server.used, server.locked, server.freeLimit, server.paidLimit, server.canUpgrade, server.planStateWire));
  });

  test('the refusal maps to the typed limit failure', () {
    final s = sample('error_EventLimitReached.json');
    final f = OutingFailure.fromRefusal(type: s['type'] as String, status: s['status'] as int, data: s['data'] as Map<String, dynamic>);
    expect(f, isA<OutingLimitReached>());
    expect((f as OutingLimitReached).data.kind, ItemKind.event);
  });

  testWidgets('a create refused at submit (raced on another device) shows the same sheet and keeps the flow open', (t) async {
    installMe(seekerLimits(plansUsed: 3));
    ItemLimitGate.limits = () => seekerLimits(plansUsed: 3);
    final steps = <String>[];
    await pumpAt(t, opener((c) async {
      if (await ItemLimitGate.ensureCanCreate(ItemKind.plan, c)) steps.add('flow');
      final s = sample('error_PlanLimitReached.json');
      final handled = await ItemLimitGate.handleFailure(
        OutingFailure.fromRefusal(type: s['type'] as String, status: 409, data: s['data'] as Map<String, dynamic>),
        context: c,
      );
      steps.add(handled ? 'sheet' : 'none');
    }));
    await t.tap(find.byKey(const ValueKey('open')));
    await settle(t);
    expect(steps, ['flow']);
    expect(find.byKey(const ValueKey('limit_sheet_a')), findsOneWidget);
    Navigator.of(t.element(find.byKey(const ValueKey('limit_sheet_a')))).pop();
    await settle(t);
    expect(steps, ['flow', 'sheet']);
  });

  testWidgets('after a delete the numbers drop below the cap and the next tap opens the flow', (t) async {
    var used = 4;
    ItemLimitGate.limits = () => seekerLimits(plansUsed: used);
    final results = <bool>[];
    await pumpAt(t, opener((c) async => results.add(await ItemLimitGate.ensureCanCreate(ItemKind.plan, c))));
    await t.tap(find.byKey(const ValueKey('open')));
    await settle(t);
    Navigator.of(t.element(find.byKey(const ValueKey('limit_sheet_a')))).pop();
    await settle(t);
    used = 3;
    await t.tap(find.byKey(const ValueKey('open')));
    await settle(t);
    expect(results, [false, true]);
  });
}
