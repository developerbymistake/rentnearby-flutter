import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/owner_core/plan/plan_gate.dart';
import 'package:bakhli/features/stay_owner/quotation/widgets/quote_calm_limit_sheet.dart';
import 'package:bakhli/features/stay_owner/quotation/widgets/quote_plain_rows.dart';
import 'package:bakhli/features/stay_owner/quotation/widgets/quote_usage_line.dart';
import 'package:bakhli/models/my_plan_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

// Owner issue 2026-11-29: the quotation screens carry no decorative 3D art.
void main() {
  setUp(DS.applyApproved);
  tearDown(() {
    DS.debugReset();
    PlanGate.debugPlan = null;
    Get.reset();
  });

  Future<void> pump(WidgetTester t, Widget child) =>
      t.pumpWidget(GetMaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))));

  testWidgets('plain rows: title, sub and tap, no art tile', (t) async {
    var taps = 0;
    await pump(t, QuotePlainRowsCard(rows: [QuotePlainRow(title: 'Asha', sub: '12 Dec · 2 guests', onTap: () => taps++)]));
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('12 Dec · 2 guests'), findsOneWidget);
    expect(find.byType(Art3D), findsNothing);
    await t.tap(find.text('Asha'));
    expect(taps, 1);
  });

  testWidgets('message card has no art', (t) async {
    await pump(t, const QuoteMessageCard(title: 'No quotations yet', message: 'Make one'));
    expect(find.text('No quotations yet'), findsOneWidget);
    expect(find.byType(Art3D), findsNothing);
  });

  testWidgets('usage hero and calm limit sheet have no art', (t) async {
    PlanGate.debugPlan = const MyPlanModel(paymentEnabled: true, limits: PlanLimitsModel(quotationsPerMonth: 2, quotationsUsed: 1));
    await pump(t, QuoteUsageHero(view: QuoteUsageSource.view()));
    expect(find.byType(Art3D), findsNothing);
    await pump(t, const QuoteCalmLimitSheet(limit: 2));
    expect(find.byType(Art3D), findsNothing);
  });
}
