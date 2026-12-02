import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/trip/models/taxi_request_models.dart';
import 'package:bakhli/features/trip/utils/taxi_request_form.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _sample(String name) =>
    jsonDecode(File('test/features/taxi_request/samples/$name').readAsStringSync()) as Map<String, dynamic>;

// pickup_places.json: Nainital, Dec 18 - Dec 21 (4 trip dates), hubs Kathgodam 6377270 and Haldwani 2552100, 4 places.
TaxiPickupPlaces _places([Map<String, dynamic> change = const {}]) => TaxiPickupPlaces.fromJson({..._sample('pickup_places.json'), ...change});

final _dec17 = DateTime(2026, 12, 17);
final _dec19 = DateTime(2026, 12, 19);

TaxiRequestForm _form({DateTime? today, Map<String, dynamic> change = const {}}) => TaxiRequestForm.initial(places: _places(change), today: today ?? _dec17);

DateTime _d(int day) => DateTime(2026, 12, day);

void main() {
  group('trip dates come from the plan (07 D2, D3)', () {
    test('every date from the arrival to the leaving day, both inclusive', () {
      expect(_places().tripDates, [_d(18), _d(19), _d(20), _d(21)]);
    });

    test('before the trip every date is picked, pickup on the arrival day and drop on the leaving day', () {
      final f = _form();
      expect(f.sightseeingDates, [_d(18), _d(19), _d(20), _d(21)]);
      expect(f.pickupOn, isTrue);
      expect(f.dropOn, isTrue);
      expect(f.pickupDate, _d(18));
      expect(f.dropDate, _d(21));
      expect(f.sharePlaces, isTrue, reason: 'case B: places exist, the switch starts on');
    });

    test('a started trip: past dates are off and cannot be picked, the past pickup day turns pickup off', () {
      final f = _form(today: _dec19);
      expect(f.isPast(_d(18)), isTrue);
      expect(f.sightseeingDates, [_d(19), _d(20), _d(21)]);
      expect(f.pickupPast, isTrue);
      expect(f.pickupOn, isFalse);
      expect(f.setPickupOn(true).pickupOn, isFalse);
      expect(f.toggleDate(_d(18)).sightseeingDates, [_d(19), _d(20), _d(21)]);
      expect(f.toggleDate(_d(19)).sightseeingDates, [_d(20), _d(21)]);
    });

    test('a date outside the trip is ignored; at most 6 sightseeing dates', () {
      final f = _form();
      expect(f.toggleDate(_d(25)).dates, f.dates);
      final long = TaxiRequestForm.initial(places: _places({'dateFrom': '2026-12-18', 'dateTo': '2026-12-25'}), today: _dec17);
      expect(long.tripDates.length, 8);
      expect(long.dates.length, TaxiRequestForm.maxSightseeingDates);
      expect(long.toggleDate(_d(25)).dates.length, TaxiRequestForm.maxSightseeingDates);
    });
  });

  group('body by dates (07 3.3)', () {
    test('plan body sends ISO dates, sharePlaces, no day numbers, no dayStats', () {
      final body = _form().choosePickup(6377270).toBody('c1');
      expect(body['sightseeing'], {
        'on': true,
        'dates': ['2026-12-18', '2026-12-19', '2026-12-20', '2026-12-21'],
      });
      expect(body['pickup'], {'on': true, 'cityKey': 6377270});
      expect(body['drop'], {'on': true, 'sameAsPickup': true, 'cityKey': null});
      expect(body['sharePlaces'], isTrue);
      expect(body.containsKey('dayStats'), isFalse);
      expect(jsonEncode(body).contains('"days"'), isFalse);
    });

    test('the body equals the contract sample taxi_request_create.json', () {
      final sample = _sample('taxi_request_create.json');
      final f = _form().choosePickup(6377270).toggleDate(_d(20)).setSeats(4);
      expect(f.toBody(sample['clientRequestId'] as String), sample);
    });

    test('share switch off sends sharePlaces false; no places cannot be switched on', () {
      expect(_form().setSharePlaces(false).choosePickup(6377270).toBody('c')['sharePlaces'], isFalse);
      final none = _form(change: {'placesCount': 0});
      expect(none.sharePlaces, isFalse);
      expect(none.setSharePlaces(true).sharePlaces, isFalse);
    });

    test('no sightseeing taxi sends on:false and an empty dates list', () {
      final body = _form().choosePickup(6377270).setSightseeingOn(false).toBody('c');
      expect(body['sightseeing'], {'on': false, 'dates': <String>[]});
    });

    test('no sightseeing taxi clears the dates; a tap after it picks only the tapped date (V-TS-4)', () {
      final kept = _form().toggleDate(_d(20)).toggleDate(_d(21));
      expect(kept.sightseeingDates, [_d(18), _d(19)]);
      final off = kept.setSightseeingOn(false);
      expect(off.dates, isEmpty);
      final tapped = off.toggleDate(_d(18));
      expect(tapped.sightseeingOn, isTrue);
      expect(tapped.sightseeingDates, [_d(18)]);
      expect(tapped.choosePickup(6377270).toBody('c')['sightseeing'], {
        'on': true,
        'dates': ['2026-12-18'],
      });
    });

    test('a toggle while off starts from an empty set even if dates were kept', () {
      final stale = TaxiRequestForm(
        places: _places(),
        tripDates: _places().tripDates,
        pickupOn: true,
        sightseeingOn: false,
        dropOn: true,
        pickupCityKey: null,
        dropSame: true,
        dropCityKey: null,
        dates: {_d(18), _d(19)},
        seats: 4,
        today: _dec17,
      );
      expect(stale.toggleDate(_d(18)).sightseeingDates, [_d(18)]);
    });

    test('another drop hub', () {
      final body = _form().setPickupOn(false).setSightseeingOn(false).chooseDrop(2552100).toBody('c');
      expect(body['drop'], {'on': true, 'sameAsPickup': false, 'cityKey': 2552100});
    });
  });

  group('blocks', () {
    test('pickup on without a hub blocks; every section off blocks', () {
      final now = DateTime.utc(2026, 12, 17);
      expect(_form().blockAt(now), TaxiFormBlock.pickupMissing);
      expect(_form().choosePickup(6377270).blockAt(now), TaxiFormBlock.none);
      expect(_form().setPickupOn(false).setSightseeingOn(false).setDropOn(false).blockAt(now), TaxiFormBlock.noSection);
    });

    test('seats follow the travellers and the server seat options', () {
      final f = _form(change: {'travellers': 5, 'suggestedSeats': 6});
      expect(f.seats, 6);
      expect(f.seatEnabled(4), isFalse);
      expect(f.setSeats(4).seats, 6);
      expect(f.setSeats(7).seats, 7);
    });

    test('carryFrom keeps the choices on a reload of the same trip', () {
      final old = _form().choosePickup(2552100).toggleDate(_d(19)).setSharePlaces(false);
      final next = _form().carryFrom(old);
      expect(next.pickupCityKey, 2552100);
      expect(next.dates, old.dates);
      expect(next.sharePlaces, isFalse);
    });
  });
}
