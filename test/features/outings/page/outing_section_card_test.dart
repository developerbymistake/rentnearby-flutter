import 'package:bakhli/features/outings/page/sections/outing_section_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const action = ValueKey('action');

  for (final title in ['Places', 'A very long section title that needs two lines on a phone']) {
    testWidgets('the action sits at the right edge, title "$title"', (t) async {
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 360,
              child: OutingSectionCard(
                title: title,
                action: const SizedBox(key: action, width: 60, height: 30),
                padding: EdgeInsets.zero,
                child: const SizedBox(height: 10),
              ),
            ),
          ),
        ),
      ));
      expect(t.takeException(), isNull);
      expect(t.getRect(find.byKey(action)).right, closeTo(360, 0.5));
    });
  }

  testWidgets('the title badge stays next to the title', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: OutingSectionCard(title: 'Stay', titleTrailing: SizedBox(key: ValueKey('badge'), width: 20, height: 10), child: SizedBox(height: 10)),
      ),
    ));
    expect(t.getRect(find.byKey(const ValueKey('badge'))).left, closeTo(t.getRect(find.text('Stay')).right, 0.5));
  });
}
