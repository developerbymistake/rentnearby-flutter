import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/create/steps/about_step.dart';
import 'package:bakhli/features/outings/create/steps/name_step.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import 'create_frames.dart';
import 'create_test_kit.dart';

Finder _starred(String label) => find.byWidgetPredicate((w) => w is FieldLabel && w.text == label && w.requiredMark);

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  String textOf(WidgetTester tester, Key key) =>
      tester.widget<TextField>(find.descendant(of: find.byKey(key), matching: find.byType(TextField), matchRoot: true)).controller!.text;

  bool createOn(WidgetTester tester) => tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled;

  testWidgets('last step: name and About are filled and starred, no write chips', (tester) async {
    await pumpAtSize(tester, frame('8').screen(), const Size(360, 800));
    expect(textOf(tester, NameStep.fieldKey), 'Nainital trip');
    expect(textOf(tester, AboutStep.fieldKey), startsWith('Going to Nainital, Dec 6 – Dec 8. 6 seats for friends.'));
    expect(_starred('Plan name'), findsOneWidget);
    expect(_starred('About your trip'), findsOneWidget);
    expect(find.text(OutingStrings.whatToWrite), findsNothing);
    expect(find.byType(ChoicePill), findsNothing);
    expect(createOn(tester), isTrue);
  });

  testWidgets('Create is off with an empty name or an empty About', (tester) async {
    await pumpAtSize(tester, frame('8').screen(), const Size(360, 800));
    await tester.enterText(find.byKey(AboutStep.fieldKey), '  ');
    await tester.pump();
    expect(createOn(tester), isFalse);
    await tester.enterText(find.byKey(AboutStep.fieldKey), 'Lake days');
    await tester.pump();
    expect(createOn(tester), isTrue);
    await tester.enterText(find.byKey(NameStep.fieldKey), '');
    await tester.pump();
    expect(createOn(tester), isFalse);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('event: the About follows the name until it is edited', (tester) async {
    final f = CreateFrame('E8x', OutingKind.event, draft: (d) => frame('E8').draft!(d).copyWith(title: ''));
    await pumpAtSize(tester, f.screen(), const Size(360, 800));
    expect(_starred('Name your event'), findsOneWidget);
    expect(textOf(tester, AboutStep.fieldKey), isEmpty);
    expect(createOn(tester), isFalse);
    await tester.enterText(find.byKey(NameStep.fieldKey), 'Lake clean-up');
    await tester.pump(const Duration(milliseconds: 600));
    expect(textOf(tester, AboutStep.fieldKey), startsWith('Lake clean-up on Dec 7'));
    expect(createOn(tester), isTrue);
    await tester.enterText(find.byKey(AboutStep.fieldKey), 'My words');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.enterText(find.byKey(NameStep.fieldKey), 'Park walk');
    await tester.pump(const Duration(milliseconds: 600));
    expect(textOf(tester, AboutStep.fieldKey), 'My words');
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
