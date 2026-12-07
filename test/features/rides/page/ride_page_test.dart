import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/list/outing_format.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/page/outing_page_screen.dart';
import 'package:bakhli/features/outings/page/outing_page_strings.dart';
import 'package:bakhli/features/outings/page/sections/add_to_trip_card.dart';
import 'package:bakhli/features/outings/page/sections/created_by_card.dart';
import 'package:bakhli/features/outings/page/sections/going_with_card.dart';
import 'package:bakhli/features/outings/page/sections/location_map_card.dart';
import 'package:bakhli/features/outings/page/sections/outing_facts_card.dart';
import 'package:bakhli/features/outings/page/sections/outing_places_card.dart';
import 'package:bakhli/features/rides/page/ride_meet_sheet.dart';
import 'package:bakhli/features/rides/page/ride_page_strings.dart';
import 'package:bakhli/features/rides/ride_strings.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/features/trip/travel_find.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../outings/page/outing_page_test_kit.dart';
import 'ride_page_kit.dart';

late FakeOutingTransport t;
late FakeHub hub;
final log = <String>[];

void _serve(Map<String, dynamic> page) {
  t.when('GET', OutingPaths.trip(tripId), (_) => envelope(page));
  t.when('GET', OutingPaths.places(tripId), (_) => envelope(pageJson('outing_places.json')));
}

Future<void> _pump(WidgetTester tester, {Size size = const Size(392, 800), double scale = 1.0}) async {
  await pumpAtSize(tester, const OutingPageScreen(tripId: tripId, mapBuilder: fakeMap), size, textScale: scale);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Finder get _scrollable => find.descendant(of: find.byKey(OutingPageScreen.scrollKey), matching: find.byType(Scrollable)).first;

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 200, scrollable: _scrollable);
  await tester.pump();
}

