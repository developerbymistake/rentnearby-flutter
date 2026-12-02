import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/trip/controllers/trip_supply_controller.dart';
import 'package:bakhli/features/trip/screens/trip_stay_screen.dart';
import 'package:bakhli/features/trip/widgets/trip_stay_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/five_sizes.dart';
import '../../support/real_phone.dart';
import 'stay_fixtures.dart';

Map<String, dynamic> caseAPage() => {
      'member': {'chatRoomId': 'c', 'placesCount': 0, 'placesVersion': 0, 'adults': 2, 'children': 1, 'hidden': false},
    };

Widget stayScreen() => const TripStayScreen(tripId: stayTripId);

Future<void> settleStay(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('14g CASE A: title, nights / dates / people line, the stay card, Night by night, no sorted line', (tester) async {
    setUpStayWorld(page: caseAPage());
    await pumpAtSize(tester, stayScreen(), phoneSize);
    await settleStay(tester);
    expect(find.text('Find stay'), findsOneWidget);
    expect(find.text('Stays in Nainital'), findsOneWidget);
    expect(find.text('2 nights · Dec 12 – Dec 14 · 2 adults, 1 child'), findsOneWidget);
    expect(find.byType(TripStayRow), findsNWidgets(2));
    expect(find.text('Lake View Homestay'), findsOneWidget);
    expect(find.byKey(TripStayScreen.sortedKey), findsNothing);
    expect(find.byKey(TripStayScreen.nightByNightKey), findsOneWidget);
  });

  testWidgets('14i CASE B: the list is sorted by the places with one info line', (tester) async {
    setUpStayWorld();
    await pumpAtSize(tester, stayScreen(), phoneSize);
    await settleStay(tester);
    expect(find.byKey(TripStayScreen.sortedKey), findsOneWidget);
    expect(find.text('Sorted by how close they are to your places.'), findsOneWidget);
    expect(TripSupplyController.to.byPlaces.value, isTrue);
  });

  testWidgets('the query sends guests, nights and check-in of the dates (07 3.5)', (tester) async {
    Map<String, dynamic>? sent;
    setUpStayWorld(page: caseAPage());
    TripSupplyController.fetchNearby = (p) async {
      sent = p;
      return {'data': {'items': twoStays}};
    };
    await pumpAtSize(tester, stayScreen(), phoneSize);
    await settleStay(tester);
    expect(sent!['guests'], 3);
    expect(sent!['nights'], 2);
    expect(sent!['checkIn'], '2026-12-12');
    expect(sent!['cityKey'], 210000001);
  });

  testWidgets('Night by night shows one section per night', (tester) async {
    setUpStayWorld(page: caseAPage());
    await pumpAtSize(tester, stayScreen(), phoneSize);
    await settleStay(tester);
    await tester.ensureVisible(find.byKey(TripStayScreen.nightByNightKey));
    await tester.tap(find.byKey(TripStayScreen.nightByNightKey));
    await settleStay(tester);
    expect(find.textContaining('Night 1'), findsOneWidget);
  });

  testWidgets('EM1: no stays shows the calm empty line', (tester) async {
    setUpStayWorld(page: caseAPage(), stays: const []);
    await pumpAtSize(tester, stayScreen(), phoneSize);
    await settleStay(tester);
    expect(find.text('No stays here yet'), findsOneWidget);
  });

  testWidgets('ER1: a failed list shows retry', (tester) async {
    setUpStayWorld(page: caseAPage());
    TripSupplyController.fetchNearby = (_) async => throw Exception('offline');
    await pumpAtSize(tester, stayScreen(), phoneSize);
    await settleStay(tester);
    expect(find.byKey(TripStayScreen.errorKey), findsOneWidget);
  });

  testSevenSizes('14g', () {
    setUpStayWorld(page: caseAPage());
    return stayScreen();
  }, check: (tester, size, scale) async {
    await settleStay(tester);
    expect(find.byType(FlowHeader), findsOneWidget);
  });
}
