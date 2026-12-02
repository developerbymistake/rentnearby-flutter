import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/trip/models/taxi_request_models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _sample(String name) =>
    jsonDecode(File('test/features/taxi_request/samples/$name').readAsStringSync()) as Map<String, dynamic>;

void main() {
  const snapshots = [
    'taxi_request_finding.json',
    'taxi_request_waiting.json',
    'taxi_request_no_reply.json',
    'taxi_request_collecting.json',
    'taxi_request_selected.json',
    'taxi_request_booked.json',
    'taxi_request_in_progress.json',
    'taxi_request_rate.json',
    'taxi_request_busy.json',
  ];

  for (final name in snapshots) {
    test('snapshot_round_trip_$name', () {
      final json = _sample(name);
      final model = TaxiRequest.fromJson(json);
      expect(jsonDecode(jsonEncode(model.toJson())), json);
      expect(model.view, isNot(RequestView.unknown));
      expect(model.state, isNot(RequestState.unknown));
    });
  }

  test('snapshot_fields_are_typed', () {
    final r = TaxiRequest.fromJson(_sample('taxi_request_in_progress.json'));
    expect(r.state, RequestState.inProgress);
    expect(r.view, RequestView.inProgress);
    expect(r.booking!.state, BookingState.inProgress);
    expect(r.booking!.canEnd, isTrue);
    expect(r.drivers.single.state, OfferState.confirmed);
    expect(r.drivers.single.ratingAverage, 4.8);
    expect(r.from, DateTime(2026, 12, 18));
    expect(TaxiRequest.fromJson(_sample('taxi_request_busy.json')).endReason, RequestEndReason.allDriversBusy);
    expect(TaxiRequest.fromJson(_sample('taxi_request_rate.json')).drivers.single.phone, isNull);
  });

  test('pickup_places_parses_and_round_trips', () {
    final json = _sample('pickup_places.json');
    final p = TaxiPickupPlaces.fromJson(json);
    expect(p.paused, isFalse);
    expect(p.city.name, 'Nainital');
    expect(p.kind, TaxiTripKind.plan);
    expect(p.dateFrom, DateTime(2026, 12, 18));
    expect(p.dateTo, DateTime(2026, 12, 21));
    expect(p.placesCount, 4);
    expect(p.seatOptions, [4, 6, 7, 12]);
    expect(p.pickup.map((e) => e.name), ['Kathgodam', 'Haldwani']);
    expect(p.drop.last.drivers, 9);
    expect(p.suggestedSeats, 4);
    expect(p.pickupByKey(2552100)!.name, 'Haldwani');
    expect(p.pickupByKey(1), isNull);
    expect(jsonDecode(jsonEncode(p.toJson())), json);
  });

  test('request_on_dates_has_no_day_numbers', () {
    final r = TaxiRequest.fromJson(_sample('taxi_request_collecting.json'));
    expect(r.kind, TaxiTripKind.plan);
    expect(r.sightseeingDates, ['2026-12-18', '2026-12-19', '2026-12-21']);
    expect(r.sightseeingDays, [DateTime(2026, 12, 18), DateTime(2026, 12, 19), DateTime(2026, 12, 21)]);
    expect(r.placesShared, 4);
    expect(r.drop!.eventPlace, isFalse);
    expect(r.toJson().containsKey('sightseeingDays'), isFalse);
  });

  test('unknown_enum_text_becomes_unknown_and_keeps_raw', () {
    final json = _sample('taxi_request_finding.json')
      ..['state'] = 'Frozen'
      ..['view'] = 'Sparkling'
      ..['endReason'] = 'Mystery';
    final r = TaxiRequest.fromJson(json);
    expect(r.state, RequestState.unknown);
    expect(r.view, RequestView.unknown);
    expect(r.endReason, RequestEndReason.unknown);
    expect(r.stateText, 'Frozen');
    expect(r.toJson()['view'], 'Sparkling');
    expect(OfferState.parse(null), OfferState.unknown);
    expect(BookingState.parse('x'), BookingState.unknown);
    expect(ReasonChip.parse('ChangedPlan'), ReasonChip.changedPlan);
  });

  test('seats_snap', () {
    expect(TaxiSeats.forTravellers(2), 4);
    expect(TaxiSeats.forTravellers(5), 6);
    expect(TaxiSeats.forTravellers(7), 7);
    expect(TaxiSeats.forTravellers(9), 12);
    expect(TaxiSeats.forTravellers(40), 12);
    expect(TaxiSeats.snap(6), 6);
    expect(TaxiSeats.snap(5), 6);
  });
}
