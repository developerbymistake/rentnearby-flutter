import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/owner_core/plan/gate_keys.dart';
import 'package:bakhli/features/owner_core/plan/plan_gate.dart';
import 'package:bakhli/features/owner_core/plan/soft_lock.dart';
import 'package:bakhli/features/owner_core/ui/owner_ui.dart';
import 'package:bakhli/widgets/notification_off_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/owner_fakes.dart';

Future<void> _pump(WidgetTester t, Widget child) => t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: child))));

void main() {
  tearDown(() => PlanGate.debugPlan = null);

  testWidgets('owner button taps once, gives press feedback, and is dead without onTap', (t) async {
    var taps = 0;
    await _pump(t, OwnerButton(label: 'Accept', onTap: () => taps++));
    expect(find.descendant(of: find.byType(OwnerButton), matching: find.byType(PressScale)), findsOneWidget);
    await t.tap(find.text('Accept'));
    await t.pumpAndSettle();
    expect(taps, 1);

    await _pump(t, OwnerButton(label: 'Accept', onTap: () => taps++, busy: true));
    await t.tap(find.text('Accept'));
    await t.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('owner button keeps a caller size', (t) async {
    await _pump(t, OwnerButton(label: 'Call', full: true, fontSize: 12.5, minHeight: 42, onTap: () {}));
    expect(t.widget<Text>(find.text('Call')).style!.fontSize, Ink3D.text(12.5, FontWeight.w700, Colors.black).fontSize);
  });

  testWidgets('gold see plus row puts a full width button under the text', (t) async {
    PlanGate.debugPlan = OwnerPlans.free;
    var opened = 0;
    await _pump(t, SizedBox(width: 320, child: SoftLock.row(text: '3 more trips are hidden on the Free plan', taxi: true, gold: true, onTap: () => opened++)));
    final button = find.byType(OwnerButton);
    expect(t.widget<OwnerButton>(button).kind, OwnerButtonKind.gold);
    expect(t.getTopLeft(button).dy, greaterThanOrEqualTo(t.getBottomLeft(find.text('3 more trips are hidden on the Free plan')).dy));
    await t.tap(find.byKey(GateKeys.seePlus));
    await t.pumpAndSettle();
    expect(opened, 1);
  });

  testWidgets('owner notification banner opens settings from a full width blue button', (t) async {
    var opened = 0;
    await _pump(t, SizedBox(width: 320, child: NotificationOffBanner(owner: true, isDenied: () async => true, openSettings: () async => opened++)));
    await t.pumpAndSettle();
    expect(find.text(NotificationOffBanner.title), findsOneWidget);
    expect(t.widget<OwnerButton>(find.byType(OwnerButton)).full, isTrue);
    await t.tap(find.text(NotificationOffBanner.action));
    await t.pumpAndSettle();
    expect(opened, 1);
    expect(t.takeException(), isNull);
  });
}
