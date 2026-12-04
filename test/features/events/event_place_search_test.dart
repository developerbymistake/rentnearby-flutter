import 'dart:async';

import 'package:bakhli/features/events/event_location_gate.dart';
import 'package:bakhli/features/events/event_place_search.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_places.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../outings/create/create_test_kit.dart';

const center = GeoPoint(latitude: 29.3919, longitude: 79.4542);

List<EventPlaceCandidate> many(int n) =>
    [for (var i = 0; i < n; i++) EventPlaceCandidate(name: 'Lake view $i', detail: 'Nainital', spotId: 'l$i', latitude: 29.39, longitude: 79.45)];

void main() {
  group('E2 search budget (RC-3)', () {
    test('no Photon call with 5 or more local hits, or a query under 2 characters', () async {
      var calls = 0;
      final s = EventPlaceSearch(spots: (_) async => many(6), photon: (q, _) async {
        calls++;
        return const [];
      });
      final local = await s.spots(1);
      final r = await s.search('lake', local: local, cityKey: 1, center: center);
      expect(r.local, hasLength(6));
      expect(calls, 0);
      await s.search('a', local: spots, cityKey: 1, center: center);
      expect(calls, 0);
      await s.search('zq', local: spots, cityKey: 1, center: center);
      expect(calls, 1, reason: 'two letters are enough (FIX-3)');
    });

    test('fewer local rows call Photon once; far rows and local duplicates are dropped; LRU answers the repeat', () async {
      var calls = 0;
      final s = EventPlaceSearch(photon: (q, _) async {
        calls++;
        return const [
          EventPlaceCandidate(name: 'Naini Lake', latitude: 29.39, longitude: 79.45),
          EventPlaceCandidate(name: 'Snow View Point', latitude: 29.40, longitude: 79.46),
          EventPlaceCandidate(name: 'Delhi Gate', latitude: 28.6, longitude: 77.2),
        ];
      });
      final r = await s.search('nai', local: spots, cityKey: 1, center: center);
      expect(calls, 1);
      expect(r.local.map((e) => e.name), contains('Naini Lake'));
      expect(r.remote.map((e) => e.name), ['Snow View Point']);
      final again = await s.search('Nai', local: spots, cityKey: 1, center: center);
      expect(calls, 1, reason: 'LRU hit');
      expect(again.remote.map((e) => e.name), ['Snow View Point']);
    });

    test('a newer query makes the older answer stale (cancel)', () async {
      final first = Completer<List<EventPlaceCandidate>>();
      var n = 0;
      final s = EventPlaceSearch(photon: (q, _) {
        n++;
        return n == 1 ? first.future : Future.value(const <EventPlaceCandidate>[]);
      });
      final a = s.search('snow', local: spots, cityKey: 1, center: center);
      final b = s.search('snow view', local: spots, cityKey: 1, center: center);
      first.complete(const [EventPlaceCandidate(name: 'Snow View Point', latitude: 29.4, longitude: 79.46)]);
      expect((await a).stale, isTrue);
      expect((await b).stale, isFalse);
      s.cancel();
    });

    test('three failures open the breaker for 60 s: local rows stay and the down line shows, no call', () async {
      var now = DateTime(2026, 12, 2, 10);
      var calls = 0;
      final s = EventPlaceSearch(clock: () => now, photon: (q, _) async {
        calls++;
        throw StateError('down');
      });
      for (final q in ['abc', 'abd', 'abe']) {
        final r = await s.search(q, local: spots, cityKey: 1, center: center);
        expect(r.down, isTrue);
      }
      expect(s.breakerOpenNow, isTrue);
      final r = await s.search('mall', local: spots, cityKey: 1, center: center);
      expect(calls, 3);
      expect(r.down, isTrue);
      expect(r.paused, isTrue, reason: 'the user is told search is paused, not just broken');
      expect(r.local.map((e) => e.name), ['Mall Road']);
      now = now.add(const Duration(seconds: 61));
      expect(s.breakerOpenNow, isFalse);
    });

    test('a slow Photon answer times out after 4 s and counts as a failure', () async {
      final s = EventPlaceSearch(photon: (q, _) => Completer<List<EventPlaceCandidate>>().future);
      final r = await s.search('snow', local: spots, cityKey: 1, center: center);
      expect(r.down, isTrue);
      expect(r.paused, isFalse);
    }, timeout: const Timeout(Duration(seconds: 15)));

    test('FIX-3: Photon rows that are all outside the city are not dropped silently: outsideOnly tells the user', () async {
      final s = EventPlaceSearch(photon: (q, _) async => const [EventPlaceCandidate(name: 'Haridwar Railway Station', latitude: 29.946, longitude: 78.153)]);
      final r = await s.search('haridwar', local: spots, cityKey: 1, center: center);
      expect(r.remote, isEmpty);
      expect(r.outsideOnly, isTrue);
      expect(r.down, isFalse);
      final none = EventPlaceSearch(photon: (q, _) async => const []);
      expect((await none.search('qqzz', local: spots, cityKey: 1, center: center)).outsideOnly, isFalse);
    });

    test('FIX-3: a cancelled call is stale and never counts toward the breaker', () async {
      var calls = 0;
      final s = EventPlaceSearch(photon: (q, _) async {
        calls++;
        throw DioException(requestOptions: RequestOptions(), type: DioExceptionType.cancel);
      });
      for (final q in ['abc', 'abd', 'abe', 'abf']) {
        expect((await s.search(q, local: spots, cityKey: 1, center: center)).stale, isTrue);
      }
      expect(calls, 4);
      expect(s.breakerOpenNow, isFalse);
    });

    test('Nearby = spots sorted by distance from the phone', () {
      final sorted = EventPlaceSearch.nearest(spots, const GeoPoint(latitude: 29.380, longitude: 79.463));
      expect(sorted.first.name, 'Tallital Boat Club');
    });
  });

  group('city spots page by page (20 per request), the whole city for search and Nearby', () {
    List<EventPlaceCandidate> page(int from, int n) => many(from + n).sublist(from);

    test('45 spots are read to the end, one request at a time, with the rows so far after each page; a second call asks nothing', () async {
      final asked = <String?>[];
      final parts = <int>[];
      final s = EventPlaceSearch(pages: (_, cursor) async {
        asked.add(cursor);
        final from = int.parse(cursor ?? '0');
        final n = from + 20 > 45 ? 45 - from : 20;
        return (items: page(from, n), nextCursor: from + n < 45 ? '${from + n}' : null, version: 'v1');
      });
      final both = await Future.wait([s.spots(1, onPart: (p) => parts.add(p.length)), s.spots(1)]);
      expect(asked, [null, '20', '40']);
      expect(parts, [20, 40]);
      expect(both.first, hasLength(45));
      expect(await s.spots(1), hasLength(45));
      expect(asked, hasLength(3));
    });

    test('a failed page is not a complete city: the next call continues from it', () async {
      final asked = <String?>[];
      var fail = true;
      final s = EventPlaceSearch(pages: (_, cursor) async {
        asked.add(cursor);
        if (cursor == null) return (items: page(0, 20), nextCursor: '20', version: 'v1');
        if (fail) {
          fail = false;
          throw StateError('offline');
        }
        return (items: page(20, 5), nextCursor: null, version: 'v1');
      });
      await expectLater(s.spots(1), throwsStateError);
      expect(await s.spots(1), hasLength(25));
      expect(asked, [null, '20', '20']);
    });

    test('a new version between pages starts again from page 1 once', () async {
      var round = 0;
      final asked = <String?>[];
      final s = EventPlaceSearch(pages: (_, cursor) async {
        asked.add(cursor);
        round++;
        if (cursor == null) return (items: page(0, 20), nextCursor: '20', version: round == 1 ? 'v1' : 'v2');
        return (items: page(20, 5), nextCursor: null, version: 'v2');
      });
      expect(await s.spots(1), hasLength(25));
      expect(asked, [null, '20', null, '20']);
    });
  });

  group('E1 location gate: the five states', () {
    EventLocationGate gate(FakeLocation l, {NearestCity? answer, OutingFailure? fail}) => EventLocationGate(
          device: l,
          nearest: (_) async => fail != null ? OutingErr<NearestCity>(fail) : OutingOk(answer ?? const NearestCity(available: true, withinGuard: true, city: OutingCity(key: 1, name: 'Nainital'))),
        );

    test('first visit stops at the intro; Allow asks once and resolves the city', () async {
      final l = FakeLocation(access0: LocationAccess.notAsked);
      expect((await gate(l).check(ask: false)).state, EventGateState.intro);
      expect(l.asked, 0);
      final out = await gate(l).check(ask: true);
      expect(l.asked, 1);
      expect(out.state, EventGateState.ready);
      expect(out.city!.name, 'Nainital');
      expect(out.point, isNotNull);
    });

    test('denied', () async {
      expect((await gate(FakeLocation(access0: LocationAccess.notAsked, afterAsk: LocationAccess.denied)).check(ask: true)).state, EventGateState.denied);
      expect((await gate(FakeLocation(access0: LocationAccess.denied)).check(ask: false)).state, EventGateState.denied);
    });

    test('service off', () async => expect((await gate(FakeLocation(service: false)).check(ask: false)).state, EventGateState.serviceOff));

    test('no fix', () async => expect((await gate(FakeLocation(point: null)).check(ask: false)).state, EventGateState.noFix));

    test('not open here (withinGuard false)', () async {
      expect((await gate(FakeLocation(), answer: const NearestCity(available: true, withinGuard: false)).check(ask: false)).state, EventGateState.notOpen);
    });

    test('try again (available false, 503, offline)', () async {
      expect((await gate(FakeLocation(), answer: const NearestCity(available: false, withinGuard: false)).check(ask: false)).state, EventGateState.tryAgain);
      expect((await gate(FakeLocation(), fail: const OutingUnavailable(OutingErrorTypes.cityCatalogUnavailable, 503)).check(ask: false)).state,
          EventGateState.tryAgain);
      expect((await gate(FakeLocation(), fail: const OutingOffline()).check(ask: false)).state, EventGateState.tryAgain);
    });
  });
}
