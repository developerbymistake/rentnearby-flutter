import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../outings/data/fake_outing_transport.dart';

Map<String, dynamic> _x(String name) => jsonDecode(File('test/features/explore/kit/samples/$name').readAsStringSync()) as Map<String, dynamic>;

void main() {
  late FakeOutingTransport t;
  late OutingRepository repo;
  var now = DateTime(2026, 12, 2, 10);

  setUp(() {
    now = DateTime(2026, 12, 2, 10);
    t = FakeOutingTransport();
    repo = OutingRepository(transport: t, cache: OutingCache(box: MemoryOutingBox(), currentUser: () => 'user-1', clock: () => now));
  });

  group('feed', () {
    test('an old call sends exactly today\'s query (no new key)', () async {
      t.when('GET', OutingPaths.feed, (_) => envelope(sample('trips_feed.json')));
      await repo.feed(kind: OutingKind.event, cityKey: 210000001, who: 'F', near: true, cursor: 'c1', limit: 20);
      expect(t.calls.single.params, {'kind': 'event', 'cityKey': 210000001, 'who': 'F', 'near': true, 'cursor': 'c1', 'limit': 20});
    });

    test('a bare call sends no parameter at all', () async {
      t.when('GET', OutingPaths.feed, (_) => envelope(sample('trips_feed.json')));
      await repo.feed();
      expect(t.calls.single.params, isEmpty);
    });

    test('kind all with sort, dates as yyyy-MM-dd and a city', () async {
      t.when('GET', OutingPaths.feed, (_) => envelope(_x('feed_all_page.json')));
      final r = await repo.feed(all: true, cityKey: 210000001, from: DateTime(2026, 12, 11, 15, 30), to: DateTime(2027, 1, 2), who: 'M');
      expect(t.calls.single.params, {'kind': 'all', 'cityKey': 210000001, 'who': 'M', 'from': '2026-12-11', 'to': '2027-01-02'});
      expect(r.valueOrNull!.items.length, 3);
    });

    test('trending: kind all + sort popular', () async {
      t.when('GET', OutingPaths.feed, (_) => envelope(_x('feed_all_page.json')));
      await repo.feed(all: true, sort: FeedSort.popular, limit: 30);
      expect(t.calls.single.params, {'kind': 'all', 'limit': 30, 'sort': 'popular'});
    });

    test('events of a district', () async {
      t.when('GET', OutingPaths.feed, (_) => envelope(_x('feed_all_page.json')));
      await repo.feed(kind: OutingKind.event, districtId: 'fdd36ed4-90b2-547c-a735-ba175ca0e511', cursor: 'n2');
      expect(t.calls.single.params, {'kind': 'event', 'cursor': 'n2', 'districtId': 'fdd36ed4-90b2-547c-a735-ba175ca0e511'});
    });
  });

  test('explore home: one GET on /trips/explore, no query, ETag revalidated after 30 s', () async {
    t.when('GET', OutingPaths.explore, (c) {
      if (c.ifNoneMatch == 'W/"e1"') return const OutingWire(status: 304, body: {});
      return OutingWire(status: 200, body: envelope(_x('explore_home.json')), etag: 'W/"e1"');
    });
    final first = await repo.exploreHome();
    expect(first.valueOrNull!.travellers.length, 4);
    expect(t.calls.single.params, isNull);
    await repo.exploreHome();
    expect(t.calls.length, 1, reason: 'fresh copy answers');
    now = now.add(const Duration(seconds: 31));
    final again = await repo.exploreHome();
    expect(t.calls.last.ifNoneMatch, 'W/"e1"');
    expect(again.valueOrNull!.destinations.length, 2);
  });

  test('destinations with a limit', () async {
    t.when('GET', OutingPaths.destinations, (_) => envelope(_x('destinations.json')));
    final r = await repo.destinations(limit: 30);
    expect(t.calls.single.params, {'limit': 30});
    expect(r.valueOrNull!.first.name, 'Nainital');
  });

  group('people going', () {
    test('free call: city and dates only', () async {
      t.when('GET', OutingPaths.people, (_) => envelope(_x('people_going_free.json')));
      final r = await repo.peopleGoing(cityKey: 210000001, from: DateTime(2026, 12, 11), to: DateTime(2026, 12, 26));
      expect(t.calls.single.params, {'cityKey': 210000001, 'from': '2026-12-11', 'to': '2026-12-26'});
      expect(r.valueOrNull!.lockedCount, 6);
    });

    test('advanced filters', () async {
      t.when('GET', OutingPaths.people, (_) => envelope(_x('people_going_open.json')));
      await repo.peopleGoing(cityKey: 7, sort: PeopleSort.distance, active: PeopleActive.week, gender: PeopleGender.female, ageMin: 20, ageMax: 35);
      expect(t.calls.single.params, {'cityKey': 7, 'sort': 'distance', 'active': 'week', 'gender': 'F', 'ageMin': 20, 'ageMax': 35});
    });

    test('403 peopleSearch maps to PlusRequired with its feature', () async {
      t.when('GET', OutingPaths.people, (c) => throw refusal(c.path, 403, 'PlusRequired', _x('error_PlusRequired_peopleSearch.json')['data']));
      final r = await repo.peopleGoing(cityKey: 7, gender: PeopleGender.male);
      final f = r.failureOrNull;
      expect(f, isA<OutingPlusRequired>());
      expect((f! as OutingPlusRequired).data.feature, 'peopleSearch');
      expect((f as OutingPlusRequired).data.canUpgrade, isTrue);
    });
  });

  group('happening', () {
    test('own district: no query', () async {
      t.when('GET', OutingPaths.happening, (_) => envelope(_x('happening_open.json')));
      final r = await repo.happening();
      expect(t.calls.single.params, isEmpty);
      expect(r.valueOrNull!.district!.name, 'Nainital');
    });

    test('teleport sends the city key', () async {
      t.when('GET', OutingPaths.happening, (_) => envelope(_x('happening_teleport.json')));
      final r = await repo.happening(cityKey: 210000042);
      expect(t.calls.single.params, {'cityKey': 210000042});
      expect(r.valueOrNull!.own, isFalse);
    });

    test('409 LocationRequired keeps its type', () async {
      t.when('GET', OutingPaths.happening, (c) => throw refusal(c.path, 409, 'LocationRequired'));
      final f = (await repo.happening()).failureOrNull;
      expect(f!.type, OutingErrorTypes.locationRequired);
      expect(f.status, 409);
    });

    test('403 travelMode on a teleport', () async {
      t.when('GET', OutingPaths.happening, (c) => throw refusal(c.path, 403, 'PlusRequired', _x('error_PlusRequired_travelMode.json')['data']));
      final f = (await repo.happening(cityKey: 9)).failureOrNull;
      expect((f! as OutingPlusRequired).data.feature, 'travelMode');
    });
  });

  group('people near', () {
    test('page with cursor and limit', () async {
      t.when('GET', OutingPaths.peopleNear, (_) => envelope(_x('people_near_page.json')));
      final r = await repo.peopleNear(cityKey: 5, cursor: 'c2', limit: 20);
      expect(t.calls.single.params, {'cityKey': 5, 'cursor': 'c2', 'limit': 20});
      expect(r.valueOrNull!.items.first, isA<PersonCard>());
    });

    test('403 nearMe and 429 keep the shared mapping', () async {
      t.when('GET', OutingPaths.peopleNear, (c) => throw refusal(c.path, 403, 'PlusRequired', _x('error_PlusRequired_nearMe.json')['data']));
      expect(((await repo.peopleNear()).failureOrNull! as OutingPlusRequired).data.feature, 'nearMe');
      t.when('GET', OutingPaths.peopleNear, (c) => throw refusal(c.path, 429, 'TooManyRequests'));
      expect((await repo.peopleNear(cursor: 'x')).failureOrNull, isA<OutingRateLimited>());
    });
  });

  test('the new paths live on the /trips group', () {
    expect(
      [OutingPaths.explore, OutingPaths.destinations, OutingPaths.happening, OutingPaths.people, OutingPaths.peopleNear],
      ['/trips/explore', '/trips/destinations', '/trips/happening', '/trips/people', '/trips/people/near'],
    );
  });
}
