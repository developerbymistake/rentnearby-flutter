import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/dates/people_sheet.dart';
import 'package:bakhli/features/outings/outing_nav.dart';
import 'package:bakhli/features/stay/models/stay_nearby_model.dart';
import 'package:bakhli/features/trip/screens/trip_stay_enquiry_sheet.dart';
import 'package:bakhli/features/trip/screens/trip_stay_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/five_sizes.dart';
import '../../taxi_request/trip_taxi_request_screen_test.dart' show caseARepo, eventRepo, next, placeNames, settle, tapKey, taxiController, taxiScreen;
import '../../taxi_request/taxi_request_controller_fakes.dart';
import '../../trip/stay_ask_sheet_test.dart' as ask;
import '../../trip/stay_fixtures.dart';
import '../../trip/travel_details_screen_test.dart' show roughTravel, travelScreen;
import '../../trip/trip_stay_screen_dates_test.dart' show caseAPage, settleStay;

// Golden images of the APP-5 frames (create_plan_mock.html 14a-14k, E12, E13, R2), named after the frame ids, at the
// two sizes of 07 section 8. The verify phase renders them with --update-goldens and compares them with the mock.
const _sizes = [Size(360, 780), Size(320, 640)];
const _root = ValueKey('app5_golden_root');

String _file(String frame, Size s) => 'app5/${frame}_${s.width.toInt()}x${s.height.toInt()}.png';

Widget _wrap(Widget child) => RepaintBoundary(key: _root, child: child);

// Decodes every image on screen before the capture, so option art, pickup rows and header halos are never blank squares.
Future<void> _shot(WidgetTester tester, String frame, Size s) async {
  await tester.runAsync(() async {
    for (final e in find.byType(Image, skipOffstage: false).evaluate().toList()) {
      try {
        await precacheImage((e.widget as Image).image, e);
      } catch (_) {}
    }
  });
  await tester.pump();
  await expectLater(find.byKey(_root), matchesGoldenFile(_file(frame, s)));
}

const _kathgodam = ValueKey('taxi_pickup_6377270');

void main() {
  for (final s in _sizes) {
    testWidgets('14a 14b 14c taxi case A at $s', (tester) async {
      await pumpAtSize(tester, _wrap(taxiScreen(taxiController(caseARepo()))), s);
      await settle(tester);
      await tapKey(tester, _kathgodam);
      await _shot(tester, '14a', s);
      await next(tester);
      await tapKey(tester, const ValueKey('taxi_date_2026_12_21'));
      await _shot(tester, '14b', s);
      await next(tester);
      await next(tester);
      await _shot(tester, '14c', s);
    });

    testWidgets('14d 14e taxi case B at $s', (tester) async {
      await pumpAtSize(tester, _wrap(taxiScreen(taxiController(FakeTaxiRepo()), names: placeNames)), s);
      await settle(tester);
      await tapKey(tester, _kathgodam);
      await next(tester);
      await _shot(tester, '14d', s);
      await next(tester);
      await next(tester);
      await _shot(tester, '14e', s);
    });

    testWidgets('E12 E13 event taxi at $s', (tester) async {
      await pumpAtSize(tester, _wrap(taxiScreen(taxiController(eventRepo(), now: DateTime.utc(2026, 12, 6)))), s);
      await settle(tester);
      await tapKey(tester, _kathgodam);
      await _shot(tester, 'E12', s);
      await next(tester);
      await _shot(tester, 'E13', s);
    });

    testWidgets('14f taxi rough dates at $s', (tester) async {
      await pumpAtSize(tester, _wrap(travelScreen(roughTravel(), TravelPurpose.taxi)), s);
      await tester.pump(const Duration(milliseconds: 400));
      await _shot(tester, '14f', s);
    });

    testWidgets('14k stay rough dates at $s', (tester) async {
      await pumpAtSize(tester, _wrap(travelScreen(roughTravel(), TravelPurpose.stay)), s);
      await tester.pump(const Duration(milliseconds: 400));
      await _shot(tester, '14k', s);
    });

    testWidgets('14g stay case A at $s', (tester) async {
      setUpStayWorld(page: caseAPage());
      await pumpAtSize(tester, _wrap(const TripStayScreen(tripId: stayTripId)), s);
      await settleStay(tester);
      await _shot(tester, '14g', s);
    });

    testWidgets('14i stay case B at $s', (tester) async {
      setUpStayWorld();
      await pumpAtSize(tester, _wrap(const TripStayScreen(tripId: stayTripId)), s);
      await settleStay(tester);
      await _shot(tester, '14i', s);
    });

    for (final b in [false, true]) {
      final frame = b ? '14j' : '14h';
      testWidgets('$frame ask sheet at $s', (tester) async {
        setUpStayWorld();
        final stay = StayNearbyModel.fromJson(stayRow('s1', 'Lake View Homestay', 29.387, 79.459));
        await pumpAtSize(
          tester,
          _wrap(Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: StayAskBody(travel: ask.travelFor(places: b), stay: stay, checkIn: DateTime(2026, 12, 6), checkOut: DateTime(2026, 12, 8), clock: () => DateTime.utc(2026, 12, 1)),
            ),
          )),
          s,
        );
        await tester.pump(const Duration(milliseconds: 400));
        await _shot(tester, frame, s);
      });
    }

    testWidgets('R2 people sheet at $s', (tester) async {
      await pumpAtSize(
        tester,
        _wrap(Scaffold(body: Align(alignment: Alignment.bottomCenter, child: PeopleSheet(adults: 2, children: 1, tone: ListingTone.indigo)))),
        s,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _shot(tester, 'R2', s);
    });
  }
}
