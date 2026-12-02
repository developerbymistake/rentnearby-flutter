import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/plan_limits/locked_items_banner.dart';
import 'package:bakhli/features/plan_limits/locked_items_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../plan_limits/plan_limits_kit.dart';

// Section 2 / 3 frames A: the Plans page counts plans only, the Events page events only; Profile keeps both.
void main() {
  tearDown(Get.reset);

  Widget place(ItemKind? kind) => Scaffold(body: Column(children: [LockedItemsBanner(kind: kind)]));
  const banner = ValueKey('locked_items_banner');

  testWidgets('Plans page: "3 plans are locked." with no event part', (t) async {
    installMe(seekerLimits(state: 'Ended', plansLocked: 3, eventsLocked: 1));
    await pumpAt(t, place(ItemKind.plan));
    expect(find.text(ItemLimitStrings.lockedBanner(3, 0)), findsOneWidget);
  });

  testWidgets('Events page: "1 event is locked." with no plan part', (t) async {
    installMe(seekerLimits(state: 'Ended', plansLocked: 3, eventsLocked: 1));
    await pumpAt(t, place(ItemKind.event));
    expect(find.text(ItemLimitStrings.lockedBanner(0, 1)), findsOneWidget);
  });

  testWidgets('hidden on the Events page when only plans are locked', (t) async {
    installMe(seekerLimits(state: 'Ended', plansLocked: 2));
    await pumpAt(t, place(ItemKind.event));
    expect(find.byKey(banner), findsNothing);
  });

  testWidgets('no Plus on sale: over-limit words for the page kind only', (t) async {
    installMe(seekerLimits(state: 'Ended', plansLocked: 2, eventsLocked: 1, canUpgrade: false));
    await pumpAt(t, place(ItemKind.event));
    expect(find.text(ItemLimitStrings.lockedBannerOverLimit(0, 1)), findsOneWidget);
    expect(find.text(ItemLimitStrings.subscribe), findsNothing);
  });

  testWidgets('no kind (Profile): both counts as before', (t) async {
    installMe(seekerLimits(state: 'Ended', plansLocked: 3, eventsLocked: 1));
    await pumpAt(t, place(null));
    expect(find.text(ItemLimitStrings.lockedBanner(3, 1)), findsOneWidget);
  });

  testWidgets('unknown limits: hidden', (t) async {
    installMe(SeekerItemLimits.unknown);
    await pumpAt(t, place(ItemKind.plan));
    expect(find.byKey(banner), findsNothing);
  });

  group('G18: Delete opens the locked sheet of the page kind', () {
    setUp(() => LockedItemsSheet.load = () async => OutingOk(LockedItems.fromJson(sample('locked_items.json'))));
    tearDown(() => LockedItemsSheet.load = () async => const OutingOk(LockedItems()));

    Future<void> openDelete(WidgetTester t, ItemKind? kind) async {
      installMe(seekerLimits(state: 'Ended', plansLocked: 1, eventsLocked: 1));
      await pumpAt(t, place(kind));
      await t.tap(find.text(ItemLimitStrings.delete));
      await settle(t);
    }

    testWidgets('Events page: only locked events', (t) async {
      await openDelete(t, ItemKind.event);
      expect(find.text('Sunset at the boat club'), findsOneWidget);
      expect(find.text('Old plan'), findsNothing);
    });

    testWidgets('Plans page: only locked plans', (t) async {
      await openDelete(t, ItemKind.plan);
      expect(find.text('Old plan'), findsOneWidget);
      expect(find.text('Sunset at the boat club'), findsNothing);
    });

    testWidgets('Profile (no kind): both kinds', (t) async {
      await openDelete(t, null);
      expect(find.text('Old plan'), findsOneWidget);
      expect(find.text('Sunset at the boat club'), findsOneWidget);
    });
  });
}
