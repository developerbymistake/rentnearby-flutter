import 'package:bakhli/features/trip/controllers/trip_spots_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../journeys/fake_api.dart';

Map<String, Object?> _spot(int i) => {'id': 's$i', 'name': 'Place $i', 'latitude': 29.4, 'longitude': 79.4, 'category': i == 44 ? 'cave' : 'lake', 'rank': i};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(Get.reset);

  test('45 spots: a category that lives on the last page has its chip at once, and picking it loads it; a failed page retries', () async {
    Get.testMode = true;
    var fail = true;
    installFakeApi([
      FakeRoute('GET', '/trips/cities/{k}/spots', (o) {
        final from = int.parse('${o.queryParameters['cursor'] ?? 0}');
        final to = from + 20 > 45 ? 45 : from + 20;
        // Page 3 does not come through at first.
        if (from == 40 && fail) throw StateError('offline');
        return {
          'items': [for (var i = from; i < to; i++) _spot(i)],
          'hasMore': to < 45,
          'nextCursor': to < 45 ? '$to' : null,
          'status': 'Ready',
          'cityName': 'Nainital',
          'total': 45,
          'categories': ['lake', 'cave'],
        };
      }),
    ]);
    final c = TripSpotsController(1);
    await c.load();
    expect(c.items, hasLength(20));
    expect(c.categories, ['lake', 'cave']);
    c.setFilter('cave');
    while (c.isLoadingMore.value) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(c.moreFailed.value, isTrue);
    expect(c.items, hasLength(40));
    fail = false;
    await c.retryMore();
    expect(c.items, hasLength(45));
    expect(c.visible.single.id, 's44');
    expect(c.hasMore.value, isFalse);
  });
}
