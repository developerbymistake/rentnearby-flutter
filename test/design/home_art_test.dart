import 'package:bakhli/design/design.dart';
import 'package:bakhli/widgets/empty_section_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(DS.debugReset);

  testWidgets('every mountain palette paints and fills its box', (t) async {
    for (var i = 0; i < MountainPalette.all.length; i++) {
      await t.pumpWidget(MaterialApp(home: Center(child: SizedBox(width: 168, height: 224, child: MountainScene(palette: MountainPalette.at(i))))));
      expect(t.takeException(), isNull);
      expect(t.getSize(find.byType(MountainScene)), const Size(168, 224));
    }
  });

  testWidgets('a bright person fill shows the initial, no image', (t) async {
    await t.pumpWidget(const MaterialApp(home: SizedBox(width: 120, height: 170, child: BrightPersonFill(seed: 'u1', initial: 'A'))));
    expect(find.text('A'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('the empty section line is only the text', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: EmptySectionLine('No upcoming plans yet.'))));
    expect(find.text('No upcoming plans yet.'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byType(GradientPillButton), findsNothing);
  });

  test('the approved shadows', () {
    expect(ApprovedShadows.coloured(const Color(0xFF34A86A)).single.offset, const Offset(1.1, 4));
    expect(ApprovedShadows.white.single.color, const Color(0x2E3A5160));
    expect(BrightCard.at(4), BrightCard.at(0));
  });
}
