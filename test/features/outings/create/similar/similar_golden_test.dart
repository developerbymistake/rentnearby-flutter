import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../../support/five_sizes.dart';
import '../../../../support/real_phone.dart';
import '../create_frames.dart';
import '../create_test_kit.dart';
import 'similar_test_kit.dart';

// Frames 4a, 4b, E4a of create_plan_mock.html at 360x800 and 320x568; rendered by the shell with --update-goldens and
// compared with the mock at 0.8. 4d = 4a after a card page and Back (must equal 4a).
const _sizes = [Size(360, 800), Size(320, 568)];
const _root = ValueKey('real_phone_root');

Future<void> _shot(WidgetTester tester, String id, Size s) async {
  await settlePhone(tester);
  await expectLater(find.byKey(_root), matchesGoldenFile('goldens/frame_${id}_${sizeLabel(s)}.png'));
}

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  final cases = <(String, CreateFrame, List<Map<String, dynamic>>)>[
    ('4a', simPlanExact, mockPlans),
    ('4b', simPlanRough, [mockPlans.first]),
    ('E4a', simEvent, mockEvents),
  ];

  for (final s in _sizes) {
    for (final (id, f, items) in cases) {
      testWidgets('golden frame $id ${sizeLabel(s)}', (tester) async {
        await pumpSimilar(tester, f, answer: (_) => simPage(items), size: s);
        await tester.tap(find.byKey(FlowCta.nextKey));
        await tester.pumpAndSettle();
        await _shot(tester, id, s);
      });
    }

    testWidgets('golden frame 4d ${sizeLabel(s)} (back from a plan page = frame 4a)', (tester) async {
      await pumpSimilar(tester, simPlanExact, answer: (_) => simPage(mockPlans), size: s);
      await tester.tap(find.byKey(FlowCta.nextKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nainital weekend'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await _shot(tester, '4a', s);
    });
  }
}
