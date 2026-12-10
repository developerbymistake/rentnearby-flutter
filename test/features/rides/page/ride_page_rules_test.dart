import 'package:bakhli/features/buddy/notices/notice_copy.dart';
import 'package:bakhli/features/buddy/notices/notice_strings.dart';
import 'package:bakhli/features/explore/next_up/next_up_rows.dart';
import 'package:bakhli/features/explore/next_up/next_up_strings.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/dates/outing_travel.dart';
import 'package:bakhli/features/outings/dates/travel_details_gate.dart';
import 'package:bakhli/features/outings/models/outing_inbox_models.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_nav.dart';
import 'package:bakhli/features/outings/page/outing_page_menu.dart';
import 'package:bakhli/features/outings/page/outing_page_rules.dart';
import 'package:bakhli/features/outings/page/outing_page_strings.dart';
import 'package:bakhli/features/rides/page/ride_page_rules.dart';
import 'package:bakhli/features/rides/ride_strings.dart';
import 'package:bakhli/features/social/c/chat/models/chat_models.dart';
import 'package:bakhli/features/social/c/chat/social_room_rows.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_art.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../explore/next_up/next_up_kit.dart' show itemJson, itemOf, part;
import 'ride_page_kit.dart';

OutingPage _page({Map<String, dynamic> top = const {}, Map<String, dynamic> member = const {}}) => OutingPage.fromJson(ridePage(top: top, member: member));

Map<String, dynamic> _rideItem({String role = 'owner', String phase = 'upcoming', Map<String, dynamic> more = const {}}) => {
      ...itemJson(kind: 'ride', role: role, phase: phase, more: more),
      'endDate': '2026-12-12',
      'eventAt': rideAt,
    };

