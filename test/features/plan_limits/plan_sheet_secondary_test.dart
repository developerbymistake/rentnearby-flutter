import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/plan_limits/item_limit_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/real_phone.dart';

void main() {
  useBuddyRenderScale();
  tearDown(Get.reset);

  testWidgets(
    'PlanSheet second option is a real button as wide and as high as the primary, stacked below, and taps',
    (t) async {
      var second = 0;
      var first = 0;
      await pumpPhone(
        t,
        Scaffold(
          body: PlanSheet(
            art: ListingArt.camera,
            title: 'Title',
            body: 'Body line',
            primaryLabel: 'Go',
            onPrimary: () => first++,
            secondaryLabel: 'Not now',
            onSecondary: () => second++,
          ),
        ),
      );
      await settlePhone(t);
      final a = t.getRect(find.byKey(const ValueKey('plan_sheet_primary')));
      final b = t.getRect(find.byKey(const ValueKey('plan_sheet_secondary')));
      expect(find.byType(WhitePillButton), findsOneWidget);
      expect(b.width, closeTo(a.width, 0.01));
      expect(b.height, closeTo(a.height, 0.01));
      expect(b.top, greaterThan(a.bottom));
      await t.tap(find.byKey(const ValueKey('plan_sheet_secondary')));
      await t.tap(find.byKey(const ValueKey('plan_sheet_primary')));
      expect((first, second), (1, 1));
    },
  );

  testWidgets('PlanSheet without a second option draws no second button', (
    t,
  ) async {
    await pumpPhone(
      t,
      Scaffold(
        body: PlanSheet(
          art: ListingArt.camera,
          title: 'T',
          body: 'B',
          primaryLabel: 'Go',
          onPrimary: () {},
        ),
      ),
    );
    await settlePhone(t);
    expect(find.byKey(const ValueKey('plan_sheet_secondary')), findsNothing);
  });
}
