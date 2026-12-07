import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/edit/outing_edit_screen.dart';
import 'package:bakhli/features/outings/list/outing_format.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/rides/page/ride_page_strings.dart';
import 'package:bakhli/features/rides/ride_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/real_phone.dart';
import '../../outings/page/outing_page_test_kit.dart';
import 'ride_page_kit.dart';

late FakeOutingTransport t;

void main() {
  setUp(() {
    t = FakeOutingTransport();
    OutingRepository.instance = repoWith(t);
    stubSeams([]);
    t.when('GET', OutingPaths.trip(tripId), (_) => envelope(ridePage()));
  });
  tearDown(Get.reset);

  Future<void> pump(WidgetTester tester, {Size size = phoneSize, double scale = 1.0}) async {
    await pumpPhone(tester, OutingEditScreen(tripId: tripId, repository: OutingRepository.instance), size: size, textScale: scale, toastHost: true);
    await tester.pump();
  }

  testWidgets('ride edit: name, about, start time, riders editable; meeting point, destination, who, type locked', (tester) async {
    await pump(tester);
    expect(find.text(OutingStrings.editItem(OutingKind.ride)), findsOneWidget);
    for (final k in [OutingEditScreen.nameKey, OutingEditScreen.aboutKey, OutingEditScreen.datesKey, OutingEditScreen.seatsKey, OutingEditScreen.meetKey, OutingEditScreen.cityKey, OutingEditScreen.whoKey, OutingEditScreen.typeKey]) {
      expect(find.byKey(k), findsOneWidget);
    }
    expect(find.byKey(OutingEditScreen.placeKey), findsNothing);
    expect(find.text(RideStrings.meetTitle), findsOneWidget);
    expect(find.text('Tallital Boat Club'), findsOneWidget);
    expect(find.text(RideStrings.destinationTitle), findsOneWidget);
    expect(find.text('Mukteshwar'), findsOneWidget);
    expect(find.text(OutingFormat.when(OutingAt(DateTime.parse(rideAt)))), findsOneWidget, reason: 'one date and a start time, never a range');
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(4));
  });

  testWidgets('the meeting point row only says it cannot change', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(OutingEditScreen.meetKey));
    await tester.pumpAndSettle();
    expect(find.text(RidePageStrings.meetLocked), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  });

  testWidgets('the date row opens the date picker (as an event), not the range dates screen', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(OutingEditScreen.datesKey));
    await tester.pumpAndSettle();
    expect(find.text(OutingStrings.date), findsWidgets);
  });

  for (final size in const [Size(320, 568), Size(411, 891)]) {
    testWidgets('no overflow ${size.width.toInt()} at text 1.3', (tester) async {
      await pump(tester, size: size, scale: 1.3);
      expect(tester.takeException(), isNull);
    });
  }
}
