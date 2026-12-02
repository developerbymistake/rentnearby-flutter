import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/seeker_home/seeker_feed_model.dart';
import 'package:bakhli/features/seeker_home/seeker_trip_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';


SeekerTripCard _card({String? role, bool onTrip = false, SeekerNextStep? next}) => SeekerTripCard.fromJson({
      'state': onTrip ? 'OnTrip' : 'InProgress',
      'tripId': 'trip-1',
      'title': 'Nainital trip',
      'startDate': '2026-11-26',
      'endDate': '2026-11-29',
      'done': 3,
      'total': 5,
      'nextStep': next?.toJson(),
      if (onTrip) 'today': {'dayNumber': 2, 'totalDays': 4, 'cityName': 'Mukteshwar', 'placeCount': 4, 'placesSeen': 1},
      'role': ?role,
    });

const _reply = SeekerStatus(kind: SeekerStatusKind.reply, count: 2, key: 'k2');

final _seen = <String, Object?>{};

GetPage _stub(String name) => GetPage(
      name: name,
      page: () {
        _seen[name] = Get.arguments;
        return Scaffold(body: Text(name));
      },
    );

Widget _app(Widget home) => GetMaterialApp(
      getPages: [
        for (final r in [OutingRouteNames.page, AppRoutes.tripReplies]) _stub(r),
      ],
      home: Scaffold(body: SingleChildScrollView(child: home)),
    );

void main() {
  setUp(_seen.clear);
  tearDown(Get.reset);

  test('role: Viewer is a viewer card; unknown, missing or wrong type is the owner card', () {
    expect(_card(role: 'Viewer').isViewer, isTrue);
    expect(_card(role: 'Owner').isViewer, isFalse);
    expect(_card(role: 'Admin').isViewer, isFalse);
    expect(_card().isViewer, isFalse);
    expect(SeekerTripCard.fromJson({'state': 'InProgress', 'tripId': 't', 'role': 7}).isViewer, isFalse);
    expect(SeekerTripCard.fromJson(_card(role: 'Viewer').toJson()).isViewer, isTrue);
  });

  testWidgets('viewer card: no progress, no next step, no status pill; Open trip opens the outing page', (t) async {
    final card = _card(role: 'Viewer', next: const SeekerNextStep(key: 'taxi', kind: SeekerStepKind.taxi));
    await t.pumpWidget(_app(SeekerTripCardView(feed: SeekerFeed(tripCard: card), status: _reply)));
    expect(find.text('Shared with me'), findsOneWidget);
    expect(find.text('3 of 5 done'), findsNothing);
    expect(find.text('Next: book a taxi'), findsNothing);
    expect(find.text('2 stays replied. Pick one.'), findsNothing);
    await t.tap(find.text('Open trip'));
    await t.pumpAndSettle();
    expect((_seen[OutingRouteNames.page] as Map)[OutingRouteArgs.tripId], 'trip-1');
  });

  testWidgets('owner card on the trip: Today’s plan opens the outing page', (t) async {
    await t.pumpWidget(_app(SeekerTripCardView(feed: SeekerFeed(tripCard: _card(onTrip: true)))));
    await t.tap(find.text('Today’s plan'));
    await t.pumpAndSettle();
    expect((_seen[OutingRouteNames.page] as Map)[OutingRouteArgs.tripId], 'trip-1');
  });

  testWidgets('viewer card on the trip: Today’s plan opens the outing page, no places-seen line', (t) async {
    await t.pumpWidget(_app(SeekerTripCardView(feed: SeekerFeed(tripCard: _card(role: 'Viewer', onTrip: true)))));
    expect(find.text('1 of 4 places seen'), findsNothing);
    await t.tap(find.text('Today’s plan'));
    await t.pumpAndSettle();
    expect((_seen[OutingRouteNames.page] as Map)[OutingRouteArgs.tripId], 'trip-1');
  });

  testWidgets('owner card: status pill still shows', (t) async {
    await t.pumpWidget(_app(SeekerTripCardView(feed: SeekerFeed(tripCard: _card()), status: _reply)));
    expect(find.text('2 stays replied. Pick one.'), findsOneWidget);
    expect(find.text('Continue your trip'), findsOneWidget);
  });

  testWidgets('owner card: Continue opens the outing page', (t) async {
    await t.pumpWidget(_app(SeekerTripCardView(feed: SeekerFeed(tripCard: _card(next: const SeekerNextStep(key: 'taxi', kind: SeekerStepKind.taxi))))));
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect((_seen[OutingRouteNames.page] as Map)[OutingRouteArgs.tripId], 'trip-1');
  });
}
