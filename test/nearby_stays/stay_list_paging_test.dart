import 'package:bakhli/features/stay/guest/stay_guest_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../journeys/fake_api.dart';

Map<String, Object?> _item(int i) => {'id': 's$i', 'latitude': 30.0, 'longitude': 79.0, 'distanceKm': 1.0};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var capped = false;

  setUp(() => Get.testMode = true);

  FakeTripAdapter api() => installFakeApi([
        FakeRoute('GET', '/stays/nearby', (o) => {'items': [_item(0)], if (capped) 'capped': true}),
        FakeRoute('GET', '/stays/nearby/list', (o) {
          final from = int.parse('${o.queryParameters['cursor'] ?? 0}');
          final to = from + 20 > 45 ? 45 : from + 20;
          return {'items': [for (var i = from; i < to; i++) _item(i)], 'nextCursor': to < 45 ? '$to' : null};
        }),
      ]);

  test('a map that holds every stay is not capped', () async {
    capped = false;
    api();
    final c = StayGuestController();
    expect(c.nearbyPages(), isNull);
    await c.loadNearby(30.0, 79.0, 12);
    expect(c.nearbyCapped.value, isFalse);
  });

  test('a capped map: the list reads every stay of the radius, 20 per request, and the cache keeps the flag', () async {
    capped = true;
    final adapter = api();
    final c = StayGuestController();
    await c.loadNearby(30.0, 79.0, 12);
    expect(c.nearbyCapped.value, isTrue);
    final pages = c.nearbyPages()!;
    await pages.load();
    while (pages.hasMore) {
      await pages.loadMore();
    }
    expect(pages.items.map((s) => s.id), [for (var i = 0; i < 45; i++) 's$i']);
    final calls = adapter.calls('GET', '/stays/nearby/list');
    expect(calls.map((o) => o.queryParameters['cursor']), [null, '20', '40']);
    expect(calls.first.queryParameters['radius'], 12.0);
    pages.dispose();
    c.nearbyCapped.value = false;
    await c.loadNearby(30.0, 79.0, 12);
    expect(c.nearbyCapped.value, isTrue);
    expect(adapter.calls('GET', '/stays/nearby'), hasLength(1));
  });
}
