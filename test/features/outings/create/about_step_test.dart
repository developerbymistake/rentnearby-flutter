import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/create/steps/about_step.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/keyboard_probe.dart';
import 'create_frames.dart';
import 'create_test_kit.dart';

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  testWidgets('frame 8: the About is pre-written; the write lines sit in the dock above the CTA (rule 4)', (tester) async {
    await pumpAtSize(tester, frame('8').screen(), const Size(360, 800));
    final field = tester.widget<TextField>(find.descendant(of: find.byKey(AboutStep.fieldKey), matching: find.byType(TextField), matchRoot: true));
    expect(field.controller!.text, startsWith('Going to Nainital, Dec 6 – Dec 8. 6 seats for friends.'));
    expect(find.text(OutingStrings.whatToWrite), findsOneWidget);
    expect(find.text(OutingStrings.tapToAdd(OutingKind.plan)), findsOneWidget);
    final chips = find.byKey(AboutFooter.chipsKey);
    expect(find.ancestor(of: chips, matching: find.byType(KeyboardDock)), findsOneWidget);
    expect(tester.getRect(chips).bottom, lessThanOrEqualTo(tester.getRect(find.byKey(FlowCta.nextKey)).top));
  });

  testWidgets('a write line goes in once and its chip leaves the row', (tester) async {
    await pumpAtSize(tester, frame('8').screen(), const Size(360, 800));
    final chip = find.byKey(AboutFooter.chipKey(2));
    await tester.ensureVisible(chip);
    await tester.pump();
    expect(tester.getRect(chip).right, lessThanOrEqualTo(360), reason: 'the chip is scrolled into view before the tap');
    await tester.tap(chip);
    await tester.pump();
    final field = tester.widget<TextField>(find.descendant(of: find.byKey(AboutStep.fieldKey), matching: find.byType(TextField), matchRoot: true));
    expect('${OutingStrings.writeChips[2]}: '.allMatches(field.controller!.text).length, 1, reason: 'inserted once');
    expect(find.byKey(AboutFooter.chipKey(2)), findsNothing);
    expect(find.byKey(AboutFooter.chipKey(0)), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('with the keyboard open on a phone the chips stay pinned above the CTA and the caret stays visible', (tester) async {
    await pumpAtSize(tester, frame('8').screen(), const Size(411, 891));
    await probeCreateKeyboard(tester, find.byKey(AboutStep.fieldKey));
    await tester.showKeyboard(find.byKey(AboutStep.fieldKey));
    final chips = find.byKey(AboutFooter.chipsKey);
    await animateKeyboardInset(tester, to: probeInset, onFrame: (kb) {
      expect(chips, findsOneWidget, reason: 'chips stay at inset $kb');
      expect(tester.getRect(chips).bottom, lessThanOrEqualTo(891 - kb + 0.5), reason: 'chips above the keyboard at inset $kb');
    });
    await animateKeyboardInset(tester, from: probeInset, to: 0);
  });

  for (final (size, scale) in createProbeSizes) {
    testWidgets('About keyboard probe at ${sizeLabel(size)} @$scale: header and step bar stay, caret above the CTA', (tester) async {
      await pumpAtSize(tester, frame('8').screen(), size, textScale: scale);
      await tester.pump(const Duration(milliseconds: 50));
      await probeCreateKeyboard(tester, find.byKey(AboutStep.fieldKey));
    });
  }

  testWidgets('the About counts to 500: more is cut, the CTA stays on', (tester) async {
    await pumpAtSize(tester, frame('8').screen(), const Size(360, 800));
    await tester.enterText(find.byKey(AboutStep.fieldKey), 'x' * 600);
    await tester.pump();
    final field = tester.widget<TextField>(find.descendant(of: find.byKey(AboutStep.fieldKey), matching: find.byType(TextField), matchRoot: true));
    expect(field.controller!.text.length, 500);
    expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isTrue);
    await tester.pump(const Duration(milliseconds: 600));
  });
}
