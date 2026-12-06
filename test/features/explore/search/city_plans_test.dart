import 'dart:async';

import 'package:bakhli/config/paging_strings.dart';
import 'package:bakhli/features/explore/explore_nav.dart';
import 'package:bakhli/features/explore/search/city_plans_controller.dart';
import 'package:bakhli/features/explore/search/city_plans_screen.dart';
import 'package:bakhli/features/explore/search/plans_results_tab.dart';
import 'package:bakhli/features/explore/search/search_strings.dart';
import 'package:bakhli/features/outings/controllers/outing_feed_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/real_phone.dart';
import 'search_test_kit.dart';

Map<String, dynamic> page(List<String> ids, {String? next, String kind = 'plan'}) => envelope({
      'items': [for (final id in ids) cardJson(id, kind: kind, title: 'Plan $id', myState: 'none')],
      'nextCursor': next,
    });

late FakeOutingTransport t;
late OutingRepository repo;

/// The calls of the city's own list, and of "Near `<City>`".
List<RecordedCall> cityCalls() => [for (final c in t.calls) if (c.params!['around'] == null) c];
List<RecordedCall> nearCalls() => [for (final c in t.calls) if (c.params!['around'] == true) c];

void main() {
  setUp(() {
    t = FakeOutingTransport();
    repo = repoWith(t);
  });
  tearDown(Get.reset);

  group('controller', () {
    test('S7 query: kind all + the city, no dates, no join rule', () async {
      t.when('GET', OutingPaths.feed, (_) => page(['a']));
      final c = CityPlansController(cityKey: 210000001, repository: repo);
      await c.open();
      await pumpEventQueue();
      expect(cityCalls().single.params, {'kind': 'all', 'cityKey': 210000001, 'limit': CityPlansController.pageSize});
      expect(nearCalls().single.params, {'kind': 'all', 'cityKey': 210000001, 'around': true, 'limit': 20});
      expect(c.items.single.tripId, 'a');
      expect(c.state.value, FeedLoad.ready);
    });

    test('S8 query: dates as yyyy-MM-dd and who; a lone date is never sent', () async {
      t.when('GET', OutingPaths.feed, (_) => page(['a']));
      final c = CityPlansController(cityKey: 210000001, from: DateTime(2030, 12, 11), to: DateTime(2030, 12, 26), who: 'F', repository: repo);
      await c.open();
      await pumpEventQueue();
      expect(cityCalls().last.params, {'kind': 'all', 'cityKey': 210000001, 'who': 'F', 'limit': 20, 'from': '2030-12-11', 'to': '2030-12-26'});
      expect(nearCalls().last.params, {'kind': 'all', 'cityKey': 210000001, 'around': true, 'who': 'F', 'limit': 20, 'from': '2030-12-11', 'to': '2030-12-26'});
      await c.setQuery(cityKey: 210000001, from: DateTime(2030, 12, 11));
      await pumpEventQueue();
      expect(cityCalls().last.params!.containsKey('from'), isFalse);
      expect(nearCalls().last.params!.containsKey('from'), isFalse);
      expect(c.hasDates, isFalse);
    });

    test('keyset paging: the cursor goes on, duplicates are dropped, the end stops paging', () async {
      t.when('GET', OutingPaths.feed, (call) => call.params!['cursor'] == null ? page(['a', 'b'], next: 'c2') : page(['b', 'c']));
      final c = CityPlansController(cityKey: 1, repository: repo);
      await c.open();
      expect(c.hasMore, isTrue);
      expect(c.near.value, isNull, reason: 'the city list has not ended');
      await c.loadMore();
      expect(cityCalls().last.params!['cursor'], 'c2');
      expect(c.items.map((o) => o.tripId), ['a', 'b', 'c']);
      expect(c.hasMore, isFalse);
      await pumpEventQueue();
      await c.loadMore();
      expect(cityCalls().length, 2);
    });

    test('near: starts at the end of the city list, drops known plans, pages with its own cursor', () async {
      t.when('GET', OutingPaths.feed, (call) {
        if (call.params!['around'] != true) return page(['a']);
        return call.params!['cursor'] == null ? page(['a', 'n1'], next: 'n2') : page(['n1', 'n2']);
      });
      final c = CityPlansController(cityKey: 1, repository: repo);
      await c.open();
      await pumpEventQueue();
      expect(c.near.value!.items.map((o) => o.tripId), ['n1']);
      await c.loadMore();
      expect(nearCalls().last.params!['cursor'], 'n2');
      expect(c.near.value!.items.map((o) => o.tripId), ['n1', 'n2']);
      expect(c.near.value!.hasMore, isFalse);
      expect(c.items.map((o) => o.tripId), ['a']);
    });

    test('near restarts on a new query and on pull to refresh', () async {
      t.when('GET', OutingPaths.feed, (call) => page([call.params!['around'] == true ? 'n${call.params!['cityKey']}' : 'a']));
      final c = CityPlansController(cityKey: 1, repository: repo);
      await c.open();
      await pumpEventQueue();
      final first = c.near.value;
      await c.refresh();
      await pumpEventQueue();
      expect(c.near.value, isNot(same(first)));
      expect(nearCalls().length, 2, reason: 'a refresh asks past the cache');
      await c.setQuery(cityKey: 2);
      await pumpEventQueue();
      expect(c.near.value!.items.single.tripId, 'n2');
      expect(nearCalls().last.params!['cityKey'], 2);
    });

    test('a failed next city page keeps the cards, does not start near, and a retry goes on', () async {
      var fail = true;
      t.when('GET', OutingPaths.feed, (call) {
        if (call.params!['cursor'] == null) return page(call.params!['around'] == true ? [] : ['a'], next: call.params!['around'] == true ? null : 'c2');
        if (fail) throw refusal(call.path, 500, 'Boom');
        return page(['b']);
      });
      final c = CityPlansController(cityKey: 1, repository: repo);
      await c.open();
      await c.loadMore();
      expect(c.moreFailed.value, isTrue);
      expect(c.hasMore, isTrue);
      expect(c.near.value, isNull);
      final asked = t.calls.length;
      await c.loadMore();
      expect(t.calls.length, asked, reason: 'scrolling alone never asks again');
      fail = false;
      await c.retryMore();
      await pumpEventQueue();
      expect(c.items.map((o) => o.tripId), ['a', 'b']);
      expect(c.near.value, isNotNull);
    });

    test('a failed pull to refresh keeps the cards and where they page on from', () async {
      var down = false;
      t.when('GET', OutingPaths.feed, (call) {
        if (down) throw refusal(call.path, 500, 'Boom');
        if (call.params!['around'] == true) return page(['n']);
        return call.params!['cursor'] == null ? page(['a'], next: 'c2') : page(['b']);
      });
      final c = CityPlansController(cityKey: 1, repository: repo);
      await c.open();
      down = true;
      await c.refresh();
      expect(c.items.single.tripId, 'a');
      expect(c.state.value, FeedLoad.ready);
      expect(c.hasMore, isTrue);
      expect(c.near.value, isNull);
      down = false;
      await c.loadMore();
      await pumpEventQueue();
      expect(cityCalls().last.params!['cursor'], 'c2');
      expect(c.items.map((o) => o.tripId), ['a', 'b']);
      expect(c.near.value!.items.single.tripId, 'n', reason: 'near still starts after the city list');
    });

    test('empty pages with a cursor are followed at once, on page 1 and later', () async {
      t.when('GET', OutingPaths.feed, (call) {
        if (call.params!['around'] == true) return page([]);
        return switch (call.params!['cursor']) {
          null => page([], next: 'c2'),
          'c2' => page(['a'], next: 'c3'),
          'c3' => page(['a'], next: 'c4'),
          _ => page(['b']),
        };
      });
      final c = CityPlansController(cityKey: 1, repository: repo);
      await c.open();
      expect(c.items.map((o) => o.tripId), ['a']);
      await c.loadMore();
      expect(c.items.map((o) => o.tripId), ['a', 'b']);
      expect(cityCalls().map((x) => x.params!['cursor']), [null, 'c2', 'c3', 'c4']);
      expect(c.hasMore, isFalse);
    });

    test('a cursor equal to the one just sent ends the list', () async {
      t.when('GET', OutingPaths.feed, (call) => call.params!['around'] == true ? page([]) : page(['a'], next: 'c2'));
      final c = CityPlansController(cityKey: 1, repository: repo);
      await c.open();
      await c.loadMore();
      expect(c.hasMore, isFalse);
    });

    test('seq guard: a new query wins over a slow older answer', () async {
      final slow = Completer<void>();
      t.when('GET', OutingPaths.feed, (call) async {
        if (call.params!['cityKey'] == 1) await slow.future;
        return page([call.params!['cityKey'] == 1 ? 'old' : 'new']);
      });
      final c = CityPlansController(cityKey: 1, repository: repo);
      final first = c.open();
      await c.setQuery(cityKey: 2);
      slow.complete();
      await first;
      expect(c.items.single.tripId, 'new');
      expect(c.cityKey, 2);
    });

    test('a page answer for an old query is dropped (load more during a reload)', () async {
      final slow = Completer<void>();
      t.when('GET', OutingPaths.feed, (call) async {
        if (call.params!['cursor'] != null) {
          await slow.future;
          return page(['late']);
        }
        return page([call.params!['who'] == 'M' ? 'men' : 'a'], next: 'c2');
      });
      final c = CityPlansController(cityKey: 1, repository: repo);
      await c.open();
      final more = c.loadMore();
      await c.setQuery(cityKey: 1, who: 'M');
      slow.complete();
      await more;
      expect(c.items.map((o) => o.tripId), ['men']);
    });

    test('offline vs failed with nothing shown; a failure keeps shown cards', () async {
      t.when('GET', OutingPaths.feed, (call) => throw refusal(call.path, 500, 'Boom'));
      final c = CityPlansController(cityKey: 1, repository: repo);
      await c.open();
      expect(c.state.value, FeedLoad.failed);
      t.when('GET', OutingPaths.feed, (_) => page(['a'], next: 'c2'));
      await c.refresh();
      t.when('GET', OutingPaths.feed, (call) => throw refusal(call.path, 500, 'Boom'));
      await c.loadMore();
      expect(c.items.single.tripId, 'a');
      expect(c.state.value, FeedLoad.ready);
    });

    test('the same query twice does not reload', () async {
      t.when('GET', OutingPaths.feed, (_) => page(['a']));
      final c = CityPlansController(cityKey: 1, who: 'M', repository: repo);
      await c.open();
      await c.setQuery(cityKey: 1, who: 'M');
      await pumpEventQueue();
      expect(cityCalls().length, 1);
      expect(nearCalls().length, 1);
    });
  });

  group('S7 screen', () {
    Future<void> pump(WidgetTester tester, {Size size = phoneSize, double scale = 1}) async {
      final c = CityPlansController(cityKey: 210000001, repository: repo);
      await pumpPhone(tester, CityPlansScreen(city: const ExploreCityArg(cityKey: 210000001, name: 'Rishikesh'), controller: c), size: size, textScale: scale);
      await tester.pump();
    }

    testWidgets('"Rishikesh Plans": back + title and the cards, no tabs, no filter', (tester) async {
      t.when('GET', OutingPaths.feed, (_) => page(['a', 'b']));
      await pump(tester);
      expect(find.text(SearchStrings.cityPlans('Rishikesh')), findsOneWidget);
      expect(find.byKey(PlansResultsTab.cardKey('a')), findsOneWidget);
      expect(find.text(SearchStrings.plans), findsNothing, reason: 'no Plans | People tabs');
      expect(find.byIcon(Icons.tune_rounded), findsNothing, reason: 'no filter');
    });

    testWidgets('an empty first page whose next page fails shows the retry link, not the empty card', (tester) async {
      var down = true;
      t.when('GET', OutingPaths.feed, (call) {
        if (call.params!['around'] == true) return page([]);
        if (call.params!['cursor'] == null) return page([], next: 'c2');
        if (down) throw refusal(call.path, 500, 'Boom');
        return page(['a']);
      });
      await pump(tester);
      await tester.pump();
      expect(find.byKey(PlansResultsTab.emptyKey), findsNothing);
      expect(find.byKey(PlansResultsTab.moreRetryKey), findsOneWidget);
      down = false;
      await tester.tap(find.text(PagingStrings.loadMoreFailed));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(PlansResultsTab.cardKey('a')), findsOneWidget);
      expect(find.byKey(PlansResultsTab.moreRetryKey), findsNothing);
    });

    testWidgets('first load shows the skeleton', (tester) async {
      final gate = Completer<void>();
      t.when('GET', OutingPaths.feed, (_) async {
        await gate.future;
        return page(['a']);
      });
      await pump(tester);
      expect(find.byKey(PlansResultsTab.loadingKey), findsOneWidget);
      expect(find.byType(SkeletonBox), findsNWidgets(3));
      gate.complete();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(PlansResultsTab.loadingKey), findsNothing);
    });

    testWidgets('an empty answer keeps the header and says so in one line', (tester) async {
      t.when('GET', OutingPaths.feed, (_) => page([]));
      await pump(tester);
      expect(find.byKey(CityPlansScreen.headerKey), findsOneWidget);
      expect(find.byKey(PlansResultsTab.emptyKey), findsOneWidget);
      expect(find.text(SearchStrings.noPlans), findsOneWidget);
      expect(find.byKey(PlansResultsTab.errorKey), findsNothing);
    });

    testWidgets('"Near Rishikesh" under the city cards, the place line says near', (tester) async {
      t.when('GET', OutingPaths.feed, (call) => page([call.params!['around'] == true ? 'n' : 'a']));
      await pump(tester);
      await tester.pump();
      await tester.pump();
      expect(find.text(SearchStrings.nearCity('Rishikesh')), findsOneWidget);
      final city = tester.getRect(find.byKey(PlansResultsTab.cardKey('a')));
      final heading = tester.getRect(find.byKey(PlansResultsTab.nearHeadingKey));
      expect(heading.top, greaterThanOrEqualTo(city.bottom));
      await tester.scrollUntilVisible(find.byKey(PlansResultsTab.cardKey('n')), 120);
      expect(find.text(SearchStrings.placeNearCity('Nainital', 'Rishikesh')), findsOneWidget);
    });

    testWidgets('issue 14b: an empty city list with plans near hides the empty card, near stays', (tester) async {
      t.when('GET', OutingPaths.feed, (call) => page(call.params!['around'] == true ? ['n'] : []));
      await pump(tester);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(PlansResultsTab.emptyKey), findsNothing);
      expect(find.text(SearchStrings.noPlans), findsNothing);
      expect(find.byKey(PlansResultsTab.nearHeadingKey), findsOneWidget);
      expect(find.byKey(PlansResultsTab.cardKey('n')), findsOneWidget);
    });

    testWidgets('issue 14b: while near still loads the empty card does not flash', (tester) async {
      final gate = Completer<void>();
      t.when('GET', OutingPaths.feed, (call) async {
        if (call.params!['around'] != true) return page([]);
        await gate.future;
        return page(['n']);
      });
      await pump(tester);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(PlansResultsTab.emptyKey), findsNothing);
      expect(find.byKey(PlansResultsTab.nearLoadingKey), findsOneWidget);
      gate.complete();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(PlansResultsTab.emptyKey), findsNothing);
      expect(find.byKey(PlansResultsTab.cardKey('n')), findsOneWidget);
    });

    testWidgets('issue 14b: both lists empty keeps the empty card above the near line', (tester) async {
      t.when('GET', OutingPaths.feed, (_) => page([]));
      await pump(tester);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(PlansResultsTab.emptyKey), findsOneWidget);
      expect(find.text(SearchStrings.noPlansNear('Rishikesh')), findsOneWidget);
    });

    testWidgets('issue 14a: the title is in the same row as the back button', (tester) async {
      t.when('GET', OutingPaths.feed, (_) => page(['a']));
      await pump(tester);
      final back = tester.getRect(find.byKey(FlowHeader.backKey));
      final title = tester.getRect(find.text(SearchStrings.cityPlans('Rishikesh')));
      expect(title.left, greaterThan(back.right));
      expect(title.center.dy, closeTo(back.center.dy, back.height / 2));
    });

    testWidgets('nothing near: the heading stays with one line', (tester) async {
      t.when('GET', OutingPaths.feed, (call) => page(call.params!['around'] == true ? [] : ['a']));
      await pump(tester);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(PlansResultsTab.nearHeadingKey), findsOneWidget);
      expect(find.text(SearchStrings.noPlansNear('Rishikesh')), findsOneWidget);
    });

    testWidgets('near failed: the city cards stay, Retry loads the section', (tester) async {
      var fail = true;
      t.when('GET', OutingPaths.feed, (call) {
        if (call.params!['around'] != true) return page(['a']);
        if (fail) throw refusal(call.path, 500, 'Boom');
        return page(['n']);
      });
      await pump(tester);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(PlansResultsTab.cardKey('a')), findsOneWidget);
      expect(find.byKey(PlansResultsTab.nearErrorKey), findsOneWidget);
      fail = false;
      await tester.scrollUntilVisible(find.text('Retry'), 120);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(PlansResultsTab.nearErrorKey), findsNothing);
    });

    testWidgets('error + Retry', (tester) async {
      t.when('GET', OutingPaths.feed, (call) => throw refusal(call.path, 500, 'Boom'));
      await pump(tester);
      expect(find.byKey(PlansResultsTab.errorKey), findsOneWidget);
      t.when('GET', OutingPaths.feed, (_) => page(['a']));
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(PlansResultsTab.cardKey('a')), findsOneWidget);
    });

    for (final (size, scale) in [(const Size(320, 640), 1.3), (const Size(800, 1280), 1.0)]) {
      testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} text $scale', (tester) async {
        t.when('GET', OutingPaths.feed, (_) => page(['a', 'b'], kind: 'event'));
        await pump(tester, size: size, scale: scale);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
