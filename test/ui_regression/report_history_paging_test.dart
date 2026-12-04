import 'package:bakhli/config/paging_strings.dart';
import 'package:bakhli/controllers/plan_controller.dart';
import 'package:bakhli/controllers/report_controller.dart';
import 'package:bakhli/repositories/plan_repository.dart';
import 'package:bakhli/screens/listing_reports_screen.dart';
import 'package:bakhli/screens/my_filed_reports_screen.dart';
import 'package:bakhli/models/plan_purchase_result.dart';
import 'package:bakhli/utils/paged_list_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../journeys/fake_api.dart';

class _Reports extends ReportController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

Map<String, Object?> _page(Object? cursor, Map<String, Object?> Function(int) item) {
  final from = int.parse('${cursor ?? 0}');
  final to = from + 20 > 45 ? 45 : from + 20;
  return {'items': [for (var i = from; i < to; i++) item(i)], 'nextCursor': to < 45 ? '$to' : null};
}

void main() {
  tearDown(Get.reset);

  testWidgets('My Reports: scrolling reaches all 45, 20 per request, and no total is claimed before the end', (t) async {
    Get.testMode = true;
    final api = installFakeApi([
      FakeRoute('GET', '/users/reports', (o) => _page(o.queryParameters['cursor'], (i) => {
            'id': 'r$i',
            'listingId': 'l$i',
            'listingType': 'Stay',
            'reasonName': 'Reason $i',
            'details': '',
            'status': 'Pending',
            'createdAt': '2026-11-01T00:00:00Z',
          })),
    ]);
    Get.put<ReportController>(_Reports());
    await t.pumpWidget(const GetMaterialApp(home: MyFiledReportsScreen()));
    await t.pumpAndSettle();
    expect(find.text('20+ REPORTS'), findsOneWidget);
    for (var i = 0; i < 40 && find.text('Reason 44').evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView), const Offset(0, -600));
      await t.pumpAndSettle();
    }
    expect(find.text('Reason 44'), findsOneWidget);
    expect(api.calls('GET', '/users/reports').map((o) => o.queryParameters['cursor']), [null, '20', '40']);
  });

  // A failed first page is not the empty state, and the link on it asks again.
  for (final (label, screen, path, args, emptyText) in <(String, Widget Function(), String, Object?, String)>[
    ('My Reports', () => const MyFiledReportsScreen(), '/users/reports', null, "You haven't reported any listings"),
    ('Reports on my stay', () => const ListingReportsScreen(), '/stays/l1/reports', const {'listingId': 'l1', 'listingType': 'Stay', 'title': 'Hill House'}, 'No reports found'),
  ]) {
    testWidgets('$label: a failed first page offers a retry, which loads it', (t) async {
      Get.testMode = true;
      var down = true;
      final api = installFakeApi([
        FakeRoute('GET', path, (o) {
          if (down) throw DioException(requestOptions: o, type: DioExceptionType.connectionError);
          return {
            'items': [
              {'id': 'r1', 'listingId': 'l1', 'listingType': 'Stay', 'reasonName': 'Reason 1', 'details': '', 'status': 'Pending', 'createdAt': '2026-11-01T00:00:00Z'},
            ],
            'nextCursor': null,
          };
        }),
      ]);
      Get.put<ReportController>(_Reports());
      await t.pumpWidget(GetMaterialApp(
        getPages: [GetPage(name: '/', page: () => const SizedBox()), GetPage(name: '/r', page: screen)],
      ));
      Get.toNamed('/r', arguments: args);
      await t.pumpAndSettle();
      expect(find.text(PagingStrings.loadMoreFailed), findsOneWidget);
      expect(find.text(emptyText), findsNothing);

      down = false;
      await t.tap(find.text(PagingStrings.loadMoreFailed));
      await t.pumpAndSettle();
      expect(find.text('Reason 1'), findsOneWidget);
      expect(find.text(PagingStrings.loadMoreFailed), findsNothing);
      expect(api.calls('GET', path), hasLength(2));
      // The error toast of the failed load runs out before the test ends.
      await t.pump(const Duration(seconds: 10));
      await t.pumpAndSettle();
    });
  }

  test('plan history is single flight: a second call waits for the running one', () async {
    Get.testMode = true;
    final api = installFakeApi([
      FakeRoute('GET', '/plans/purchases/history', (o) => _page(o.queryParameters['cursor'], (i) => {'id': 'h$i', 'planName': 'Plus', 'status': 'Granted', 'createdAt': '2026-11-01T00:00:00Z'})),
    ]);
    Get.put(PlanRepository());
    final plans = PlanController();
    final first = plans.loadHistory();
    final second = plans.loadHistory();
    expect(identical(first, second), isTrue);
    await second;
    expect(plans.isLoadingHistory.value, isFalse);
    expect(plans.history, hasLength(20));
    expect(api.calls('GET', '/plans/purchases/history'), hasLength(1));
    await plans.loadHistory();
    expect(api.calls('GET', '/plans/purchases/history'), hasLength(2), reason: 'a finished flight does not stick');
  });

  test('plan history reads its own page route to the end', () async {
    Get.testMode = true;
    final api = installFakeApi([
      FakeRoute('GET', '/plans/purchases/history', (o) => _page(o.queryParameters['cursor'], (i) => {'id': 'h$i', 'planName': 'Plus', 'status': 'Granted', 'createdAt': '2026-11-01T00:00:00Z'})),
    ]);
    final repo = PlanRepository();
    final pages = PagedListController<PurchaseHistoryItem>(fetch: (c, {force = false}) => repo.getHistoryPage(cursor: c), idOf: (h) => h.id);
    await pages.load();
    while (pages.hasMore) {
      await pages.loadMore();
    }
    expect(pages.items.map((h) => h.id), [for (var i = 0; i < 45; i++) 'h$i']);
    expect(api.calls('GET', '/plans/purchases/history'), hasLength(3));
    pages.dispose();
  });
}