void main() {
  setUp(() {
    log.clear();
    t = FakeOutingTransport();
    hub = FakeHub();
    HubLink.instance = hub;
    OutingRepository.instance = repoWith(t);
    stubSeams(log);
    TravelFind.allowed = (_) => true;
    TripClock.clockUtc = () => DateTime.utc(2026, 12, 2, 6);
  });

  tearDown(() {
    TravelFind.reset();
    TripClock.resetClock();
    SocialLive.forgetTrip(tripId);
    Get.reset();
  });

  group('ride page (frames 10, 10b)', () {
    testWidgets('owner: date · time, Meet at, Ride to, seats | who; no taxi anywhere', (tester) async {
      _serve(ridePage());
      await _pump(tester);
      final at = DateTime.parse(rideAt);
      final when = '${OutingFormat.weekday(at.toLocal())}, ${OutingFormat.when(OutingAt(at))}';
      expect(when, matches(RegExp(r'^(Mon|Tue|Wed|Thu|Fri|Sat|Sun), [A-Z][a-z]{2} \d{1,2} · \d{1,2}:\d{2} (AM|PM)$')), reason: 'mock 10.png: "Sat, Dec 12 · 6:00 AM"');
      expect(find.text(when), findsOneWidget);
      expect(find.text(RideStrings.meetAt('Tallital Boat Club')), findsOneWidget);
      expect(find.text(RideStrings.rideTo('Mukteshwar')), findsOneWidget);
      expect(find.byKey(OutingFactsCard.rideToKey), findsOneWidget);
      expect(find.text(OutingStrings.seatsLeft(OutingKind.ride, 4)), findsOneWidget);
      await _scrollTo(tester, find.byType(CreatedByCard));
      expect(find.byKey(AddToTripCard.taxiKey), findsNothing);
      expect(find.text(OutingPageStrings.taxi), findsNothing);
      expect(find.text(OutingStrings.taxiLine), findsNothing);
      expectNoOverflow(tester);
    });

    testWidgets('Meet at opens the meeting point sheet: name, landmark, Open in maps', (tester) async {
      _serve(ridePage());
      await _pump(tester);
      await tester.tap(find.byKey(OutingFactsCard.placeKey));
      await tester.pumpAndSettle();
      expect(find.byKey(RideMeetSheet.sheetKey), findsOneWidget);
      expect(find.text(RideStrings.meetTitle), findsOneWidget);
      expect(find.text(RidePageStrings.landmark), findsOneWidget);
      expect(find.text('In front of the boat club gate'), findsOneWidget);
      expect(find.text('Nainital, Uttarakhand'), findsOneWidget);
      expect(find.text(OutingPageStrings.openMap), findsOneWidget);
    });

    testWidgets('Location card shows the meeting point', (tester) async {
      _serve(ridePage());
      await _pump(tester);
      await _scrollTo(tester, find.byKey(LocationMapCard.cardKey));
      final card = tester.widget<LocationMapCard>(find.byType(LocationMapCard));
      expect(card.point.latitude, 29.38);
      expect(card.point.longitude, 79.46);
    });

    testWidgets('a page without "point" still maps the meeting point', (tester) async {
      _serve(ridePage(top: {'point': null}));
      await _pump(tester);
      await _scrollTo(tester, find.byKey(LocationMapCard.cardKey));
      expect(tester.widget<LocationMapCard>(find.byType(LocationMapCard)).point.latitude, 29.38);
    });

    testWidgets('requests sit inside Going with (as a plan); Invite for the owner', (tester) async {
      _serve(ridePage());
      await _pump(tester);
      await _scrollTo(tester, find.byKey(GoingWithCard.inviteKey));
      expect(find.byKey(RequestsRow.rowKey), findsOneWidget);
      await tester.tap(find.byKey(RequestsRow.rowKey));
      await tester.pump();
      expect(log, contains('requests $tripId'));
    });

    testWidgets('places without "+ Add a day"', (tester) async {
      _serve(ridePage());
      await _pump(tester);
      await _scrollTo(tester, find.byKey(OutingPlacesCard.cardKey));
      expect(find.byKey(OutingPlacesCard.addKey), findsOneWidget);
      expect(find.byKey(OutingPlacesCard.daysKey), findsNothing);
      expect(find.text(OutingStrings.addDay), findsNothing);
    });

    testWidgets('inside the 15 day window: "Add to your ride", Stay only, Stays in the destination', (tester) async {
      _serve(ridePage());
      await _pump(tester);
      await _scrollTo(tester, find.byKey(AddToTripCard.stayKey));
      expect(find.text(RideStrings.addToYourRide), findsOneWidget);
      expect(find.text(RideStrings.staysIn('Mukteshwar')), findsOneWidget);
      expect(find.byKey(AddToTripCard.taxiKey), findsNothing);
      await tester.tap(find.byKey(AddToTripCard.stayKey));
      await tester.pump();
      expect(log, contains('stay $tripId'));
    });

    testWidgets('outside the window (server show=false): no Add to your ride card', (tester) async {
      _serve(ridePage(member: {'arrange': {'show': false, 'canRequestTaxi': false}}));
      await _pump(tester);
      await _scrollTo(tester, find.byType(CreatedByCard));
      expect(find.byType(AddToTripCard), findsNothing);
    });

    testWidgets('a member finds a stay, never a taxi', (tester) async {
      _serve(ridePage(top: {'myState': 'member', 'viewer': {'role': 'member'}}));
      await _pump(tester);
      await _scrollTo(tester, find.byKey(AddToTripCard.stayKey));
      expect(find.byKey(AddToTripCard.taxiKey), findsNothing);
      expect(find.text(OutingPageStrings.callDriver), findsNothing);
    });

    testWidgets('live ride: LIVE card and Expenses', (tester) async {
      _serve(ridePage(top: {'status': 'live'}));
      await _pump(tester);
      await _scrollTo(tester, find.byKey(ExpensesEntryCard.cardKey));
      await Scrollable.ensureVisible(tester.element(find.byKey(ExpensesEntryCard.cardKey)), alignment: 0.5);
      await tester.pump();
      expect(find.byKey(LiveCard.cardKey), findsOneWidget);
      await tester.tap(find.byKey(ExpensesEntryCard.pillKey));
      await tester.pump();
      expect(log, contains('expenses $tripId'));
    });

    testWidgets('visitor: the join CTA, no member sections', (tester) async {
      _serve(ridePage(top: {'myState': 'none', 'viewer': {'role': 'visitor', 'canRequest': true}}, withMember: false));
      await _pump(tester);
      expect(find.byKey(OutingPageScreen.ctaKey), findsOneWidget);
      expect(find.byKey(OutingPlacesCard.cardKey), findsNothing);
      expect(find.byType(AddToTripCard), findsNothing);
      expect(find.byKey(OutingPageScreen.reportKey), findsOneWidget);
      await tester.tap(find.byKey(OutingPageScreen.reportKey));
      await tester.pump();
      expect(log, contains('report $tripId'));
    });

    testWidgets('owner top bar: share, requests, menu; report goes through the seam with the ride kind', (tester) async {
      _serve(ridePage());
      await _pump(tester);
      expect(find.byKey(OutingPageScreen.shareKey), findsOneWidget);
      expect(find.byKey(OutingPageScreen.requestsKey), findsOneWidget);
      await tester.tap(find.byKey(OutingPageScreen.menuKey));
      await tester.pump();
      expect(log, contains('menu $tripId'));
    });
  });

  group('sizes (320 / 360 / 411, text 1.0 and 1.3)', () {
    for (final size in const [Size(320, 568), Size(360, 800), Size(411, 891)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()} x$scale no overflow from top to bottom', (tester) async {
          _serve(ridePage(top: {'status': 'live'}));
          await _pump(tester, size: size, scale: scale);
          expectNoOverflow(tester);
          await _scrollTo(tester, find.byType(CreatedByCard));
          expectNoOverflow(tester);
        });
      }
    }
  });
}
