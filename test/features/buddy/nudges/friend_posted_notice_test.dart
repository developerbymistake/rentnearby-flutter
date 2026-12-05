import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/buddy/notices/controllers/outing_notices_controller.dart';
import 'package:bakhli/features/buddy/notices/models/notice_models.dart';
import 'package:bakhli/features/buddy/notices/notice_copy.dart';
import 'package:bakhli/features/outings/models/outing_inbox_models.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

NoticeRow _row({String? tripKind = 'plan', String? title = 'Lake weekend', String? place = 'Nainital'}) => NoticeRow.fromJson({
      'id': 'n1',
      'kind': 'FriendPosted',
      'actor': {'userId': 'u1', 'name': 'Rohan Mehta', 'initial': 'R'},
      'tripId': 't1',
      'tripTitle': ?title,
      'tripKind': ?tripKind,
      'placeName': ?place,
      'createdAt': '2026-12-05T02:30:00Z',
    });

void main() {
  test('the kind is known and social', () {
    expect(NoticeKinds.friendPosted, 'FriendPosted');
    expect(NoticeKinds.known(NoticeKinds.friendPosted), isTrue);
    expect(NoticeKinds.social, contains(NoticeKinds.friendPosted));
  });

  test('trip: names the friend and the place, opens the trip page', () {
    final v = NoticeCopy.ofRow(_row())!;
    expect(v.title, 'New trip from Rohan');
    expect(v.body, 'Rohan is planning a trip to Nainital.');
    expect(v.social, isTrue);
    expect(v.route, OutingRouteNames.page);
    expect(v.args, {'tripId': 't1'});
    final live = AppRoutes.liveTarget(v.route, v.args)!;
    expect(live.route, OutingRouteNames.page);
    expect(live.args, {'tripId': 't1'});
    expect(AppRoutes.travellerOnly, contains(live.route));
  });

  test('trip without a place', () {
    expect(NoticeCopy.ofRow(_row(place: null))!.body, 'Rohan is planning a trip.');
    expect(NoticeCopy.ofRow(_row(place: '  '))!.body, 'Rohan is planning a trip.');
  });

  test('event: the title, not the place', () {
    final v = NoticeCopy.ofRow(_row(tripKind: 'event', title: 'Boat evening'))!;
    expect(v.title, 'New event from Rohan');
    expect(v.body, 'Rohan created an event: Boat evening.');
    expect(v.route, OutingRouteNames.page);
  });

  test('an outing the reader can no longer see shows no title or place and the tap opens its not-available page', () {
    final trip = NoticeCopy.ofRow(_row(title: null, place: null))!;
    expect(trip.body, 'Rohan is planning a trip.');
    expect(trip.route, OutingRouteNames.page);
    expect(trip.args, {'tripId': 't1'});
    final event = NoticeCopy.ofRow(_row(tripKind: 'event', title: null, place: null))!;
    expect(event.title, 'New event from Rohan');
    expect(event.body, 'Rohan created an event.');
    expect(event.route, OutingRouteNames.page);
  });

  test('the owner-shape list uses tripCity as the place', () {
    final v = NoticeCopy.of(Notice.fromJson({
      'id': 'x',
      'kind': 'FriendPosted',
      'tripId': 't1',
      'tripTitle': 'Lake weekend',
      'tripCity': 'Bhimtal',
      'actorName': 'Rohan Mehta',
    }))!;
    expect(v.body, 'Rohan is planning a trip to Bhimtal.');
  });

  test('marking a row read keeps the place', () async {
    final c = OutingNoticesController(tab: NoticeTab.all);
    c.rows.assignAll([_row()]);
    c.markAllReadLocal();
    expect(c.rows.single.read, isTrue);
    expect(c.rows.single.placeName, 'Nainital');
  });
}
