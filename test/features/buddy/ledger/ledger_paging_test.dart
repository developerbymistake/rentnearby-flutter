import 'package:bakhli/features/buddy/ledger/controllers/trip_balances_controller.dart';
import 'package:bakhli/features/buddy/ledger/data/ledger_api.dart';
import 'package:bakhli/features/buddy/ledger/models/ledger_models.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/buddy/shared/models/person_models.dart';
import 'package:bakhli/utils/paged_list_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'ledger_fixtures.dart';

const _gone = '99999999-9999-4999-8999-999999999999';

class _Api extends FakeLedgerApi {
  _Api(super.answers);

  final List<String> asked = [];
  bool offline = false;

  @override
  Future<BuddyResult<EarlierPaymentsPage>> earlier(String tripId, String cursor) async {
    asked.add(cursor);
    if (offline) return const BuddyOffline();
    final from = cursor == 'start' ? 0 : int.parse(cursor);
    final to = from + 20 > 45 ? 45 : from + 20;
    return BuddyOk(EarlierPaymentsPage.fromJson({
      'items': [for (var i = from; i < to; i++) pay(_gone, rahul, 100 + i, state: 'Received', id: 'p$i')],
      'people': [
        {'userId': _gone, 'name': 'Meena', 'last4': '1111', 'initial': 'M', 'isMe': false, 'status': 'Left'},
      ],
      'nextCursor': to < 45 ? '$to' : null,
    }));
  }
}

TripBalances _withEarlier(String? cursor) => TripBalances.fromJson({
      'tripId': tripId,
      'earlierCursor': cursor,
      'payments': [pay(aman, rahul, 500)],
      'people': [balanceOf(rahul, rahul, 0, 0)],
    });

void main() {
  tearDown(Get.reset);

  test('a trip with every payment listed asks for nothing older', () async {
    Get.put<LedgerApi>(_Api([BuddyOk(_withEarlier(null))]));
    final c = TripBalancesController(tripId);
    await c.reload();
    expect(c.earlier.value, isNull);
  });

  test('45 older rows walk to the end, 20 per request, no repeat; money and rows of the answer stay as they were', () async {
    final api = _Api([BuddyOk(_withEarlier('start'))]);
    Get.put<LedgerApi>(api);
    final c = TripBalancesController(tripId);
    await c.reload();
    final pages = c.earlier.value!;
    expect(api.asked, isEmpty, reason: 'nothing is read before the end comes near');
    await pages.load();
    while (pages.hasMore) {
      await pages.loadMore();
    }
    expect(api.asked, ['start', '20', '40']);
    expect(pages.items.map((r) => r.paymentId), [for (var i = 0; i < 45; i++) 'p$i']);
    expect(pages.items.every((r) => r.state == PaymentState.received), isTrue);
    expect(c.earlierPeople.map((MoneyPerson p) => p.name), ['Meena']);
    final b = c.balances.value!;
    expect(b.payments, hasLength(1));
    expect(b.withEarlierPeople(c.earlierPeople).person(_gone)!.name, 'Meena');
    // The same point after a reload keeps what is loaded.
    await c.reload();
    expect(identical(c.earlier.value, pages), isTrue);
  });

  test('offline: the first older page fails without rows, and a retry reads it', () async {
    final api = _Api([BuddyOk(_withEarlier('start'))])..offline = true;
    Get.put<LedgerApi>(api);
    final c = TripBalancesController(tripId);
    await c.reload();
    final pages = c.earlier.value!;
    await pages.load();
    expect(pages.state.value, PagedState.offline);
    api.offline = false;
    await pages.load();
    expect(pages.items, hasLength(20));
  });
}
