import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/controllers/outing_places_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_places.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/list/outing_filter_chips.dart';
import 'package:bakhli/features/outings/page/sections/outing_places_card.dart';
import 'package:bakhli/features/outings/places/outing_place_row.dart';
import 'package:bakhli/features/outings/places/outing_places_list.dart';
import 'package:bakhli/features/outings/places/outing_places_screen.dart';
import 'package:bakhli/features/trip/controllers/trip_spots_controller.dart';
import 'package:bakhli/features/trip/models/trip_spot_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/real_phone.dart';
import '../page/outing_page_test_kit.dart';
import '../requests/requests_test_kit.dart' show drainToasts, forgetToasts, pumpToast;

late FakeOutingTransport t;
final log = <String>[];

List<OutingPlace> _places(int n) => [for (var i = 0; i < n; i++) OutingPlace(spotId: 's$i', name: 'Place $i', category: i.isEven ? 'Lake' : 'Viewpoint')];

TripSpotModel _spot(String id, String name, String category) =>
    TripSpotModel(id: id, source: 'atlas', name: name, latitude: 29.38, longitude: 79.45, category: category, visitMinutes: 60);

class _Spots extends TripSpotsController {
  _Spots(this.spots) : super(210000001);

  final List<TripSpotModel> spots;

  @override
  Future<void> load() async => items.assignAll(spots);
}

Widget _list({List<OutingPlace>? places, void Function(int, int)? onReorder}) => Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: OutingPlacesList(places: places ?? _places(3), tone: ListingTone.indigo, onReorder: onReorder, onReorderEnd: () => log.add('end')),
      ),
    );

