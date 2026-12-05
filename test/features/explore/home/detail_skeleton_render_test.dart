import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_details.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/real_phone.dart';

void main() {
  for (final (size, scale) in const [(Size(392, 800), 1.0), (Size(320, 640), 1.3), (Size(411, 860), 1.0)]) {
    testWidgets('stay and taxi detail skeletons fit $size at $scale', (t) async {
      for (final taxi in const [false, true]) {
        await pumpPhone(t, Scaffold(backgroundColor: DesignColors.scaffold, body: DetailSkeleton(heroHeight: 252, taxi: taxi)), size: size, textScale: scale);
        await t.pump(const Duration(milliseconds: 100));
        expect(t.takeException(), isNull);
        expect(find.byType(DetailEdge), taxi ? findsNothing : findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
      }
    });
  }
}