void main() {
  tearDown(TripClock.resetClock);

  group('ride day and stay night', () {
    test('the IST day of the start time; one night', () {
      final o = _page().card;
      expect(RidePageRules.day(o), DateTime(2026, 12, 12));
      expect(RidePageRules.checkOut(o), DateTime(2026, 12, 13));
    });

    test('a start just after midnight IST is still that IST day', () {
      final o = _page(top: {'when': {'mode': 'at', 'eventAt': '2026-12-11T18:45:00Z'}}).card;
      expect(RidePageRules.day(o), DateTime(2026, 12, 12));
    });

    test('plans and events have no ride day', () {
      expect(RidePageRules.day(_page(top: {'kind': 'plan', 'when': {'mode': 'exact', 'startDate': '2026-12-12', 'endDate': '2026-12-14'}}).card), isNull);
      expect(RidePageRules.day(_page(top: {'kind': 'event'}).card), isNull);
    });

    test('stay window opens 15 days before the ride day', () {
      final o = _page().card;
      expect(RidePageRules.stayShown(o, today: DateTime(2026, 11, 26)), isFalse);
      expect(RidePageRules.stayShown(o, today: DateTime(2026, 11, 27)), isTrue);
      expect(RidePageRules.stayShown(o, today: DateTime(2026, 12, 12)), isTrue);
    });

    test('OutingTravel: a ride has dates = its one night, so no dates step', () {
      final t = OutingTravel(page: _page());
      expect(t.hasDates, isTrue);
      expect(t.start, DateTime(2026, 12, 12));
      expect(t.end, DateTime(2026, 12, 13));
      expect(t.nights, 1);
      expect(t.isRide, isTrue);
    });
  });

  group('Add to your ride (ArrangeRules)', () {
    test('owner: one stay row "Stays in {city}", no taxi row even when the server forgot the flag', () {
      final p = _page(member: {'arrange': {'show': true}});
      final rows = ArrangeRules.rows(p, staysOn: true, taxiOn: true);
      expect(rows.length, 1);
      expect(rows.single.stay, isTrue);
      expect(rows.single.line, RideStrings.staysIn('Mukteshwar'));
      expect(rows.single.target, ArrangeTarget.stayFlow);
    });

    test('member: Find stay only', () {
      final p = _page(top: {'myState': 'member', 'viewer': {'role': 'member'}});
      final rows = ArrangeRules.rows(p, staysOn: true, taxiOn: true);
      expect(rows.map((r) => r.target), [ArrangeTarget.findStay]);
    });

    test('server flag wins; with no flag the owner gets it only inside 15 days', () {
      expect(ArrangeRules.shown(_page(member: {'arrange': {'show': false}})), isFalse);
      final noFlag = _page(member: {'arrange': null});
      expect(ArrangeRules.shown(noFlag, now: DateTime(2026, 11, 20)), isFalse);
      expect(ArrangeRules.shown(noFlag, now: DateTime(2026, 12, 2)), isTrue);
    });

    test('card title', () {
      expect(OutingPageStrings.addToYour(OutingKind.ride), 'Add to your ride');
      expect(OutingPageStrings.addToYour(OutingKind.plan), 'Add to your trip');
      expect(OutingPageStrings.addToYour(OutingKind.event), 'Add to your event');
    });
  });

  group('taxi never, stay without a dates step', () {
    testWidgets('TravelDetailsGate: ride stay goes on, ride taxi never', (tester) async {
      await tester.pumpWidget(const SizedBox());
      final ctx = tester.element(find.byType(SizedBox));
      final o = _page().card;
      expect(await TravelDetailsGate.ensureExact(ctx, o, TravelPurpose.stay), isTrue);
      expect(await TravelDetailsGate.ensureExact(ctx, o, TravelPurpose.taxi), isFalse);
    });

    test('server TaxiNotForRides is a known refusal', () {
      final f = OutingFailure.fromRefusal(type: OutingErrorTypes.taxiNotForRides, status: 409);
      expect(f, isA<OutingDatesRefused>());
    });
  });

  group('report contexts', () {
    test('outing report scope and person report context are "Ride"', () {
      expect(OutingReportApi.contextOf(OutingKind.ride), 'Ride');
      expect(OutingReportApi.contextOf(OutingKind.event), 'Event');
      expect(OutingReportApi.contextOf(OutingKind.plan), 'Plan');
    });
  });

  group('Home next up for a ride', () {
    test('parse keeps the ride kind; date line is day · time', () {
      final i = itemOf(_rideItem());
      expect(i.kind, OutingKind.ride);
      expect(i.isRide, isTrue);
      expect(NextUpRules.dates(i), contains('·'));
    });

    test('owner upcoming: Stay row, never a taxi row', () {
      final rows = NextUpRules.rows(itemOf(_rideItem(more: {'stay': part('none'), 'taxi': part('none'), 'canRequestTaxi': true})), staysOn: true, taxiOn: true);
      expect(rows.map((r) => r.kind), [NextUpRowKind.stay]);
    });

    test('member upcoming: own stay and chat; no taxi, no expenses before the start', () {
      final rows = NextUpRules.rows(itemOf(_rideItem(role: 'member')), staysOn: true, taxiOn: true);
      expect(rows.map((r) => r.kind), [NextUpRowKind.stay, NextUpRowKind.chat]);
    });

    test('running: expenses and chat (as a plan)', () {
      final rows = NextUpRules.rows(itemOf(_rideItem(phase: 'running')), staysOn: true, taxiOn: true);
      expect(rows.map((r) => r.kind), [NextUpRowKind.expenses, NextUpRowKind.chat]);
    });

    test('a booked stay alone makes the small card "Stay booked"', () {
      final i = itemOf(_rideItem(more: {'stay': part('booked', name: 'Pine Stay')}));
      expect(NextUpRules.isSmall(i), isTrue);
      expect(NextUpRules.sub(i), NextUpStrings.stayBooked);
    });
  });

  group('notices, requests and chat words', () {
    NoticeRow row({required String kind, String? tripKind = 'ride', String? title}) => NoticeRow.fromJson({
          'id': 'n1',
          'kind': kind,
          'actor': {'userId': 'u1', 'name': 'Rohan Mehta', 'initial': 'R'},
          'tripId': 't1',
          'tripTitle': ?title,
          'tripKind': ?tripKind,
          'placeName': 'Mukteshwar',
          'createdAt': '2026-12-05T02:30:00Z',
        });

    test('friend posted a ride', () {
      final v = NoticeCopy.ofRow(row(kind: 'FriendPosted', title: 'Hills run'))!;
      expect(v.title, 'New ride from Rohan');
      expect(v.body, 'Rohan is planning a bike ride to Mukteshwar.');
    });

    test('a hidden ride reads "a bike ride"', () {
      expect(NoticeStrings.aKind('ride'), 'a bike ride');
      expect(NoticeStrings.aKind('event'), 'an event');
      expect(NoticeStrings.aKind(null), 'a plan');
    });

    test('ride group chat tile uses the bike art and the ride tone', () {
      const trip = RoomTrip(tripId: 't1', title: 'Hills run', outingKind: OutingKind.ride);
      expect(SocialTripRoomRow.lookOf(trip).$1, HubArt.motorcycle);
    });
  });
}