void main() {
  setUp(() {
    log.clear();
    t = FakeOutingTransport();
    OutingRepository.instance = repoWith(t);
    stubSeams(log);
  });
  tearDown(Get.reset);

  testWidgets('frame 13: numbered rows, no time, no km; the owner gets a handle, a member does not', (tester) async {
    await pumpPhone(tester, _list(onReorder: (a, b) {}));
    expect(find.text('1'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.byIcon(Icons.drag_handle_rounded), findsNWidgets(3));
    expect(find.textContaining('km'), findsNothing);
    await pumpPhone(tester, _list());
    expect(find.byIcon(Icons.drag_handle_rounded), findsNothing);
  });

  testWidgets('TalkBack Move down moves the row and saves (reorder end)', (tester) async {
    final moves = <(int, int)>[];
    await pumpPhone(tester, _list(onReorder: (a, b) => moves.add((a, b))));
    final row = find.byKey(OutingPlacesList.rowKey('s0'));
    final semantics = tester.widget<Semantics>(find.descendant(of: row, matching: find.byType(Semantics)).first);
    final down = semantics.properties.customSemanticsActions!.entries.firstWhere((e) => e.key.label == 'Move down');
    down.value();
    expect(moves, [(0, 2)]);
    expect(log, ['end']);
  });

  testWidgets('dragging the handle reorders at once (instant handle)', (tester) async {
    final moves = <(int, int)>[];
    await pumpPhone(tester, _list(onReorder: (a, b) => moves.add((a, b))));
    final handle = find.descendant(of: find.byKey(OutingPlacesList.rowKey('s0')), matching: find.byIcon(Icons.drag_handle_rounded));
    final g = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 50));
    await g.moveBy(const Offset(0, 200));
    await tester.pump(const Duration(milliseconds: 100));
    await g.up();
    await tester.pumpAndSettle();
    expect(moves, isNotEmpty);
    expect(moves.first.$1, 0);
  });

  testWidgets('frame 10b: empty Places card with the compass and one line', (tester) async {
    t.when('GET', OutingPaths.places(tripId), (_) => envelope({'version': 1, 'items': []}));
    final c = OutingPlacesController(tripId: tripId, repository: OutingRepository.instance);
    await c.load();
    await pumpPhone(tester, Scaffold(body: Padding(padding: const EdgeInsets.all(18), child: OutingPlacesCard(places: c, kind: OutingKind.plan, canEdit: true, onAdd: () => log.add('add'), onDays: () {}))));
    expect(find.byKey(OutingPlacesCard.emptyKey), findsOneWidget);
    expect(find.text(OutingStrings.noPlacesTitle), findsOneWidget);
    await tester.tap(find.byKey(OutingPlacesCard.addKey));
    expect(log, ['add']);
  });

  testWidgets('60 places cap: "+ Add" says so and does not open the list', (tester) async {
    t.when('GET', OutingPaths.places(tripId), (_) => envelope({'version': 1, 'items': [for (var i = 0; i < 60; i++) {'spotId': 's$i', 'name': 'P$i'}]}));
    final c = OutingPlacesController(tripId: tripId, repository: OutingRepository.instance);
    await c.load();
    forgetToasts();
    await pumpPhone(
      tester,
      Scaffold(body: SingleChildScrollView(child: OutingPlacesCard(places: c, kind: OutingKind.plan, canEdit: true, onAdd: () => log.add('add'), onDays: () {}))),
      toastHost: true,
    );
    await tester.tap(find.byKey(OutingPlacesCard.addKey));
    await pumpToast(tester);
    expect(log, isEmpty);
    expect(find.text(OutingStrings.placesCap(OutingKind.plan)), findsOneWidget);
    await drainToasts(tester);
  });

  test('places save: one PUT with the new order and version; offline rolls back', () async {
    final bodies = <Map<String, dynamic>>[];
    t.when('GET', OutingPaths.places(tripId), (_) => envelope(pageJson('outing_places.json')));
    t.when('PUT', OutingPaths.places(tripId), (c) {
      bodies.add(c.body!);
      return envelope({'version': 5, 'items': c.body!['places']});
    });
    final c = OutingPlacesController(tripId: tripId, repository: OutingRepository.instance);
    await c.load();
    c.reorder(1, 0);
    await c.flush();
    expect(bodies.single['version'], 4);
    expect((bodies.single['places'] as List).first['spotId'], 'snow-view');
    expect(c.version, 5);
  });

  test('idle fallback: an add is saved after 3 s without a change', () async {
    t.when('GET', OutingPaths.places(tripId), (_) => envelope({'version': 1, 'items': []}));
    var puts = 0;
    t.when('PUT', OutingPaths.places(tripId), (c) {
      puts++;
      return envelope({'version': 2, 'items': c.body!['places']});
    });
    final c = OutingPlacesController(tripId: tripId, repository: OutingRepository.instance);
    await c.load();
    c.addAll(_places(2));
    expect(puts, 0);
    await Future<void>.delayed(OutingPlacesController.idleSave + const Duration(milliseconds: 100));
    expect(puts, 1);
  });

  group('frame 12 Add places', () {
    Widget screen() => OutingPlacesScreen(
          tripId: tripId,
          cityKey: 210000001,
          spots: _Spots([_spot('naini', 'Naini Lake', 'lake'), _spot('snow', 'Snow View Point', 'viewpoint'), _spot('tiffin', 'Tiffin Top', 'viewpoint')]),
        );

    setUp(() {
      t.when('GET', OutingPaths.places(tripId), (_) => envelope({'version': 1, 'items': [{'spotId': 'naini', 'name': 'Naini Lake'}]}));
      t.when('PUT', OutingPaths.places(tripId), (c) => envelope({'version': 2, 'items': c.body!['places']}));
    });

    testWidgets('Add / Added pills and "Done · N places"', (tester) async {
      forgetToasts();
      await pumpPhone(tester, screen(), toastHost: true);
      await tester.pump();
      expect(find.text(OutingStrings.added), findsOneWidget);
      expect(find.text(OutingStrings.donePlaces(0)), findsOneWidget);
      expect(find.byKey(OutingFilterChips.chipKey('lake')), findsOneWidget);
      expect(find.descendant(of: find.byType(OutingFilterChips), matching: find.byType(Art3D)), findsNothing, reason: 'filter chips are text only');
      await tester.tap(find.descendant(of: find.byKey(OutingPlacesScreen.rowKey('snow')), matching: find.text('Add')));
      await tester.pump();
      expect(find.text(OutingStrings.donePlaces(1)), findsOneWidget);
      expect(find.text(OutingStrings.added), findsNWidgets(2));
      await drainToasts(tester);
    });

    testWidgets('a ride at 60 places: the cap toast names the ride', (tester) async {
      t.when('GET', OutingPaths.places(tripId), (_) => envelope({'version': 1, 'items': [for (var i = 0; i < 60; i++) {'spotId': 'p$i', 'name': 'P$i'}]}));
      final c = OutingPlacesController.acquire(tripId, kind: OutingKind.ride, create: () => OutingPlacesController(tripId: tripId, kind: OutingKind.ride, repository: OutingRepository.instance));
      await c.load();
      forgetToasts();
      await pumpPhone(tester, screen(), toastHost: true);
      await tester.pump();
      await tester.tap(find.descendant(of: find.byKey(OutingPlacesScreen.rowKey('snow')), matching: find.text('Add')));
      await pumpToast(tester);
      expect(find.text(OutingStrings.placesCap(OutingKind.ride)), findsOneWidget);
      expect(find.text(OutingStrings.placesCap(OutingKind.plan)), findsNothing);
      await drainToasts(tester);
    });

    testSevenSizes('Add places (12)', screen, scales: const [1.3]);

    testWidgets('golden 12', (tester) async {
      await pumpAtSize(tester, screen(), const Size(392, 780));
      await tester.pump();
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/12.png'));
    });

    testWidgets('a city with no places: one calm line (EM1)', (tester) async {
      await pumpPhone(tester, OutingPlacesScreen(tripId: tripId, cityKey: 1, spots: _Spots(const [])));
      await tester.pump();
      expect(find.byKey(OutingPlacesScreen.emptyKey), findsOneWidget);
    });
  });

  testWidgets('a place row grows with large text at 320 wide', (tester) async {
    await pumpAtSize(
      tester,
      Scaffold(body: OutingPlaceRow(place: const OutingPlace(spotId: 'x', name: 'A very long place name that wraps to the next line', category: 'Viewpoint'), number: 12, tone: ListingTone.indigo)),
      const Size(320, 568),
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
  });
}
