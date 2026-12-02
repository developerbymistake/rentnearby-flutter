import 'package:bakhli/features/outings/create/outing_created_dialog.dart';
import 'package:bakhli/features/outings/create/steps/when_step.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/keyboard_probe.dart';
import '../../../support/real_phone.dart';
import 'create_frames.dart';
import 'create_test_kit.dart';

// One golden per frame of APP-1 at 360x800 and 320x568, named after the frame id (`create_plan_mock.html`); text steps
// also with the keyboard open. Rendered by the shell with --update-goldens, then compared with the mock at 0.8.
const _sizes = [Size(360, 800), Size(320, 568)];
const _root = ValueKey('real_phone_root');

String _file(String id, Size s, {bool keyboard = false}) => 'goldens/frame_${id}_${sizeLabel(s)}${keyboard ? '_kb' : ''}.png';

Future<void> _shot(WidgetTester tester, String id, Size s, {bool keyboard = false}) async {
  await settlePhone(tester);
  await expectLater(find.byKey(_root), matchesGoldenFile(_file(id, s, keyboard: keyboard)));
}

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  for (final f in createFrames) {
    for (final s in _sizes) {
      testWidgets('golden frame ${f.id} ${sizeLabel(s)}', (tester) async {
        await pumpAtSize(tester, f.screen(), s);
        await tester.pump(const Duration(milliseconds: 50));
        await _shot(tester, f.id, s);
        final field = frameFields[f.id];
        if (f.text && field != null) {
          await tester.showKeyboard(find.byKey(field));
          await setKeyboardInset(tester, probeInset);
          await _shot(tester, f.id, s, keyboard: true);
          await setKeyboardInset(tester, 0);
        }
      });
    }
  }

  for (final s in _sizes) {
    testWidgets('golden frame 3b ${sizeLabel(s)}', (tester) async {
      await pumpAtSize(tester, WhenStep.calendarPage(start: DateTime(2026, 12, 6), end: DateTime(2026, 12, 8), now: DateTime(2026, 12, 2)), s);
      await _shot(tester, '3b', s);
    });

    testWidgets('golden frame R3 ${sizeLabel(s)}', (tester) async {
      await pumpAtSize(tester, WhenStep.calendarPage(start: DateTime(2026, 12, 6), end: DateTime(2026, 12, 14), now: DateTime(2026, 12, 2)), s);
      await _shot(tester, 'R3', s);
    });

    testWidgets('golden frame R1 ${sizeLabel(s)}', (tester) async {
      await pumpAtSize(tester, frame('4').screen(), s);
      await tester.tap(find.byKey(WhenStep.monthsKey));
      await tester.pumpAndSettle();
      await _shot(tester, 'R1', s);
    });

    for (final (id, base, kind) in const [('9', '8', OutingKind.plan), ('E9', 'E8', OutingKind.event)]) {
      testWidgets('golden frame $id ${sizeLabel(s)}', (tester) async {
        await pumpAtSize(tester, frame(base).screen(), s);
        final ctx = tester.element(find.byKey(const ValueKey('flow_cta_next')));
        OutingCreatedDialog.show(ctx, kind).ignore();
        await tester.pumpAndSettle();
        await _shot(tester, id, s);
      });
    }
  }
}
