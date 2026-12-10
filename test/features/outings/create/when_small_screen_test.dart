import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import 'create_frames.dart';
import 'create_test_kit.dart';

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  testWidgets('360x640: the people slider under Continue is reachable by scrolling', (tester) async {
    await pumpAtSize(tester, frame('5').screen(), const Size(360, 640));
    await tester.ensureVisible(find.byType(GlossyCountSlider));
    await tester.pumpAndSettle();
    expect(find.byType(Slider).hitTestable(), findsOneWidget);
  });
}
