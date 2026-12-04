import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/models/outing_places.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/places/outing_remove_place_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/real_phone.dart';

void main() {
  const place = OutingPlace(spotId: 's1', name: 'Naini Lake', category: 'Lake', day: 1);

  Future<List<bool>> open(WidgetTester t, {Size size = const Size(360, 800), double scale = 1}) async {
    final answers = <bool>[];
    late BuildContext ctx;
    await pumpPhone(
      t,
      Scaffold(body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox.expand();
      })),
      size: size,
      textScale: scale,
    );
    OutingRemovePlaceSheet.show(ctx, place: place, dayLabel: 'Day 1').then(answers.add);
    await t.pumpAndSettle();
    return answers;
  }

  testWidgets('title, day, place box; Cancel answers false', (t) async {
    final answers = await open(t);
    expect(find.text('${OutingStrings.remove} Naini Lake?'), findsOneWidget);
    expect(find.text('Day 1'), findsOneWidget);
    expect(find.text('Naini Lake'), findsOneWidget);
    expect(find.text('Lake'), findsOneWidget);
    await t.tap(find.widgetWithText(WhitePillButton, OutingStrings.cancel));
    await t.pumpAndSettle();
    expect(answers, [false]);
  });

  testWidgets('Remove answers true', (t) async {
    final answers = await open(t);
    await t.tap(find.byKey(OutingRemovePlaceSheet.confirmKey));
    await t.pumpAndSettle();
    expect(answers, [true]);
  });

  testWidgets('fits at 320 with large text', (t) async {
    await open(t, size: const Size(320, 568), scale: 1.3);
    expect(t.takeException(), isNull);
  });
}
