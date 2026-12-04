import 'package:bakhli/design/design.dart';
import 'package:bakhli/widgets/onboarding_closed_dialog.dart';
import 'package:bakhli/widgets/photo_permission_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _host(WidgetTester t, void Function(BuildContext context) open) async {
  await t.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(builder: (c) => Center(child: TextButton(onPressed: () => open(c), child: const Text('open')))),
    ),
  ));
  await t.tap(find.text('open'));
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('photo permission: Open Settings answers true, Cancel answers false', (t) async {
    final answers = <bool?>[];
    Future<void> ask(BuildContext c) async => answers.add(await showPhotoPermissionDialog(
          c,
          title: 'Camera Permission Required',
          body: 'Please enable Camera access in your device Settings to add photos.',
          cancelLabel: 'Cancel',
          confirmLabel: 'Open Settings',
        ));

    await _host(t, ask);
    expect(t.widget<Dialog3D>(find.byType(Dialog3D)).artInside, isTrue);
    await t.tap(find.text('Open Settings'));
    await _settle(t);
    await t.tap(find.text('open'));
    await _settle(t);
    await t.tap(find.text('Cancel'));
    await _settle(t);

    expect(answers, [true, false]);
    expect(find.byType(Dialog3D), findsNothing);
  });

  testWidgets('area closed: only OK without a role change', (t) async {
    await _host(t, (c) => OnboardingClosedDialog.show(c));
    expect(find.text('Not open here yet'), findsOneWidget);
    expect(find.text('Change role'), findsNothing);
    await t.tap(find.text('OK'));
    await _settle(t);
    expect(find.byType(Dialog3D), findsNothing);
  });

  testWidgets('area closed: Change role sits under OK, closes and calls back', (t) async {
    var changed = 0;
    await _host(t, (c) => OnboardingClosedDialog.show(c, onChangeRole: () => changed++));
    expect(t.getCenter(find.text('Change role')).dy, greaterThan(t.getCenter(find.text('OK')).dy));
    await t.tap(find.text('Change role'));
    await _settle(t);
    expect(changed, 1);
    expect(find.byType(Dialog3D), findsNothing);
  });
}
