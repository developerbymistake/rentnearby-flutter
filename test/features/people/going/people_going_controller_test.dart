import 'dart:async';

import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/people/going/people_filters.dart';
import 'package:bakhli/features/people/going/people_going_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'people_kit.dart';

const _advanced = PeopleFilters(sort: PeopleSort.distance, active: PeopleActive.week, gender: PeopleGender.female, ageMin: 21, ageMax: 35);

void main() {
  late FakeOutingTransport t;
  late bool on;

  PeopleGoingController make() => PeopleGoingController(repository: repoWith(t), switchOn: () => on)..onInit();

  setUp(() {
    t = FakeOutingTransport();
    on = false;
  });

  tearDown(Get.reset);

  group('filters', () {
    test('defaults are never sent; slider ends mean no bound', () {
      expect(PeopleFilters.none.isEmpty, isTrue);
      expect(PeopleFilters.none.sortParam, isNull);
      final f = PeopleFilters.none.withAges(18, 60);
      expect(f.ageMin, isNull);
      expect(f.ageMax, isNull);
      expect(f.isEmpty, isTrue);
      final g = PeopleFilters.none.withAges(25, 40);
      expect((g.ageMin, g.ageMax), (25, 40));
      expect(g.ageValues, const RangeValues(25, 40));
      final h = PeopleFilters.none.withAges(50, 20);
      expect((h.ageMin, h.ageMax), (50, 50), reason: 'max never below min');
    });
  });

  test('free: no advanced value on the wire even with filters given; 2 open + locked count and no next page', () async {
    t.when('GET', OutingPaths.people, (_) => envelope(freePage()));
    final c = make();
    await c.show(cityKey: 210000001, range: DateTimeRange(start: DateTime(2026, 12, 11), end: DateTime(2026, 12, 26)), filters: _advanced);
    expect(t.calls.single.params, {'cityKey': 210000001, 'from': '2026-12-11', 'to': '2026-12-26'});
    expect(c.items.length, 2);
    expect(c.lockedCount.value, 6);
    expect(c.state.value, PeopleLoad.ready);
    expect(c.list.hasMore, isFalse);
    await c.list.loadMore();
    expect(t.calls.length, 1);
  });

  test('Plus: filters map to the query', () async {
    on = true;
    t.when('GET', OutingPaths.people, (_) => envelope(x('people_going_open.json')));
    final c = make();
    await c.show(cityKey: 7, filters: _advanced);
    expect(t.calls.single.params, {'cityKey': 7, 'sort': 'distance', 'active': 'week', 'gender': 'F', 'ageMin': 21, 'ageMax': 35});
    expect(c.lockedCount.value, 0);
  });

  test('a purchase (switch flips) reloads; an unchanged switch does not', () async {
    t.when('GET', OutingPaths.people, (_) => envelope(on ? goingPage(8) : goingPage(2, locked: 6)));
    final c = make();
    await c.show(cityKey: 7);
    expect(c.lockedCount.value, 6);
    c.limitsChanged();
    await Future<void>.delayed(Duration.zero);
    expect(t.calls.length, 1);
    on = true;
    c.limitsChanged();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(t.calls.length, 2);
    expect(c.items.length, 8);
    expect(c.lockedCount.value, 0);
  });

  test('a /social/me change drives the reload through the worker', () async {
    final me = installMe(peopleLimits());
    t.when('GET', OutingPaths.people, (_) => envelope(goingPage(4, locked: 2)));
    final c = PeopleGoingController(repository: repoWith(t))..onInit();
    await c.show(cityKey: 7);
    expect(t.calls.length, 1);
    me.set(peopleLimits(peopleSearch: true));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(t.calls.length, 2);
    c.onClose();
  });

  test('seq guard: a fast second apply wins over a slow first answer', () async {
    on = true;
    final first = Completer<void>();
    t.when('GET', OutingPaths.people, (call) async {
      if (call.params!['gender'] == 'M') {
        await first.future;
        return envelope(goingPage(2));
      }
      return envelope(goingPage(5));
    });
    final c = make();
    final a = c.show(cityKey: 7, filters: const PeopleFilters(gender: PeopleGender.male));
    final b = c.show(cityKey: 7, filters: const PeopleFilters(gender: PeopleGender.female));
    await b;
    first.complete();
    await a;
    expect(c.items.length, 5);
  });

  test('a new query clears the old cards; the same query keeps them', () async {
    t.when('GET', OutingPaths.people, (_) => envelope(goingPage(3)));
    final c = make();
    await c.show(cityKey: 7);
    expect(c.items.length, 3);
    final again = c.show(cityKey: 7);
    expect(c.items.length, 3);
    await again;
    expect(t.calls.length, 1, reason: 'same query, already loaded');
    final next = c.show(cityKey: 8);
    expect(c.items, isEmpty);
    await next;
  });

  test('empty answer = ready and empty', () async {
    t.when('GET', OutingPaths.people, (_) => envelope(goingPage(0)));
    final c = make();
    await c.show(cityKey: 7);
    expect(c.isEmpty, isTrue);
  });

  test('error then retry', () async {
    var fail = true;
    t.when('GET', OutingPaths.people, (call) => fail ? throw refusal(call.path, 500, 'X') : envelope(goingPage(2)));
    final c = make();
    await c.show(cityKey: 7);
    expect(c.state.value, PeopleLoad.failed);
    fail = false;
    await c.retry();
    expect(c.state.value, PeopleLoad.ready);
    expect(c.items.length, 2);
  });

  test('403 peopleSearch with stale filters: filters reset, gate shown, reload without filters', () async {
    on = true;
    t.when('GET', OutingPaths.people, (call) {
      if (call.params!.containsKey('gender')) throw refusal(call.path, 403, 'PlusRequired', x('error_PlusRequired_peopleSearch.json')['data']);
      return envelope(goingPage(4, locked: 3));
    });
    final c = make();
    var gates = 0;
    var resets = 0;
    c.onPlusRequired = (d) async {
      expect(d.feature, 'peopleSearch');
      gates++;
    };
    c.onFiltersReset = () => resets++;
    await c.show(cityKey: 7, filters: const PeopleFilters(gender: PeopleGender.male));
    expect(gates, 1);
    expect(resets, 1);
    expect(c.filters.isEmpty, isTrue);
    expect(t.calls.last.params, {'cityKey': 7});
    expect(c.items.length, 4);
  });

  group('paging', () {
    Future<void> wait() => Future<void>.delayed(const Duration(milliseconds: 10));

    test('45 people walk to the end, no repeat; next pages send the same query plus the cursor', () async {
      on = true;
      t.when('GET', OutingPaths.people, (call) => envelope(walkPage(call.params!['cursor'], goingPage)));
      final c = make();
      await c.show(cityKey: 7, filters: _advanced);
      await c.list.loadMore();
      await c.list.loadMore();
      expect(c.items.map((p) => p.userId).toSet().length, 45);
      expect(c.items.length, 45);
      expect(c.list.hasMore, isFalse);
      await c.list.loadMore();
      expect(t.calls.length, 3);
      expect(t.calls[2].params, {...t.calls[0].params!, 'cursor': 'c3'});
    });

    test('a changed filter or sort drops the rows and starts again without a cursor', () async {
      on = true;
      t.when('GET', OutingPaths.people, (call) => envelope(walkPage(call.params!['cursor'], goingPage)));
      final c = make();
      await c.show(cityKey: 7);
      await c.list.loadMore();
      expect(c.items.length, 40);
      final next = c.show(cityKey: 7, filters: const PeopleFilters(sort: PeopleSort.distance));
      expect(c.items, isEmpty);
      await next;
      expect(c.items.length, 20);
      expect(t.calls.last.params, {'cityKey': 7, 'sort': 'distance'});
    });

    test('a refresh during a next page wins', () async {
      on = true;
      t.when('GET', OutingPaths.people, (call) => envelope(walkPage(call.params!['cursor'], goingPage)));
      final c = make();
      await c.show(cityKey: 7);
      final more = c.list.loadMore();
      await c.retry();
      await more;
      expect(c.items.length, 20);
      expect(c.list.loadingMore.value, isFalse);
    });

    test('a next page refused after the plan ended: page 1 again as free, no Plus sheet over the scroll', () async {
      var down = false;
      on = true;
      t.when('GET', OutingPaths.people, (call) {
        if (call.params!.containsKey('cursor')) throw refusal(call.path, 403, 'PlusRequired', x('error_PlusRequired_peopleSearch.json')['data']);
        return envelope(down ? freePage() : goingPage(20, next: 'c2'));
      });
      final c = make();
      var gates = 0;
      c.onPlusRequired = (d) async => gates++;
      await c.show(cityKey: 7);
      down = true;
      await c.list.loadMore();
      await wait();
      expect(c.items.length, 2);
      expect(c.lockedCount.value, 6);
      expect(c.list.hasMore, isFalse);
      expect(c.state.value, PeopleLoad.ready);
      expect(t.calls.last.params, {'cityKey': 7});
      expect(gates, 0);
    });

    test('a failed next page keeps the rows and is asked again only by retry', () async {
      var fail = true;
      t.when('GET', OutingPaths.people, (call) {
        if (call.params!['cursor'] == null) return envelope(goingPage(20, next: 'c2'));
        if (fail) throw refusal(call.path, 500, 'X');
        return envelope(goingPage(5, offset: 20));
      });
      final c = make();
      await c.show(cityKey: 7);
      await c.list.loadMore();
      await wait();
      expect(c.items.length, 20);
      expect(c.list.moreFailed.value, isTrue);
      expect(c.state.value, PeopleLoad.ready);
      final calls = t.calls.length;
      await c.list.loadMore();
      expect(t.calls.length, calls);
      fail = false;
      await c.list.retryMore();
      expect(c.items.length, 25);
    });
  });

  test('the going model carries no trip id', () {
    final j = x('people_going_free.json');
    for (final item in j['items'] as List) {
      expect((item as Map).containsKey('tripId'), isFalse);
    }
    final p = PeopleGoing.fromJson(j).items.first;
    expect(p.when, isNotNull);
  });
}
