import 'package:bakhli/features/outings/create/outing_draft.dart';
import 'package:bakhli/features/outings/create/similar/similar_rules.dart';
import 'package:bakhli/features/outings/create/similar/similar_strings.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'similar_test_kit.dart';

final _now = DateTime(2026, 12, 2, 10);

OutingDraft _plan() => OutingDraft.fresh(OutingKind.plan, clientTripId: 'x').copyWith(city: simCity);

void main() {
  group('queryOf: the same city and dates as the search screen', () {
    test('exact plan = its range', () {
      final q = SimilarRules.queryOf(_plan().copyWith(dateMode: OutingDateMode.exact, start: DateTime(2026, 12, 6), end: DateTime(2026, 12, 8)), _now)!;
      expect((q.cityKey, q.from, q.to, q.kind), (simCity.key, DateTime(2026, 12, 6), DateTime(2026, 12, 8), OutingKind.plan));
      expect(q.cityName, 'Nainital');
    });

    test('rough plan = today to today + N months', () {
      final q = SimilarRules.queryOf(_plan().copyWith(dateMode: OutingDateMode.rough, months: 2), _now)!;
      expect((q.from, q.to), (DateTime(2026, 12, 2), DateTime(2027, 2, 2)));
    });

    test('rough plan of 6 months stays inside the 366 day span', () {
      final q = SimilarRules.queryOf(_plan().copyWith(dateMode: OutingDateMode.rough, months: 6), _now)!;
      expect(q.to.difference(q.from).inDays, lessThanOrEqualTo(366));
    });

    test('event = its one day', () {
      final d = OutingDraft.fresh(OutingKind.event, clientTripId: 'x').copyWith(city: simCity, eventDate: DateTime(2026, 12, 7), eventMinutes: 18 * 60);
      final q = SimilarRules.queryOf(d, _now)!;
      expect((q.from, q.to, q.kind), (DateTime(2026, 12, 7), DateTime(2026, 12, 7), OutingKind.event));
    });

    test('a start in the past is clamped to today (the server refuses from < today - 1)', () {
      final q = SimilarRules.queryOf(_plan().copyWith(dateMode: OutingDateMode.exact, start: DateTime(2026, 11, 30), end: DateTime(2026, 12, 4)), _now)!;
      expect(q.from, DateTime(2026, 12, 2));
    });

    test('no city, no dates or a range wholly in the past = no query', () {
      expect(SimilarRules.queryOf(OutingDraft.fresh(OutingKind.plan, clientTripId: 'x'), _now), isNull);
      expect(SimilarRules.queryOf(_plan().copyWith(dateMode: OutingDateMode.exact), _now), isNull);
      expect(SimilarRules.queryOf(OutingDraft.fresh(OutingKind.event, clientTripId: 'x').copyWith(city: simCity), _now), isNull);
      expect(SimilarRules.queryOf(_plan().copyWith(dateMode: OutingDateMode.exact, start: DateTime(2026, 11, 20), end: DateTime(2026, 11, 22)), _now), isNull);
    });

    test('the key changes with the city or the dates (checked again), not otherwise', () {
      final a = SimilarRules.queryOf(_plan().copyWith(dateMode: OutingDateMode.exact, start: DateTime(2026, 12, 6), end: DateTime(2026, 12, 8)), _now)!;
      final b = SimilarRules.queryOf(_plan().copyWith(dateMode: OutingDateMode.exact, start: DateTime(2026, 12, 6), end: DateTime(2026, 12, 8), title: 'x'), _now)!;
      final c = SimilarRules.queryOf(_plan().copyWith(dateMode: OutingDateMode.exact, start: DateTime(2026, 12, 6), end: DateTime(2026, 12, 9)), _now)!;
      expect(a.key, b.key);
      expect(a.key, isNot(c.key));
    });
  });

  group('joinable: only what the traveller can ask to join now (never shown box)', () {
    test('a public plan with seats and myState none is kept', () {
      expect(SimilarRules.joinable([simOuting('a')], OutingKind.plan).map((o) => o.tripId), ['a']);
    });

    test("a friend's plan (the server sends it only to a friend) is kept", () {
      expect(SimilarRules.joinable([simOuting('f', visibility: 'friends')], OutingKind.plan).map((o) => o.tripId), ['f']);
    });

    final never = <String, Outing>{
      'own plan': simOuting('own', myState: 'owner'),
      'already a member': simOuting('m', myState: 'member'),
      'invited': simOuting('i', myState: 'invited'),
      'request waiting': simOuting('r', myState: 'requested'),
      'not open (gender, removed, declined, 50 requests)': simOuting('n', myState: 'notOpen'),
      'private (invite only)': simOuting('p', visibility: 'private'),
      'full': simOuting('full', seatsLeft: 0),
      'locked': simOuting('l', locked: true),
      'read only (locked, hidden, completed)': simOuting('ro', readOnly: true),
      'completed': simOuting('c', status: 'completed'),
      'an event in the plan sheet': simOuting('e', kind: 'event'),
    };
    for (final e in never.entries) {
      test('never: ${e.key}', () => expect(SimilarRules.joinable([e.value], OutingKind.plan), isEmpty));
    }

    test('a plan in the event sheet is dropped, events kept', () {
      expect(SimilarRules.joinable([simOuting('p'), simOuting('e', kind: 'event')], OutingKind.event).map((o) => o.tripId), ['e']);
    });

    test('server order is kept (soonest first) and duplicates are dropped', () {
      expect(SimilarRules.joinable([simOuting('b'), simOuting('a'), simOuting('b')], OutingKind.plan).map((o) => o.tripId), ['b', 'a']);
    });
  });

  test('copy: Hopsiko words with the kind word', () {
    expect(SimilarStrings.title(OutingKind.plan, 'Nainital'), 'Plans already exist for Nainital');
    expect(SimilarStrings.title(OutingKind.event, 'Nainital'), 'Events already exist for Nainital');
    expect(SimilarStrings.sub(OutingKind.plan), 'You can join one instead of creating a new plan, if you prefer.');
    expect(SimilarStrings.sub(OutingKind.event), 'You can join one instead of creating a new event, if you prefer.');
  });
}
