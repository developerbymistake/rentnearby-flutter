import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/taxi/guest/taxi_card.dart';
import 'package:bakhli/features/taxi/ways/models/taxi_ways_models.dart';
import 'package:bakhli/features/taxi/ways/taxi_ways_strings.dart';
import 'package:bakhli/features/taxi/ways/widgets/way_driver_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/real_phone.dart';

WayDriver _d({bool featured = false, String? photo, String vehicle = 'Sedan'}) => WayDriver.fromJson({
      'taxiId': 'a',
      'driverName': 'Ramesh Negi',
      'vehicleTypeName': vehicle,
      'seats': 4,
      'cityName': 'Haldwani',
      'basedHere': false,
      'fromName': 'Haldwani',
      'toName': 'Nainital',
      'listedFare': 1500,
      'section': 'direct',
      'isFeatured': featured,
      'displayPhotoUrl': ?photo,
    });

Future<void> _pump(WidgetTester t, Widget row, {double width = 360, double scale = 1.0}) async {
  await t.pumpWidget(const SizedBox.shrink());
  await pumpPhone(t, Scaffold(body: SingleChildScrollView(child: row)), size: Size(width, 1000), textScale: scale);
}

void main() {
  testWidgets('Shortlist and Shortlisted', (t) async {
    var taps = 0;
    await _pump(t, WayDriverRow(driver: _d(), onTap: () {}, onCall: () {}, onShortlist: () => taps++));
    await t.tap(find.text('Shortlist'));
    await t.pump(const Duration(milliseconds: 300));
    expect(taps, 1);
    await _pump(t, WayDriverRow(driver: _d(), onTap: () {}, onCall: () {}, onShortlist: () {}, shortlisted: true));
    expect(find.text('Shortlisted'), findsOneWidget);
  });

  testWidgets('busy Call', (t) async {
    await _pump(t, WayDriverRow(driver: _d(), onTap: () {}, onCall: () {}, callBusy: true));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('No reply chip and Best way badge', (t) async {
    await _pump(t, WayDriverRow(driver: _d(), onTap: () {}, onShortlist: () {}, noReply: true, bestReason: 'Cheapest for 2 people'));
    expect(find.descendant(of: find.byType(CalmChip), matching: find.text('No reply')), findsOneWidget);
    expect(find.text(TaxiWaysStrings.bestWay), findsOneWidget);
    expect(find.textContaining('Cheapest for 2 people'), findsOneWidget);
  });

  testWidgets('featured star, photo vs art', (t) async {
    await _pump(t, WayDriverRow(driver: _d(featured: true, photo: 'https://example.com/p.jpg'), onTap: () {}));
    expect(find.byKey(PhotoCircle.starKey), findsOneWidget);
    expect(find.byKey(PhotoCircle.photoKey), findsOneWidget);
    expect(find.textContaining('Featured'), findsNothing);
    await _pump(t, WayDriverRow(driver: _d(), onTap: () {}));
    expect(find.byKey(PhotoCircle.starKey), findsNothing);
    expect(find.byKey(PhotoCircle.photoKey), findsNothing);
    expect(t.widget<TaxiArtTile>(find.byType(TaxiArtTile)).art, ListingArt.forVehicle('Sedan'));
  });

  testWidgets('group fare and unit text unchanged', (t) async {
    await _pump(t, WayDriverRow(driver: _d(), people: 8, onTap: () {}));
    expect(find.text('₹3,000'), findsOneWidget);
    expect(find.textContaining('to Nainital · 2 cars'), findsOneWidget);
  });

  for (final w in [320.0, 360.0, 411.0]) {
    for (final s in [1.0, 1.3]) {
      testWidgets('fits at ${w.toInt()} @$s', (t) async {
        await _pump(
          t,
          Column(children: [
            WayDriverRow(driver: _d(featured: true), people: 8, noReply: true, bestReason: 'Cheapest for 8 people', onTap: () {}, onCall: () {}, onShortlist: () {}, shortlisted: true),
            WayDriverRow(driver: _d(vehicle: 'Tempo Traveller'), onTap: () {}, onCall: () {}),
          ]),
          width: w,
          scale: s,
        );
        expect(t.takeException(), isNull);
      });
    }
  }
}
