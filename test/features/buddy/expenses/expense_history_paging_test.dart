import 'package:bakhli/features/buddy/expenses/controllers/expense_detail_controller.dart';
import 'package:bakhli/features/buddy/expenses/models/expense_models.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'expenses_fixtures.dart';

const _gone = '99999999-9999-4999-8999-999999999999';

class _Api extends FakeExpensesApi {
  final List<String> asked = [];

  // Versions 25 down to 1: the detail answer holds the newer ones.
  @override
  Future<BuddyResult<ExpenseHistoryPage>> history(String tripId, String expenseId, String cursor) async {
    asked.add(cursor);
    final from = cursor == 'start' ? 25 : int.parse(cursor);
    final to = from - 20 < 0 ? 0 : from - 20;
    return BuddyOk(ExpenseHistoryPage.fromJson({
      'items': [for (var v = from; v > to; v--) {'version': v, 'kind': 'Edited', 'changes': const [], 'amountAfter': 100, 'sharedBy': 2}],
      'people': [
        {'userId': _gone, 'name': 'Meena', 'last4': '1111', 'initial': 'M', 'isMe': false, 'status': 'Left'},
      ],
      'nextCursor': to > 0 ? '$to' : null,
    }));
  }
}

void main() {
  tearDown(Get.reset);

  test('older versions walk to the first one, and the people they name are known', () async {
    final api = _Api();
    final c = Get.put(ExpenseDetailController(tripId, e1, api: api, initial: detailPage(const {}, const {'historyNextCursor': 'start'})));
    final older = c.older.value!;
    expect(api.asked, isEmpty);
    await older.load();
    while (older.hasMore) {
      await older.loadMore();
    }
    expect(api.asked, ['start', '5']);
    expect(older.items.map((h) => h.version), [for (var v = 25; v > 0; v--) v]);
    expect(c.person(_gone)!.name, 'Meena');
  });

  test('a short history asks for nothing older', () {
    final c = Get.put(ExpenseDetailController(tripId, e1, api: _Api(), initial: detailPage()));
    expect(c.older.value, isNull);
  });
}
