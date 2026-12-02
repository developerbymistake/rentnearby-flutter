import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_plans.dart';
import 'package:bakhli/features/owner_core/plan/plan_card_state.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/plan_limits/plus_gate.dart';
import 'package:bakhli/features/plan_limits/seeker_plan_copy.dart';
import 'package:bakhli/features/plan_limits/seeker_plan_keys.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import 'plan_limits_kit.dart';

// People search switch (EXPLORE_ARCH 4.8, Z7) and the T1 / people options of PlusGate.show (Z21).
void main() {
  useBuddyRenderScale();

  late RecordingActions actions;

  setUp(() {
    actions = RecordingActions();
    PlusGate.actions = actions;
  });

  tearDown(Get.reset);

  test('limits.peopleSearch parses from /social/me and defaults to off', () {
    expect(SocialMe.fromJson(sample('social_me.json')).itemLimits.peopleSearch, isFalse);
    expect(SeekerItemLimits.fromJson({'peopleSearch': true, 'planState': 'Free'}).peopleSearch, isTrue);
    expect(SeekerItemLimits.fromJson({'planState': 'Free'}).peopleSearch, isFalse);
    expect(SeekerItemLimits.unknown.peopleSearch, isFalse);
  });

  test('wire feature, plan key and the Plus line', () {
    expect(PlusFeatures.peopleSearch, 'peopleSearch');
    expect(PlusFeatures.all, contains(PlusFeatures.peopleSearch));
    expect(SeekerPlanKeys.peopleSearch, 'SeekerPeopleSearch');
    expect(ItemLimitStrings.featureLine('peopleSearch'), 'See everyone going there and use smart filters with Bakhli Plus.');
    expect(ItemLimitStrings.featureLine('nearMe'), 'Hear about new plans and events near you with Bakhli Plus.', reason: 'owner decision 3: near you, not in your city');
  });

  test('the people search sheet: Get Plus + Not now, held = Fix payment, no upgrade = OK', () {
    final v = PlusView.of(PlusFeatures.peopleSearch, limits: seekerLimits());
    expect((v.title, v.body), (ItemLimitStrings.plusFeatureTitle, ItemLimitStrings.featureLine('peopleSearch')));
    expect((v.primary, v.secondary), (PlusAction.getPlus, PlusAction.notNow));
    expect(PlusView.of(PlusFeatures.peopleSearch, limits: seekerLimits(state: 'OnHold')).primary, PlusAction.fixPayment);
    expect(PlusView.of(PlusFeatures.peopleSearch, limits: seekerLimits(canUpgrade: false)).primary, PlusAction.ok);
  });

  group('viewFor', () {
    test('no option = the base view itself', () {
      final base = PlusView.of(PlusFeatures.travelMode, limits: seekerLimits());
      expect(identical(PlusGate.viewFor(base), base), isTrue);
    });

    test('single drops the second button and keeps the rest', () {
      final base = PlusView.of(PlusFeatures.travelMode, limits: seekerLimits());
      final v = PlusGate.viewFor(base, single: true, art: ListingArt.airplane, title: 'Travel mode', line: 'Browse events in any city with Plus');
      expect(v.secondary, isNull);
      expect(v.primary, PlusAction.getPlus);
      expect((v.art, v.title, v.body), (ListingArt.airplane, 'Travel mode', 'Browse events in any city with Plus'));
    });

    test('held and paused accounts keep both buttons with single', () {
      final held = PlusGate.viewFor(PlusView.of(PlusFeatures.travelMode, limits: seekerLimits(state: 'OnHold')), single: true);
      expect((held.primary, held.secondary), (PlusAction.fixPayment, PlusAction.notNow));
      final paused = PlusGate.viewFor(PlusView.of(PlusFeatures.travelMode, limits: seekerLimits(state: 'OnHold'), paused: true), single: true);
      expect((paused.primary, paused.secondary), (PlusAction.resumeInPlay, PlusAction.notNow));
    });

    test('the people line override (Z30) keeps the feature and its buttons', () {
      final v = PlusGate.viewFor(PlusView.of(PlusFeatures.nearMe, limits: seekerLimits()), line: 'Find people around you with Bakhli Plus.');
      expect(v.feature, PlusFeatures.nearMe);
      expect(v.body, 'Find people around you with Bakhli Plus.');
      expect(v.secondary, PlusAction.notNow);
    });

    test('held + caller line keeps the fix reason and both buttons (X2-01)', () {
      const line = 'Find people around you with Bakhli Plus.';
      final v = PlusGate.viewFor(PlusView.of(PlusFeatures.nearMe, limits: seekerLimits(state: 'OnHold')), line: line, single: true);
      expect(v.body, '$line ${ItemLimitStrings.fixToUse}');
      expect((v.primary, v.secondary), (PlusAction.fixPayment, PlusAction.notNow));
    });

    test('paused + caller line keeps the resume reason and both buttons (X2-01)', () {
      const line = 'Browse events in any city with Plus';
      final v = PlusGate.viewFor(PlusView.of(PlusFeatures.travelMode, limits: seekerLimits(state: 'OnHold'), paused: true), line: line, title: 'Travel mode', single: true);
      expect(v.body, '$line ${ItemLimitStrings.resumeToUse}');
      expect(v.title, 'Travel mode');
      expect((v.primary, v.secondary), (PlusAction.resumeInPlay, PlusAction.notNow));
    });

    test('held join requests keep their own reason body when a line is passed (X2-01)', () {
      final base = PlusView.of(PlusFeatures.joinRequests, limits: seekerLimits(state: 'OnHold'));
      expect(PlusGate.viewFor(base, line: 'Other copy').body, base.body);
    });
  });

  testWidgets('held: PlusGate.show with a caller line shows the line, the reason and Fix payment (X2-01)', (t) async {
    installMe(seekerLimits(state: 'OnHold'));
    const line = 'Find people around you with Bakhli Plus.';
    await pumpAt(t, opener((c) => PlusGate.show(c, PlusFeatures.nearMe, line: line, single: true)));
    await openIt(t);
    expect(find.text('$line ${ItemLimitStrings.fixToUse}'), findsOneWidget);
    expect(find.text(ItemLimitStrings.fixPayment), findsOneWidget);
    expect(find.text(ItemLimitStrings.notNow), findsOneWidget);
  });

  testWidgets('T1: PlusGate.show(single: true) shows one button with the airplane art', (t) async {
    installMe(seekerLimits());
    await pumpAt(t, opener((c) => PlusGate.show(c, PlusFeatures.travelMode, art: ListingArt.airplane, title: 'Travel mode', line: 'Browse events in any city with Plus', single: true)));
    await openIt(t);
    expect(find.byKey(const ValueKey('plus_sheet_travelMode')), findsOneWidget);
    expect(find.text(ItemLimitStrings.getPlus), findsOneWidget);
    expect(find.text(ItemLimitStrings.notNow), findsNothing);
    expect(find.byWidgetPredicate((w) => w is Art3D && w.asset == ListingArt.airplane), findsOneWidget);
    await t.tap(find.text(ItemLimitStrings.getPlus));
    await settle(t);
    expect(actions.calls, ['plans']);
  });

  testWidgets('old callers keep two buttons', (t) async {
    installMe(seekerLimits());
    await pumpAt(t, opener((c) => PlusGate.show(c, PlusFeatures.travelMode)));
    await openIt(t);
    expect(find.text(ItemLimitStrings.getPlus), findsOneWidget);
    expect(find.text(ItemLimitStrings.notNow), findsOneWidget);
  });

  test('Plans & Billing: one Free vs Plus row for people search when the catalog has the key', () {
    const v = PlanValues(freeFeatures: {'SeekerPlans': 4, 'SeekerPeopleSearch': 0}, plusFeatures: {'SeekerPlans': 10, 'SeekerPeopleSearch': 1});
    final rows = const SeekerPlanCopy().compareRows(v);
    final row = rows.singleWhere((r) => r.label == ItemLimitStrings.rowPeopleSearch);
    expect(row.cells.map((c) => c.kind), [PlanCellKind.no, PlanCellKind.yes]);
    expect(rows.last.label, ItemLimitStrings.rowPlusBadge);
    final without = const SeekerPlanCopy().compareRows(PlanValues.fromCatalog([seekerFreePlan(), seekerPlusPlan()]));
    expect(without.where((r) => r.label == ItemLimitStrings.rowPeopleSearch), isEmpty);
  });
}
