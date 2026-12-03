import 'dart:async';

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
      expect(t.calls.single.params, {'kind': 'all', 'cityKey': 210000001, 'limit': CityPlansController.pageSize});
      expect(c.items.single.tripId, 'a');
      expect(c.state.value, FeedLoad.ready);
    });

    test('S8 query: dates as yyyy-MM-dd and who; a lone date is never sent', () async {
      t.when('GET', OutingPaths.feed, (_) => page(['a']));
      final c = CityPlansController(cityKey: 210000001, from: DateTime(2030, 12, 11), to: DateTime(2030, 12, 26), who: 'F', repository: repo);
      await c.open();
      expect(t.calls.last.params, {'kind': 'all', 'cityKey': 210000001, 'who': 'F', 'limit': 20, 'from': '2030-12-11', 'to': '2030-12-26'});
      await c.setQuery(cityKey: 210000001, from: DateTime(2030, 12, 11));
      expect(t.calls.last.params!.containsKey('from'), isFalse);
      expect(c.hasDates, isFalse);
    });

    test('keyset paging: the cursor goes on, duplicates are dropped, the end stops paging', () async {
      t.when('GET', OutingPaths.feed, (call) => call.params!['cursor'] == null ? page(['a', 'b'], next: 'c2') : page(['b', 'c']));
      final c = CityPlansController(cityKey: 1, repository: repo);
      await c.open();
      expect(c.hasMore, isTrue);
      await c.loadMore();
      expect(t.calls.last.params!['cursor'], 'c2');
      expect(c.items.map((o) => o.tripId), ['a', 'b', 'c']);
      expect(c.hasMore, isFalse);
      await c.loadMore();
      expect(t.calls.length, 2);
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
      expect(t.calls.length, 1);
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
