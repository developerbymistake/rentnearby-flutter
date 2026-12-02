import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/dates/outing_travel.dart';
import 'package:bakhli/features/outings/dates/people_sheet.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_places.dart';
import 'package:bakhli/features/stay/models/stay_nearby_model.dart';
import 'package:bakhli/features/trip/data/trip_travel_repository.dart';
import 'package:bakhli/features/trip/screens/trip_stay_enquiry_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/five_sizes.dart';
import '../../support/real_phone.dart';
import '../outings/data/fake_outing_transport.dart';
import 'stay_fixtures.dart';

final _stay = StayNearbyModel.fromJson(stayRow('s1', 'Lake View Homestay', 29.387, 79.459));

OutingTravel travelFor({bool places = false}) => OutingTravel(
      page: OutingPage.fromJson(ownerPage({
        'when': {'mode': 'exact', 'startDate': '2026-12-06', 'endDate': '2026-12-08'},
        'member': {'chatRoomId': 'c', 'placesCount': places ? 2 : 0, 'placesVersion': 1, 'adults': 2, 'children': 1, 'hidden': false},
      })),
      places: places ? OutingPlaces.fromJson(sample('outing_places.json')) : OutingPlaces.empty,
    );

OutingTravel _noPartyTravel() => OutingTravel(
      page: OutingPage.fromJson(ownerPage({
        'when': {'mode': 'exact', 'startDate': '2026-12-06', 'endDate': '2026-12-08'},
        'member': {'chatRoomId': 'c', 'placesCount': 0, 'placesVersion': 1, 'hidden': false},
      })),
    );

class _FakeTravelRepo extends TripTravelRepository {
  final List<Map<String, Object?>> calls = [];

  @override
  Future<OutingResult<OutingPage>> save(String tripId, {required int version, required int adults, required int children, DateTime? start, DateTime? end}) async {
    calls.add({'adults': adults, 'children': children});
    return const OutingErr(OutingServerError());
  }
}

Widget _sheet({bool places = false, DateTime? checkIn, DateTime? checkOut, OutingTravel? travel, TripTravelRepository travelRepo = const TripTravelRepository()}) => Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: StayAskBody(
          travel: travel ?? travelFor(places: places),
          stay: _stay,
          checkIn: checkIn ?? DateTime(2026, 12, 6),
          checkOut: checkOut ?? DateTime(2026, 12, 8),
          travelRepo: travelRepo,
        ),
      ),
    );

// A pushed page or Sheet3D slides in over several frames: pump until [f] can be tapped, then let the slide finish.
Future<void> _settledOn(WidgetTester tester, Finder f) async {
  for (var i = 0; i < 40 && f.hitTestable().evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 500));
  expect(f.hitTestable(), findsOneWidget);
}

// A popped sheet runs its reverse slide from the NEXT frame: pump until [f] has left the tree (bounded).
Future<void> _closedOn(WidgetTester tester, Finder f) async {
  for (var i = 0; i < 40 && f.evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(f, findsNothing);
}

void main() {
  testWidgets('14h CASE A: fields from the trip, the owner text has no places, the footer lines, Send to stays (1)', (tester) async {
    setUpStayWorld();
    await pumpAtSize(tester, _sheet(), phoneSize);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Ask for a quote'), findsOneWidget);
    expect(find.text('Dec 6'), findsOneWidget);
    expect(find.text('Dec 8'), findsOneWidget);
    expect(find.text('2 adults, 1 child'), findsOneWidget);
    expect(find.text('2 nights'), findsOneWidget);
    expect(find.text('SENT TO OWNERS'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(StayAskBody.previewKey)).data,
        'We are 2 adults and 1 child. Check-in Dec 6, check-out Dec 8 (2 nights) in Nainital.');
    expect(find.text('No payment in the app. Your phone number is shared. A reply is expected in 24 h.'), findsOneWidget);
    expect(find.text('Send to stays (1)'), findsOneWidget);
  });

  testWidgets('14j CASE B: one extra line with the places', (tester) async {
    setUpStayWorld();
    await pumpAtSize(tester, _sheet(places: true), phoneSize);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<Text>(find.byKey(StayAskBody.previewKey)).data, endsWith('Places we plan to visit: Naini Lake, Snow View Point.'));
  });

  testWidgets('Send posts the dates body once with one client id', (tester) async {
    final enq = FakeTripEnquiries();
    setUpStayWorld(enquiries: enq);
    await pumpAtSize(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const ValueKey('open'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _sheet(checkIn: DateTime(2026, 12, 7), checkOut: DateTime(2026, 12, 8)))),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      phoneSize,
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await _settledOn(tester, find.byKey(StayAskBody.sendKey));
    await tester.tap(find.byKey(StayAskBody.sendKey));
    await tester.pump(const Duration(milliseconds: 400));
    expect(enq.created.length, 1);
    expect(enq.created.single['checkIn'], DateTime(2026, 12, 7));
    expect(enq.created.single['checkOut'], DateTime(2026, 12, 8));
    expect(enq.created.single['stayIds'], ['s1']);
  });

  group('people never stored (V-TS-5)', () {
    testWidgets('Save on the shown default party sends no PUT travel', (tester) async {
      setUpStayWorld();
      final repo = _FakeTravelRepo();
      final travel = _noPartyTravel();
      expect(travel.hasPeople, isFalse);
      await pumpAtSize(tester, _sheet(travel: travel, travelRepo: repo), phoneSize);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(StayAskBody.peopleKey));
      await _settledOn(tester, find.byKey(PeopleSheet.saveKey));
      await tester.tap(find.byKey(PeopleSheet.saveKey));
      await _closedOn(tester, find.byKey(PeopleSheet.saveKey));
      expect(repo.calls, isEmpty);
    });

    testWidgets('a changed party is saved once', (tester) async {
      setUpStayWorld();
      final repo = _FakeTravelRepo();
      final travel = _noPartyTravel();
      await pumpAtSize(tester, _sheet(travel: travel, travelRepo: repo), phoneSize);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(StayAskBody.peopleKey));
      await _settledOn(tester, find.byKey(PeopleSheet.childrenPlus));
      await tester.tap(find.byKey(PeopleSheet.childrenPlus));
      await tester.pump();
      await tester.tap(find.byKey(PeopleSheet.saveKey));
      await _closedOn(tester, find.byKey(PeopleSheet.saveKey));
      expect(repo.calls, [
        {'adults': travel.adults, 'children': 1},
      ]);
      // The refused save shows a 4 s toast: let it close so no timer is left.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
    });
  });

  testSevenSizes('14h', () {
    setUpStayWorld();
    return _sheet(places: true);
  }, check: (tester, size, scale) async {
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(StayAskBody.sendKey), findsOneWidget);
    expect(find.byType(GradientPillButton), findsWidgets);
  });
}
