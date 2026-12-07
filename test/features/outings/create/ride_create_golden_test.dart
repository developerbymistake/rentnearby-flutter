import 'package:bakhli/features/outings/create/outing_created_dialog.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/rides/create/ride_meet_step.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/keyboard_probe.dart';
import '../../../support/real_phone.dart';
import '../../rides/create/ride_test_kit.dart';
import 'create_test_kit.dart';

// One golden per ride create frame of `ride_future_mock.html` at 360x800 and 320x568 (file = mock frame id), plus the meet
// step with the keyboard open; rendered with --update-goldens and LOOKED at against the mock images.
const _sizes = [Size(360, 800), Size(320, 568)];
const _root = ValueKey('real_phone_root');

String _file(String id, Size s, {bool keyboard = false}) => 'goldens/ride_${id}_${sizeLabel(s)}${keyboard ? '_kb' : ''}.png';

Future<void> _shot(WidgetTester tester, String id, Size s, {bool keyboard = false}) async {
  await settlePhone(tester);
  await expectLater(find.byKey(_root), matchesGoldenFile(_file(id, s, keyboard: keyboard)));
}

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
    installRideFakeMap();
  });
  tearDown(() {
    removeRideFakeMap();
    Get.reset();
  });

  for (final f in rideFrames) {
    for (final s in _sizes) {
      testWidgets('golden ride frame ${f.id} ${sizeLabel(s)}', (tester) async {
        await pumpAtSize(tester, f.screen(), s);
        await tester.pump(const Duration(milliseconds: 50));
        await _shot(tester, f.id, s);
        if (f.id == 'meet_b') {
          await tester.showKeyboard(find.descendant(of: find.byKey(RideMeetStep.landmarkKey), matching: find.byType(TextField)));
          await setKeyboardInset(tester, probeInset);
          await _shot(tester, f.id, s, keyboard: true);
          await setKeyboardInset(tester, 0);
        }
      });
    }
  }

  for (final s in _sizes) {
    testWidgets('golden ride frame 9 ${sizeLabel(s)}', (tester) async {
      await pumpAtSize(tester, rideFrame('8').screen(), s);
      final ctx = tester.element(find.byKey(const ValueKey('flow_cta_next')));
      OutingCreatedDialog.show(ctx, OutingKind.ride).ignore();
      await tester.pumpAndSettle();
      await _shot(tester, '9', s);
    });
  }
}
