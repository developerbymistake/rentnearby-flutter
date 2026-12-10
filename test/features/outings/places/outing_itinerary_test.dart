import 'package:bakhli/features/outings/controllers/outing_places_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/page/sections/outing_places_card.dart';
import 'package:bakhli/features/outings/places/outing_places_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/real_phone.dart';
import '../page/outing_page_test_kit.dart';

late FakeOutingTransport t;
final _puts = <Map<String, dynamic>>[];

Future<OutingPlacesController> _places(List<Map<String, Object?>> items) async {
  t.when('GET', OutingPaths.places(tripId), (_) => envelope({'version': 1, 'items': items}));
  final c = OutingPlacesController(tripId: tripId, repository: OutingRepository.instance);
  await c.load();
  return c;
}

Map<String, Object?> _p(String id, [int? day]) => {'spotId': id, 'name': 'Place $id', 'category': 'Lake', 'day': ?day};

Widget _card(OutingPlacesController c, {bool canEdit = true, OutingWhen? when, bool days = true}) => Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: OutingPlacesCard(places: c, kind: OutingKind.plan, canEdit: canEdit, onAdd: () {}, onDays: days ? () {} : null, when: when),
      ),
    );

final _exact = OutingExact(start: DateTime(2030, 12, 6), end: DateTime(2030, 12, 8));

void main() {
  setUp(() {
    _puts.clear();
    t = FakeOutingTransport();
    OutingRepository.instance = repoWith(t);
    t.when('PUT', OutingPaths.places(tripId), (c) {
      _puts.add(c.body!);
      return envelope({'version': 1 + _puts.length, 'items': c.body!['places']});
    });
  });
  tearDown(Get.reset);

  testWidgets('exact dates: every date shows, an empty one says so, Plan by date from the start', (tester) async {
    final c = await _places([_p('a'), _p('b', 2), _p('c', 6)]);
    await pumpPhone(tester, _card(c, when: _exact));
    for (final day in ['Friday', 'Saturday', 'Sunday']) {
      expect(find.text(day), findsOneWidget);
    }
    expect(find.text(OutingStrings.noPlacesTitle), findsOneWidget);
    expect(find.text(OutingStrings.planByDate), findsOneWidget);
    for (final id in ['a', 'b', 'c']) {
      expect(find.text('Place $id'), findsOneWidget, reason: 'nothing may disappear');
    }
    expect(find.text(OutingStrings.placeCount(2)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no places: the owner still gets Plan by date; a member sees the empty card only', (tester) async {
    final c = await _places([]);
    await pumpPhone(tester, _card(c, when: _exact));
    expect(find.byKey(OutingPlacesCard.emptyKey), findsOneWidget);
    expect(find.text(OutingStrings.planByDate), findsOneWidget);
    await pumpPhone(tester, _card(c, when: _exact, canEdit: false));
    expect(find.byKey(OutingPlacesCard.emptyKey), findsOneWidget);
    expect(find.text(OutingStrings.planByDate), findsNothing);
  });

  testWidgets('a member sees the dated list without handles or button', (tester) async {
    final c = await _places([_p('a', 1)]);
    await pumpPhone(tester, _card(c, when: _exact, canEdit: false));
    expect(find.text('Friday'), findsOneWidget);
    expect(find.byIcon(Icons.drag_handle_rounded), findsNothing);
    expect(find.text(OutingStrings.planByDate), findsNothing);
  });

  testWidgets('rough dates and rides keep the flat list', (tester) async {
    final c = await _places([_p('a')]);
    await pumpPhone(tester, _card(c, when: const OutingRough(months: 1)));
    expect(find.text(OutingStrings.addDay), findsOneWidget);
    expect(find.text('Friday'), findsNothing);
    await pumpPhone(tester, _card(c, when: _exact, days: false));
    expect(find.text('Friday'), findsNothing);
    expect(find.text(OutingStrings.planByDate), findsNothing);
  });

  testWidgets('TalkBack Move down reorders inside its date and saves', (tester) async {
    final c = await _places([_p('a', 1), _p('b', 1), _p('c', 2)]);
    await pumpPhone(tester, _card(c, when: _exact));
    final row = tester.widget<Semantics>(find.byKey(OutingPlacesList.rowKey('a')));
    row.properties.customSemanticsActions!.entries.firstWhere((e) => e.key.label == 'Move down').value();
    await tester.pumpAndSettle();
    expect([for (final p in (_puts.last['places'] as List).cast<Map>()) p['spotId']], ['b', 'a', 'c']);
  });

  testWidgets('the handle drags a place within its date', (tester) async {
    final c = await _places([_p('a', 1), _p('b', 1), _p('c', 2)]);
    await pumpPhone(tester, _card(c, when: _exact));
    final handle = find.descendant(of: find.byKey(OutingPlacesList.rowKey('a')), matching: find.byIcon(Icons.drag_handle_rounded));
    final g = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 4; i++) {
      await g.moveBy(const Offset(0, 25));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect([for (final p in c.items) p.spotId], ['b', 'a', 'c']);
    expect(c.items.last.day, 2);
  });

  testWidgets('long names fit a 320 wide phone with large text', (tester) async {
    final c = await _places([
      {'spotId': 'a', 'name': 'Shri Kainchi Dham Neem Karoli Baba Ashram And Temple', 'category': 'Temple', 'day': 1},
    ]);
    await pumpPhone(tester, _card(c, when: _exact), size: const Size(320, 640), textScale: 1.3);
    expect(tester.takeException(), isNull);
  });
}
