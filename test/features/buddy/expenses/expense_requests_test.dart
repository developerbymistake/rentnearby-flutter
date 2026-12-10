import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/buddy/buddy_error_types.dart';
import 'package:bakhli/features/buddy/buddy_live.dart';
import 'package:bakhli/features/buddy/expenses/controllers/expense_sheet_controller.dart';
import 'package:bakhli/features/buddy/expenses/controllers/trip_expenses_controller.dart';
import 'package:bakhli/features/buddy/expenses/data/expense_list_cache.dart';
import 'package:bakhli/features/buddy/expenses/data/expense_requests_api.dart';
import 'package:bakhli/features/buddy/expenses/expense_strings.dart';
import 'package:bakhli/features/buddy/expenses/models/expense_models.dart';
import 'package:bakhli/features/buddy/expenses/models/expense_request_models.dart';
import 'package:bakhli/features/buddy/expenses/screens/expense_requests_screen.dart';
import 'package:bakhli/features/buddy/expenses/screens/trip_expenses_screen.dart';
import 'package:bakhli/features/buddy/expenses/widgets/expense_sheet.dart';
import 'package:bakhli/features/buddy/expenses/widgets/request_block.dart';
import 'package:bakhli/features/buddy/ledger/widgets/viewer_money_card.dart';
import 'package:bakhli/features/buddy/notices/models/notice_models.dart';
import 'package:bakhli/features/buddy/notices/notice_copy.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/buddy/shared/widgets/view_only_chip.dart';
import 'package:bakhli/features/outings/models/outing_inbox_models.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/real_phone.dart';
import 'expenses_fixtures.dart';

class _Requests extends ExpenseRequestsApi {
  _Requests({this.items = const [], this.owner = true});

  List<Map<String, dynamic>> items;
  final bool owner;
  final List<String> calls = [];
  final List<ExpenseRequestWrite> sent = [];
  final List<BuddyResult<void>> sendResults = [];
  String? reason;

  @override
  Future<BuddyResult<ExpenseRequestList>> list(String tripId) async {
    calls.add('list');
    return BuddyOk(ExpenseRequestList.fromJson({'tripId': tripId, 'tripTitle': 'Nainital', 'ownerName': 'Rahul Sharma', 'isOwner': owner, 'items': items}));
  }

  @override
  Future<BuddyResult<void>> send(String tripId, String requestId, ExpenseRequestWrite body) async {
    calls.add('send:$requestId');
    sent.add(body);
    return sendResults.isEmpty ? const BuddyOk<void>(null) : sendResults.removeAt(0);
  }

  @override
  Future<BuddyResult<ExpenseWriteResponse>> accept(String tripId, String requestId, {required String opId}) async {
    calls.add('accept:$requestId');
    return const BuddyRefused(type: 'SharerNotTraveller', statusCode: 409, message: 'Aman is no longer on this trip.');
  }

  @override
  Future<BuddyResult<void>> reject(String tripId, String requestId, {String? reason}) async {
    calls.add('reject:$requestId');
    this.reason = reason;
    return const BuddyOk<void>(null);
  }

  @override
  Future<BuddyResult<void>> remove(String tripId, String requestId) async {
    calls.add('remove:$requestId');
    return const BuddyOk<void>(null);
  }
}

Map<String, dynamic> _row(String id, {String status = 'Waiting'}) => {
      'id': id,
      'requesterId': priya,
      'requesterName': 'Priya',
      'title': 'Snacks',
      'category': 'Food',
      'amount': 600,
      'dayNumber': 4,
      'sharedBy': 3,
      'status': status,
    };

ExpenseList _member({int waiting = 0, bool open = true, int? count}) => ownerList({
      'role': 'Viewer',
      'isOwner': false,
      'travellers': people(me: priya),
      'isOpen': open,
      'canRequest': open,
      'requestCount': waiting,
      if (count != null) 'totals': {'spent': 0, 'expenseCount': count, 'myShare': 0, 'myPaid': 0},
    });

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _pump(WidgetTester t, Widget w) async {
  await pumpPhone(t, w, size: const Size(360, 780), toastHost: true);
  await _settle(t);
}

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(seconds: 6));
}

ExpenseSheetController _sheetFor(_Requests api) {
  final c = ExpenseSheetController(ExpenseSheetSetup.request(_member()), requests: api);
  c.amountDigits.value = '600';
  c.onTitle('Snacks');
  c.pickCategory(ExpenseCategory.food);
  return c;
}

