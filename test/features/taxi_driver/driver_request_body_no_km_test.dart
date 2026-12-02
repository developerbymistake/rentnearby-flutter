import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/taxi/requests/models/driver_request_models.dart';
import 'package:bakhli/features/taxi/requests/strings/driver_request_detail_strings.dart';
import 'package:bakhli/features/taxi/requests/widgets/driver_request_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/real_phone.dart';

Map<String, dynamic> _sample(String name) =>
    jsonDecode(File('test/features/taxi_request/samples/$name').readAsStringSync()) as Map<String, dynamic>;

Widget _body(DriverOffer offer) => Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: DriverRequestBody(offer: offer)));

void main() {
  testWidgets('the driver sees dates, the city, the shared places, and never km or minutes (07 acceptance 1)', (tester) async {
    final offer = DriverOffer.fromJson(_sample('driver_offer_detail_selected.json'));
    await pumpPhone(tester, _body(offer));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining(' km'), findsNothing);
    expect(find.textContaining(' h '), findsNothing);
    expect(find.text(DriverRequestDetailStrings.taxiStays), findsNWidgets(3));
    expect(find.text(DriverRequestDetailStrings.ownPlan), findsOneWidget);
    expect(find.text('Naini Lake, Naina Devi Temple, Snow View Point, Mall Road'), findsOneWidget);
    expect(find.byKey(const ValueKey('request_day_4')), findsOneWidget);
  });

  testWidgets('an event: no day cards, the drop is the place with the start time', (tester) async {
    final json = _sample('driver_offer_detail_selected.json');
    json['trip'] = {
      ...json['trip'] as Map<String, dynamic>,
      'kind': 'event',
      'eventAt': '2026-12-07T12:30:00Z',
      'drop': {'name': 'Tallital Boat Club', 'sameAsPickup': false, 'date': '2026-12-07', 'time': '18:00', 'eventPlace': true},
      'days': <Object>[],
      'places': <Object>[],
    };
    final offer = DriverOffer.fromJson(json);
    expect(offer.trip!.isEvent, isTrue);
    await pumpPhone(tester, _body(offer));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('request_day_1')), findsNothing);
    expect(find.textContaining('Tallital Boat Club'), findsWidgets);
    expect(find.textContaining('6:00 PM'), findsOneWidget);
  });

  test('time12', () {
    expect(DriverRequestDetailStrings.time12('18:00'), '6:00 PM');
    expect(DriverRequestDetailStrings.time12('00:30'), '12:30 AM');
  });
}
