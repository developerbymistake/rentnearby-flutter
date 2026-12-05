import 'dart:async';

import 'package:bakhli/features/outings/create/outing_draft.dart';
import 'package:bakhli/features/outings/create/similar/similar_outings_check.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'similar_test_kit.dart';

final _now = DateTime(2026, 12, 2, 10);

OutingDraft _exact({int endDay = 8}) => OutingDraft.fresh(OutingKind.plan, clientTripId: 'x')
    .copyWith(city: simCity, dateMode: OutingDateMode.exact, start: DateTime(2026, 12, 6), end: DateTime(2026, 12, endDay));

late FakeOutingTransport t;
late SimilarOutingsCheck check;

void main() {
  setUp(() {
    t = FakeOutingTransport();
    check = SimilarOutingsCheck(
      repository: OutingRepository(transport: t, cache: OutingCache(box: MemoryOutingBox(), currentUser: () => 'u1')),
      wait: const Duration(milliseconds: 200),
    );
  });

  test('reuses GET /trips/feed?kind=all&cityKey&from&to&limit=20 (no new endpoint)', () async {
    t.when('GET', OutingPaths.feed, (_) => simPage(mockPlans));
    final found = await check.find(_exact(), _now);
    expect(t.calls.single.params, {'kind': 'all', 'cityKey': simCity.key, 'limit': 20, 'from': '2026-12-06', 'to': '2026-12-08'});
    expect(found!.items.map((o) => o.tripId), ['p1', 'p2', 'p3']);
    expect(found.query.cityName, 'Nainital');
  });

  test('the mixed answer is filtered: own, requested, full, invite-only, events are dropped; friends plans stay', () async {
    t.when('GET', OutingPaths.feed, (_) => simPage([
          simCard('own', myState: 'owner'),
          simCard('req', myState: 'requested'),
          simCard('full', seatsLeft: 0),
          simCard('fr', visibility: 'friends'),
          simCard('inv', visibility: 'private'),
          simCard('ev', kind: 'event'),
          simCard('ok'),
        ]));
    final found = await check.find(_exact(), _now);
    expect(found!.items.map((o) => o.tripId), ['fr', 'ok']);
  });

  test('no match = null (no sheet) and the same city and dates are not read again', () async {
    t.when('GET', OutingPaths.feed, (_) => simPage([simCard('own', myState: 'owner')]));
    expect(await check.find(_exact(), _now), isNull);
    expect(await check.find(_exact(), _now), isNull);
    expect(t.calls, hasLength(1));
  });

  test('shown once per city and dates; other dates check again', () async {
    t.when('GET', OutingPaths.feed, (_) => simPage(mockPlans));
    final first = await check.find(_exact(), _now);
    check.shown(first!.query);
    expect(await check.find(_exact(), _now), isNull);
    expect(await check.find(_exact(endDay: 9), _now), isNotNull);
    expect(t.calls, hasLength(2));
  });

  test('an answer that was never shown (Back while checking) is read again on the next Continue', () async {
    t.when('GET', OutingPaths.feed, (_) => simPage(mockPlans));
    expect(await check.find(_exact(), _now), isNotNull);
    expect(await check.find(_exact(), _now), isNotNull);
  });

  test('an error = null, no throw, and a later Continue may try again', () async {
    t.when('GET', OutingPaths.feed, (c) => throw refusal(c.path, 404, 'TripNotFound'));
    expect(await check.find(_exact(), _now), isNull);
    t.when('GET', OutingPaths.feed, (_) => simPage(mockPlans));
    expect(await check.find(_exact(), _now), isNotNull);
  });

  test('a slow answer is capped by the wait and shows nothing; checking goes back to false', () async {
    final slow = Completer<void>();
    t.when('GET', OutingPaths.feed, (_) async {
      await slow.future;
      return simPage(mockPlans);
    });
    final f = check.find(_exact(), _now);
    expect(check.checking.value, isTrue);
    expect(await f, isNull);
    expect(check.checking.value, isFalse);
    slow.complete();
  });

  test('the cap is 3 seconds by default', () {
    expect(SimilarOutingsCheck.defaultWait, const Duration(seconds: 3));
  });

  test('cancel (screen closed) drops a late answer', () async {
    final slow = Completer<void>();
    t.when('GET', OutingPaths.feed, (_) async {
      await slow.future;
      return simPage(mockPlans);
    });
    final f = check.find(_exact(), _now);
    check.cancel();
    slow.complete();
    expect(await f, isNull);
    expect(check.checking.value, isFalse);
  });

  test('a draft without city or dates sends nothing', () async {
    expect(await check.find(OutingDraft.fresh(OutingKind.plan, clientTripId: 'x'), _now), isNull);
    expect(t.calls, isEmpty);
  });
}
