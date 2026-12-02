import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/trip/models/taxi_request_models.dart';
import 'package:bakhli/features/trip/utils/taxi_request_form.dart';
import 'package:bakhli/features/trip/widgets/taxi_request/taxi_dates_strings.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _sample(String name) =>
    jsonDecode(File('test/features/taxi_request/samples/$name').readAsStringSync()) as Map<String, dynamic>;

// Event shape of 07 3.2: kind event, no drop list, eventAt in UTC, the event place, dateFrom = dateTo = the event day.
TaxiPickupPlaces eventPlaces({String eventAt = '2026-12-07T12:30:00Z'}) => TaxiPickupPlaces.fromJson({
      ..._sample('pickup_places.json'),
      'kind': 'event',
      'dateFrom': '2026-12-07',
      'dateTo': '2026-12-07',
      'eventAt': eventAt,
      'eventPlace': 'Tallital Boat Club',
      'drop': <Object>[],
      'placesCount': 0,
    });

void main() {
  final now = DateTime.utc(2026, 12, 6, 9);

  test('the event shape parses: kind, time, place; no trip dates for sightseeing', () {
    final p = eventPlaces();
    expect(p.isEvent, isTrue);
    expect(p.eventPlace, 'Tallital Boat Club');
    expect(p.eventAt, DateTime.utc(2026, 12, 7, 12, 30));
    expect(p.tripDates, isEmpty);
  });

  test('an event asks only pickup and car: no sightseeing, no drop, the body has pickup and seats only (E12, E13)', () {
    final f = TaxiRequestForm.initial(places: eventPlaces(), today: DateTime(2026, 12, 6));
    expect(f.isEvent, isTrue);
    expect(f.sightseeingActive, isFalse);
    expect(f.dropOn, isFalse);
    expect(f.setSightseeingOn(true).sightseeingOn, isFalse);
    expect(f.toggleDate(DateTime(2026, 12, 7)).dates, isEmpty);
    final body = f.choosePickup(6377270).toBody('c1');
    expect(body.keys.toSet(), {'clientRequestId', 'pickup', 'seats'});
    expect(body['pickup'], {'on': true, 'cityKey': 6377270});
  });

  test('pickup No is an in-city ride: pickup off still sends (the server picks the city pool)', () {
    final f = TaxiRequestForm.initial(places: eventPlaces(), today: DateTime(2026, 12, 6)).setPickupOn(false);
    expect(f.blockAt(now), TaxiFormBlock.none);
    expect(f.toBody('c')['pickup'], {'on': false, 'cityKey': null});
  });

  test('EventTooSoon at 59 minutes, allowed at 60 (07 D9)', () {
    final at = DateTime.utc(2026, 12, 7, 12, 30);
    final f = TaxiRequestForm.initial(places: eventPlaces(), today: DateTime(2026, 12, 7)).setPickupOn(false);
    expect(f.blockAt(at.subtract(const Duration(minutes: 59))), TaxiFormBlock.eventTooSoon);
    expect(f.blockAt(at.subtract(const Duration(minutes: 60))), TaxiFormBlock.none);
  });

  test('summary words of E13: event place and the time', () {
    expect(TaxiDatesStrings.eventPlace('Tallital Boat Club'), 'Tallital Boat Club (event)');
    final at = DateTime(2026, 12, 7, 18);
    expect(TaxiDatesStrings.eventWhen(at), 'Dec 7, 6:00 PM');
  });

  test('a request of an event parses kind, eventAt and the event drop', () {
    final r = TaxiRequest.fromJson({
      ..._sample('taxi_request_collecting.json'),
      'kind': 'event',
      'eventAt': '2026-12-07T12:30:00Z',
      'sightseeingDates': <String>[],
      'drop': {'cityKey': 632970, 'name': 'Tallital Boat Club', 'sameAsPickup': false, 'eventPlace': true},
    });
    expect(r.isEvent, isTrue);
    expect(r.eventAtAt, DateTime.utc(2026, 12, 7, 12, 30));
    expect(r.drop!.eventPlace, isTrue);
    expect(r.sightseeingDays, isEmpty);
  });
}