void main() {
  useBuddyRenderScale();
  tearDown(resetExpenseFakes);

  test('a request sends the caller as payer and All as the list of current travellers', () async {
    final api = _Requests();
    final c = _sheetFor(api);
    expect(c.payer.value, priya);
    expect(c.setup.links, isEmpty);
    expect(await c.save(), SheetSaveEnd.sent);
    expect(api.sent.single.splitMode, SplitMode.all);
    expect(api.sent.single.sharers, [rahul, aman, priya]);
    expect(api.sent.single.allowDuplicate, isFalse);
  });

  test('a duplicate keeps the same id when added anyway', () async {
    final api = _Requests()
      ..sendResults.add(const BuddyRefused<void>(type: BuddyErrorTypes.possibleDuplicate, statusCode: 409, data: {
        'match': {'title': 'Snacks', 'amount': 600, 'dayNumber': 4, 'paidByUserId': rahul}
      }));
    final c = _sheetFor(api);
    expect(await c.save(), SheetSaveEnd.duplicate);
    expect(c.match!.paidByUserId, rahul);
    expect(await c.save(allowDuplicate: true), SheetSaveEnd.sent);
    expect(api.sent.last.allowDuplicate, isTrue);
    expect(api.calls.toSet().length, 1);
  });

  test('a fourth request closes the sheet with the server line', () async {
    final api = _Requests()..sendResults.add(const BuddyRefused<void>(type: BuddyErrorTypes.requestLimitReached, statusCode: 409, message: 'Full'));
    final c = _sheetFor(api);
    expect(await c.save(), SheetSaveEnd.closeRefused);
    expect(c.closeLine, 'Full');
  });

  test('before the start day nothing can be added or sent', () {
    final owner = TripExpensesController(tripId, initial: ownerList({'isOpen': false}));
    expect(owner.canAdd, isFalse);
    final member = TripExpensesController(tripId, initial: _member(open: false));
    expect(member.canSend, isFalse);
  });

  test('an edit is dirty only when something differs', () {
    final detail = detailPage().expense;
    final c = ExpenseSheetController(ExpenseSheetSetup.fromList(ownerList(), edit: detail));
    expect(c.isDirty, isFalse);
    c.amountDigits.value = '${detail.amount + 1}';
    expect(c.isDirty, isTrue);
    c.amountDigits.value = '${detail.amount}';
    c.noteCtl.text = 'x';
    expect(c.isDirty, isTrue);
  });

  test('the list round-trips the new fields and old answers stay open', () {
    final l = ExpenseList.fromJson(_member(waiting: 2).toJson());
    expect((l.isOpen, l.canRequest, l.requestCount), (true, true, 2));
    expect((ownerList().isOpen, ownerList().canRequest), (true, false));
  });

  test('request pushes reload the trip and the Home card', () {
    final home = BuddyLive.homeCard.value;
    final trip = BuddyLive.expenses(tripId).value;
    BuddyPushSync.onPush(BuddyWireTypes.tripExpenseRequest, '/trip-expense-requests', {'tripId': tripId});
    BuddyPushSync.flush();
    expect(BuddyLive.expenses(tripId).value, trip + 1);
    expect(BuddyLive.homeCard.value, home + 1);
    expect(BuddyWireTypes.money, contains(BuddyWireTypes.tripExpenseRequestRejected));
  });

  test('a trip that is gone twice notifies twice', () async {
    var heard = 0;
    final w = ever(BuddyLive.goneTrip, (_) => heard++);
    BuddyLive.markGone(tripId);
    BuddyLive.markGone(tripId);
    await Future<void>.delayed(Duration.zero);
    expect(heard, 2);
    w.dispose();
  });

  test('notice copy', () {
    NoticeView view({String? actor, required int count}) => NoticeCopy.ofRow(
        NoticeRow(id: 'n', kind: NoticeKinds.expenseRequests, tripId: tripId, tripTitle: 'Nainital', count: count),
        actorName: actor)!;
    expect(view(actor: 'Priya Rao', count: 2).title, 'Priya sent 2 expenses to check');
    expect(view(actor: 'Priya', count: 1).title, 'Priya sent an expense to check');
    expect(view(count: 3).title, '3 expenses to check');
    expect(view(count: 3).body, 'Nainital. Accept or reject them.');
    expect(view(count: 3).route, AppRoutes.tripExpenseRequests);
  });

  testWidgets('a joined member has the Requests button and the send bar', (t) async {
    registerFakes(list: BuddyOk(_member(count: 0)));
    await _pump(t, TripExpensesScreen(tripId: tripId, initial: _member(count: 0)));
    expect(find.byType(ExpenseRequestsButton), findsOneWidget);
    expect(find.byType(ViewOnlyChip), findsNothing);
    expect(find.byType(ViewerMoneyCard), findsNothing);
    expect(find.text('+ Send expense to Rahul'), findsOneWidget);
    expect(ExpenseListCache.read(tripId), isNotNull);
    await _end(t);
  });

  testWidgets('three waiting turns the send button off', (t) async {
    registerFakes(list: BuddyOk(_member(waiting: 3)));
    await _pump(t, TripExpensesScreen(tripId: tripId, initial: _member(waiting: 3)));
    expect(find.text(ExpenseStrings.requestsFull), findsOneWidget);
    await t.tap(find.byKey(TripExpensesScreen.sendKey));
    await _settle(t);
    expect(find.byType(ExpenseSheet), findsNothing);
    await _end(t);
  });

  testWidgets('not open: no bar and no Requests button', (t) async {
    registerFakes(list: BuddyOk(_member(open: false)));
    await _pump(t, TripExpensesScreen(tripId: tripId, initial: _member(open: false)));
    expect(find.byType(ExpenseRequestsButton), findsNothing);
    expect(find.byKey(TripExpensesScreen.sendKey), findsNothing);
    await _end(t);
  });

  testWidgets('Back closes the number pad before the sheet', (t) async {
    registerFakes();
    await _pump(t, ExpenseSheet(setup: ExpenseSheetSetup.request(_member())));
    final c = ExpenseSheet.debugLast!;
    expect(c.padOpen.value, isTrue);
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(c.padOpen.value, isFalse);
    expect(find.byType(ExpenseSheet), findsOneWidget);
    await _end(t);
  });

  testWidgets('owner rejects with a reason and a refused accept stays listed', (t) async {
    registerFakes();
    final api = _Requests(items: [_row('r1')]);
    Get.put<ExpenseRequestsApi>(api);
    await _pump(t, const ExpenseRequestsScreen(tripId: tripId));
    await t.tap(find.byKey(ExpenseRequestBlock.acceptKey('r1')));
    await _settle(t);
    expect(find.byKey(ExpenseRequestBlock.acceptKey('r1')), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.tap(find.byKey(ExpenseRequestBlock.rejectKey('r1')));
    await _settle(t);
    await t.enterText(find.byKey(ExpenseRequestsScreen.reasonKey), ' Already added ');
    await t.tap(find.text(ExpenseStrings.reject).last);
    await _settle(t);
    expect(api.reason, 'Already added');
    await _end(t);
  });

  testWidgets('member withdraws and removes a rejected one', (t) async {
    registerFakes();
    final api = _Requests(owner: false, items: [_row('r1'), _row('r2', status: 'Rejected')]);
    Get.put<ExpenseRequestsApi>(api);
    await _pump(t, const ExpenseRequestsScreen(tripId: tripId));
    expect(find.text('Waiting for Rahul'), findsOneWidget);
    await t.tap(find.byKey(ExpenseRequestBlock.withdrawKey('r1')));
    await _settle(t);
    await t.tap(find.text(ExpenseStrings.withdraw).last);
    await _settle(t);
    await t.tap(find.text('Not accepted'));
    await _settle(t);
    await t.tap(find.text(ExpenseStrings.remove).last);
    await _settle(t);
    expect(api.calls.where((c) => c.startsWith('remove')), ['remove:r1', 'remove:r2']);
    await _end(t);
  });

  test('the requests route is traveller only', () {
    expect(AppRoutes.travellerOnly, contains(AppRoutes.tripExpenseRequests));
  });

  test('the plain notice list carries the waiting count in count', () {
    const n = Notice(id: 'n', kind: NoticeKinds.expenseRequests, tripId: tripId, tripTitle: 'Nainital', actorName: 'Priya', count: 3, isRead: false);
    expect(NoticeCopy.of(n)!.title, 'Priya sent 3 expenses to check');
  });

  test('the expenses controller lives until its last user releases it', () {
    registerFakes();
    TripExpensesController.acquire(tripId);
    TripExpensesController.acquire(tripId);
    TripExpensesController.release(tripId);
    expect(TripExpensesController.maybeOf(tripId), isNotNull);
    TripExpensesController.release(tripId);
    expect(TripExpensesController.maybeOf(tripId), isNull);
  });

  testWidgets('a tapped push on the open page reloads it and switches tab', (t) async {
    final fakes = registerFakes(list: BuddyOk(ownerList()));
    await _pump(t, TripExpensesScreen(tripId: tripId, initial: ownerList()));
    final loads = fakes.api.calls.length;
    NotificationService.bumpSocialFor(AppRoutes.tripExpenses, {'tripId': tripId, 'tab': 'balances'});
    await _settle(t);
    expect(fakes.api.calls.length, greaterThan(loads));
    expect(TripExpensesController.maybeOf(tripId)!.tab.value, 1);
    await _end(t);
  });

  testWidgets('a gone trip reloads the open requests page', (t) async {
    registerFakes();
    final api = _Requests();
    Get.put<ExpenseRequestsApi>(api);
    await _pump(t, const ExpenseRequestsScreen(tripId: tripId));
    final loads = api.calls.length;
    BuddyLive.markGone(tripId);
    await _settle(t);
    expect(api.calls.length, greaterThan(loads));
    await _end(t);
  });

  testWidgets('a frozen trip keeps the Requests button and has no send bar', (t) async {
    final frozen = ExpenseList.fromJson({..._member().toJson(), 'frozen': true, 'canRequest': false});
    registerFakes(list: BuddyOk(frozen));
    await _pump(t, TripExpensesScreen(tripId: tripId, initial: frozen));
    expect(find.byType(ExpenseRequestsButton), findsOneWidget);
    expect(find.byKey(TripExpensesScreen.sendKey), findsNothing);
    await _end(t);
  });
}
