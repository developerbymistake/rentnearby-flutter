import 'package:bakhli/features/outings/controllers/outing_places_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/places/outing_days_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/real_phone.dart';
import '../page/outing_page_test_kit.dart';

late FakeOutingTransport t;
final log = <String>[];
final _puts = <Map<String, dynamic>>[];

Widget _board(OutingWhen when) => OutingDaysBoard(tripId: tripId, when: when);

void main() {
  setUp(() {
    log.clear();
    _puts.clear();
    t = FakeOutingTransport();
    OutingRepository.instance = repoWith(t);
    stubSeams(log);
    t.when('GET', OutingPaths.places(tripId), (_) => envelope({
          'version': 1,
          'items': [
            {'spotId': 'naini', 'name': 'Naini Lake', 'category': 'Lake'},
            {'spotId': 'snow', 'name': 'Snow View Point', 'category': 'Viewpoint'},
          ],
        }));
    t.when('PUT', OutingPaths.places(tripId), (c) {
      _puts.add(c.body!);
      return envelope({'version': 1 + _puts.length, 'items': c.body!['places']});
    });
  });
  tearDown(Get.reset);

  test('days are 1..6 and never more than the exact trip has', () {
    expect(OutingDaysBoard.maxDaysFor(OutingExact(start: DateTime(2030, 12, 6), end: DateTime(2030, 12, 8))), 3);
    expect(OutingDaysBoard.maxDaysFor(OutingExact(start: DateTime(2030, 12, 6), end: DateTime(2030, 12, 6))), 1);
    expect(OutingDaysBoard.maxDaysFor(const OutingRough(months: 2)), 6);
  });

  testWidgets('D2 rough dates: the note, Day 1 chip and + Add day', (tester) async {
    await pumpPhone(tester, _board(const OutingRough(months: 2)));
    await tester.pump();
    expect(find.byKey(OutingDaysBoard.roughNoteKey), findsOneWidget);
    expect(find.text(OutingStrings.roughDaysNote), findsOneWidget);
    expect(find.byKey(OutingDaysBoard.chipKey(1)), findsOneWidget);
    expect(find.byKey(OutingDaysBoard.addDayKey), findsOneWidget);
    expect(find.text('Naini Lake'), findsOneWidget);
  });

  testWidgets('exact 3-day trip: a chip for every date, no note, no + Add day', (tester) async {
    await pumpPhone(tester, _board(OutingExact(start: DateTime(2030, 12, 6), end: DateTime(2030, 12, 8))));
    await tester.pump();
    expect(find.byKey(OutingDaysBoard.roughNoteKey), findsNothing);
    for (final label in ['Dec 6', 'Dec 7', 'Dec 8']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byKey(OutingDaysBoard.addDayKey), findsNothing);
  });

  testWidgets('exact dates: Move to and the remove sheet use the date', (tester) async {
    await pumpPhone(tester, _board(OutingExact(start: DateTime(2030, 12, 31), end: DateTime(2031, 1, 1))));
    await tester.pump();
    await tester.tap(find.byKey(OutingDaysBoard.menuKey('snow')));
    await tester.pumpAndSettle();
    expect(find.text(OutingStrings.moveTo('Jan 1')), findsOneWidget);
    await tester.tap(find.text(OutingStrings.remove));
    await tester.pumpAndSettle();
    expect(find.text('Dec 31'), findsNWidgets(2));
  });

  testWidgets('dates shortened: a place past the last date shows on the first date, nothing is lost', (tester) async {
    t.when('GET', OutingPaths.places(tripId), (_) => envelope({
          'version': 1,
          'items': [
            {'spotId': 'naini', 'name': 'Naini Lake', 'category': 'Lake', 'day': 2},
            {'spotId': 'snow', 'name': 'Snow View Point', 'category': 'Viewpoint', 'day': 5},
          ],
        }));
    await pumpPhone(tester, _board(OutingExact(start: DateTime(2030, 12, 6), end: DateTime(2030, 12, 7))));
    await tester.pump();
    expect(find.text('Snow View Point'), findsOneWidget);
    await tester.tap(find.byKey(OutingDaysBoard.menuKey('snow')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(OutingStrings.moveTo('Dec 7')));
    await tester.pumpAndSettle();
    final places = (_puts.last['places'] as List).cast<Map>();
    expect(places.map((p) => p['day']), [2, 2]);
  });

  testWidgets('Move to Day 2 saves every place with a day and moves the place', (tester) async {
    await pumpPhone(tester, _board(const OutingRough(months: 2)));
    await tester.pump();
    await tester.tap(find.byKey(OutingDaysBoard.addDayKey));
    await tester.pump();
    await tester.tap(find.byKey(OutingDaysBoard.chipKey(1)));
    await tester.pump();
    await tester.tap(find.byKey(OutingDaysBoard.menuKey('snow')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(OutingStrings.moveTo(OutingStrings.day(2))));
    await tester.pumpAndSettle();
    expect(_puts, isNotEmpty);
    final places = (_puts.last['places'] as List).cast<Map>();
    expect(places.firstWhere((p) => p['spotId'] == 'snow')['day'], 2);
    expect(places.firstWhere((p) => p['spotId'] == 'naini')['day'], 1);
    expect(find.text('Snow View Point'), findsNothing);
  });

  test('controller: a version conflict reloads the server list', () async {
    var conflict = true;
    t.when('PUT', OutingPaths.places(tripId), (c) {
      if (conflict) {
        conflict = false;
        throw refusal(OutingPaths.places(tripId), 409, 'TripVersionConflict', {'version': 3});
      }
      return envelope({'version': 4, 'items': c.body!['places']});
    });
    final c = OutingPlacesController(tripId: tripId, repository: OutingRepository.instance);
    await c.load();
    c.moveToDay('snow', 2);
    await c.flush();
    expect(c.items.every((p) => p.day == null), isTrue);
  });

  testSevenSizes('days board (D2)', () => _board(const OutingRough(months: 2)), scales: const [1.3]);

  testWidgets('golden D2', (tester) async {
    await pumpAtSize(tester, _board(const OutingRough(months: 2)), const Size(392, 780));
    await tester.pump();
    await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/D2.png'));
  });
}
