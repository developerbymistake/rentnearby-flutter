import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import '../../../../config/error_messages.dart';
import '../../buddy_error_types.dart';
import '../../buddy_live.dart';
import '../../shared/buddy_result.dart';
import '../../shared/strings_shared.dart';
import '../expense_deps.dart';
import '../expense_strings.dart';
import '../models/expense_request_models.dart';
import 'trip_expenses_controller.dart' show ExpenseLoad;

class ExpenseRequestsController extends GetxController with WidgetsBindingObserver {
  ExpenseRequestsController(this.tripId);

  final String tripId;
  final Rx<ExpenseRequestList?> list = Rx<ExpenseRequestList?>(null);
  final Rx<ExpenseLoad> status = ExpenseLoad.loading.obs;
  final RxSet<String> busy = <String>{}.obs;
  String? failedLine;
  final Map<String, String> _opIds = {};
  Worker? _live;
  Worker? _gone;
  Future<void>? _loading;
  bool _again = false;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _live = ever(BuddyLive.expenses(tripId), (_) => reload());
    _gone = ever<String?>(BuddyLive.goneTrip, (id) {
      if (id == tripId) reload();
    });
    reload();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _live?.dispose();
    _gone?.dispose();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) reload();
  }

  Future<void> reload() {
    final running = _loading;
    if (running != null) {
      _again = true;
      return running;
    }
    return _loading = _loadFresh().whenComplete(() => _loading = null);
  }

  Future<void> _loadFresh() async {
    do {
      _again = false;
      await _load();
    } while (_again && !isClosed);
  }

  Future<void> _load() async {
    final r = await ExpenseDeps.requests.list(tripId);
    if (isClosed) return;
    switch (r) {
      case BuddyOk<ExpenseRequestList>(:final value):
        list.value = value;
        status.value = ExpenseLoad.ready;
      case BuddyRefused<ExpenseRequestList>(:final type) when type == BuddyErrorTypes.tripNotFound || type == BuddyErrorTypes.notOnTrip:
        status.value = ExpenseLoad.gone;
      case BuddyOffline<ExpenseRequestList>():
        failedLine = null;
        if (list.value == null) status.value = ExpenseLoad.failed;
      default:
        failedLine = ErrorMessages.isLimit(r) ? ErrorMessages.messageFor(r) : BuddySharedStrings.tryAgain;
        if (list.value == null) status.value = ExpenseLoad.failed;
    }
  }

  Future<bool> accept(ExpenseRequest r) =>
      _act(r.id, () => ExpenseDeps.requests.accept(tripId, r.id, opId: _opIds.putIfAbsent(r.id, () => const Uuid().v4())));

  Future<bool> reject(ExpenseRequest r, String? reason) => _act(r.id, () => ExpenseDeps.requests.reject(tripId, r.id, reason: reason));

  Future<bool> remove(ExpenseRequest r) => _act(r.id, () => ExpenseDeps.requests.remove(tripId, r.id));

  Future<bool> _act(String id, Future<BuddyResult<Object?>> Function() call) async {
    if (busy.contains(id)) return false;
    busy.add(id);
    try {
      final r = await call();
      if (isClosed) return false;
      switch (r) {
        case BuddyOk():
          // This screen listens too, so the bump reloads it.
          BuddyLive.expenses(tripId).value++;
          return true;
        case BuddyOffline():
          ExpenseDeps.offline();
        case BuddyRefused(:final type, :final message):
          if (type == BuddyErrorTypes.tripExpensesFrozen) {
            ExpenseDeps.toast(ExpenseStrings.frozenToast);
          } else {
            ExpenseDeps.toast(ErrorMessages.isLimit(r) ? ErrorMessages.messageFor(r) ?? '' : message ?? BuddySharedStrings.somethingWrong);
          }
          await reload();
        case BuddyFailed():
          ExpenseDeps.toast(BuddySharedStrings.somethingWrong);
      }
      return false;
    } finally {
      busy.remove(id);
    }
  }
}
