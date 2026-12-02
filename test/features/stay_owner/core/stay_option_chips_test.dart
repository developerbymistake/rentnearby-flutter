import 'package:bakhli/config/app_theme.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/stay/setup/stay_option_sets.dart';
import 'package:bakhli/features/stay/setup/stay_option_tiles.dart';
import 'package:bakhli/features/stay/setup/stay_rooms_form.dart';
import 'package:bakhli/features/stay/setup/stay_rules_form.dart';
import 'package:bakhli/features/stay/setup/stay_setup_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/owner_fakes.dart';
import 'stay_setup_fixtures.dart';

Future<void> _pump(WidgetTester t, Widget child) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(360, 1600);
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });
  await t.pumpWidget(MaterialApp(theme: AppTheme.theme, home: Scaffold(body: SingleChildScrollView(child: child))));
  await t.pump();
}

void main() {
  setUpAll(() => initTestStorage('stay_option_chips_test'));
  tearDown(resetOwnerTestState);

  testWidgets('option grid shows icon-free chips, selects, and keeps labels', (t) async {
    final handle = t.ensureSemantics();
    var selected = -1;
    late StateSetter set;
    await _pump(
      t,
      StatefulBuilder(builder: (context, s) {
        set = s;
        return OptionTileGrid(
          tone: ListingTone.forest,
          items: StayOptionTiles.cancellation,
          isSelected: (i) => i == selected,
          onTap: (i) => set(() => selected = i),
        );
      }),
    );
    expect(find.byType(Art3D), findsNothing);
    expect(find.byType(Wrap), findsOneWidget);
    for (final o in StayOptionSets.cancellation) {
      expect(find.text(o.label), findsOneWidget);
      expect(t.getSize(find.ancestor(of: find.text(o.label), matching: find.byType(AnimatedContainer)).first).height, greaterThanOrEqualTo(44));
    }
    await t.tap(find.text('Moderate'));
    await t.pump();
    expect(selected, 1);
    expect(t.getSemantics(find.bySemanticsLabel('Moderate')), isSemantics(label: 'Moderate', isSelected: true, isButton: true));
    expect(t.getSemantics(find.bySemanticsLabel('Flexible')), isSemantics(label: 'Flexible', isSelected: false));
    handle.dispose();
  });

  testWidgets('option grid shows the error text', (t) async {
    await _pump(
      t,
      OptionTileGrid(tone: ListingTone.forest, items: const [OptionTileItem(label: 'Yes'), OptionTileItem(label: 'No')], isSelected: (_) => false, onTap: (_) {}, columns: 2, errorText: 'Please select'),
    );
    expect(find.text('Yes'), findsOneWidget);
    expect(find.text('No'), findsOneWidget);
    expect(find.text('Please select'), findsOneWidget);
    expect(find.byType(Art3D), findsNothing);
  });

  testWidgets('rules form: house rules and cancellation have no option icons', (t) async {
    final c = StayRulesFormController();
    addTearDown(c.dispose);
    await _pump(t, StayRulesForm(controller: c, tone: ListingTone.forest));
    for (final r in ['Pets allowed', 'Smoking allowed', 'Alcohol allowed', 'Unmarried couples allowed', 'ID proof required']) {
      expect(find.descendant(of: find.ancestor(of: find.text(r), matching: find.byType(ToggleRow)), matching: find.byType(Art3D)), findsNothing);
    }
    expect(find.descendant(of: find.byType(OptionTileGrid), matching: find.byType(Art3D)), findsNothing);
    expect(find.descendant(of: find.byType(PillPickerField), matching: find.byType(Art3D)), findsNothing);
    expect(c.validate(), isNotNull);
    await t.ensureVisible(find.text('Moderate'));
    await t.tap(find.text('Moderate'));
    await t.pump();
    expect(c.cancellation, 'Moderate');
    expect(c.validate(), isNull);
    await t.tap(find.text('Pets allowed'));
    await t.pump();
    expect(c.pets, isTrue);
  });

  testWidgets('rooms form: room type picker has no icon', (t) async {
    final c = StayRoomsFormController(onboarding: true, ctrl: StaySetupController(repo: FakeStayRepo(null)))
      ..seed(null)
      ..openForm();
    addTearDown(c.dispose);
    await _pump(t, StayRoomsForm(controller: c, tone: ListingTone.forest));
    expect(find.descendant(of: find.byType(PillPickerField), matching: find.byType(Art3D)), findsNothing);
  });
}
