import 'package:bakhli/features/trip/models/trip_enquiry_model.dart';
import 'package:bakhli/features/trip/utils/trip_enquiry_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime.utc(2026, 11, 1);

  void expectInstant(DateTime actual, DateTime expectedUtc) {
    expect(actual.toUtc().isAtSameMomentAs(expectedUtc), isTrue, reason: 'got ${actual.toUtc()} want $expectedUtc');
  }

  group('enquiryExpiry', () {
    test('well before the trip: 72 h', () {
      final r = TripEnquiryRules.enquiryExpiry(start, start, DateTime.utc(2026, 10, 20, 6, 30));
      expectInstant(r.expiresAt, DateTime.utc(2026, 10, 23, 6, 30));
      expect(r.veryShortNotice, isFalse);
    });

    test('close to the trip: 12 h before start midnight IST', () {
      final r = TripEnquiryRules.enquiryExpiry(start, start, DateTime.utc(2026, 10, 31));
      expectInstant(r.expiresAt, DateTime.utc(2026, 10, 31, 6, 30));
      expect(r.veryShortNotice, isFalse);
    });

    test('floor of 2 h applies when the limit is already past', () {
      final r = TripEnquiryRules.enquiryExpiry(start, start, DateTime.utc(2026, 10, 31, 12));
      expectInstant(r.expiresAt, DateTime.utc(2026, 10, 31, 14));
      expect(r.veryShortNotice, isTrue);
    });

    test('on the first IST day the check-in is the reference', () {
      final r = TripEnquiryRules.enquiryExpiry(start, start, DateTime.utc(2026, 10, 31, 19));
      expectInstant(r.expiresAt, DateTime.utc(2026, 10, 31, 21));
      expect(r.veryShortNotice, isTrue);
    });

    test('during the trip the check-in night is the reference', () {
      final r = TripEnquiryRules.enquiryExpiry(start, DateTime.utc(2026, 11, 3), DateTime.utc(2026, 11, 2));
      expectInstant(r.expiresAt, DateTime.utc(2026, 11, 2, 6, 30));
      expect(r.veryShortNotice, isFalse);
    });
  });

  group('isUrgent', () {
    test('exactly 72 h before start midnight IST is not urgent', () {
      expect(TripEnquiryRules.isUrgent(start, DateTime.utc(2026, 10, 28, 18, 30)), isFalse);
    });

    test('one minute later is urgent', () {
      expect(TripEnquiryRules.isUrgent(start, DateTime.utc(2026, 10, 28, 18, 31)), isTrue);
    });

    test('far away is not urgent', () {
      expect(TripEnquiryRules.isUrgent(start, DateTime.utc(2026, 10, 1)), isFalse);
    });
  });

  group('nights', () {
    test('nightDate is start plus day minus one', () {
      expect(TripEnquiryRules.nightDate(start, 1), DateTime(2026, 11, 1));
      expect(TripEnquiryRules.nightDate(start, 3), DateTime(2026, 11, 3));
    });

    test('overlap is half open', () {
      final d = (int n) => DateTime.utc(2026, 11, n);
      expect(TripEnquiryRules.nightsOverlap(d(1), d(3), d(2), d(4)), isTrue);
      expect(TripEnquiryRules.nightsOverlap(d(1), d(2), d(2), d(3)), isFalse);
      expect(TripEnquiryRules.nightsOverlap(d(1), d(5), d(2), d(3)), isTrue);
      expect(TripEnquiryRules.nightsOverlap(d(3), d(4), d(1), d(2)), isFalse);
    });

    test('nightsFor: one night, or every remaining night', () {
      expect(TripEnquiryRules.nightsFor(4, 1, false), 1);
      expect(TripEnquiryRules.nightsFor(4, 1, true), 4);
      expect(TripEnquiryRules.nightsFor(4, 2, true), 3);
      expect(TripEnquiryRules.nightsFor(4, 3, true), 2);
      expect(TripEnquiryRules.nightsFor(4, 4, true), 1);
      expect(TripEnquiryRules.nightsFor(1, 1, true), 1);
    });
  });

  group('outside the trip dates (one city, 07 3.8)', () {
    TripEnquiryModel stay(DateTime a, DateTime b) => TripEnquiryModel(
          id: 's',
          status: TripEnquiryStatuses.confirmedByBoth,
          checkIn: a,
          checkOut: b,
          context: const TripEnquiryContext(city: 'Nainital'),
        );
    final from = DateTime(2030, 11, 1);
    final to = DateTime(2030, 11, 4);

    test('nights inside [arrival, leaving day) are inside', () {
      expect(TripEnquiryRules.isOutsideTrip(stay(DateTime(2030, 11, 1), DateTime(2030, 11, 4)), from, to), isFalse);
      expect(TripEnquiryRules.isOutsideTrip(stay(DateTime(2030, 11, 3), DateTime(2030, 11, 4)), from, to), isFalse);
    });
    test('a night before the arrival or on the leaving day is outside', () {
      expect(TripEnquiryRules.isOutsideTrip(stay(DateTime(2030, 10, 31), DateTime(2030, 11, 1)), from, to), isTrue);
      expect(TripEnquiryRules.isOutsideTrip(stay(DateTime(2030, 11, 4), DateTime(2030, 11, 5)), from, to), isTrue);
    });
    test('no plan dates: never outside', () {
      expect(TripEnquiryRules.isOutsideTrip(stay(DateTime(2030, 10, 31), DateTime(2030, 11, 1)), null, to), isFalse);
    });
  });

  group('TripDatesRules.isStale', () {
    final today = DateTime(2026, 11, 7);
    test('past start with nothing open is stale', () {
      expect(TripDatesRules.isStale(DateTime(2026, 11, 1), today, false), isTrue);
    });
    test('past start with an open row is kept', () {
      expect(TripDatesRules.isStale(DateTime(2026, 11, 1), today, true), isFalse);
    });
    test('today, future and missing start are not stale', () {
      expect(TripDatesRules.isStale(today, today, false), isFalse);
      expect(TripDatesRules.isStale(DateTime(2026, 12, 1), today, false), isFalse);
      expect(TripDatesRules.isStale(null, today, false), isFalse);
    });
  });

  group('TripEnquiryRules.contextStale (places, 07 3.8)', () {
    TripEnquiryModel row(List<String> places, {String status = TripEnquiryStatuses.asked, String kind = TripEnquiryKinds.stay}) =>
        TripEnquiryModel(id: 'e', kind: kind, status: status, context: TripEnquiryContext(places: places));

    test('the same places are not stale', () {
      expect(TripEnquiryRules.contextStale(row(['A', 'B']), ['A', 'B']), isFalse);
    });
    test('a moved, added or removed place is stale', () {
      expect(TripEnquiryRules.contextStale(row(['A', 'B']), ['B', 'A']), isTrue);
      expect(TripEnquiryRules.contextStale(row(['A']), ['A', 'C']), isTrue);
      expect(TripEnquiryRules.contextStale(row(['A', 'B']), ['A']), isTrue);
    });
    test('closed rows and taxis are never stale', () {
      expect(TripEnquiryRules.contextStale(row(['A'], status: TripEnquiryStatuses.declined), ['B']), isFalse);
      expect(TripEnquiryRules.contextStale(row(['A'], kind: TripEnquiryKinds.taxi), ['B']), isFalse);
    });
  });
}
