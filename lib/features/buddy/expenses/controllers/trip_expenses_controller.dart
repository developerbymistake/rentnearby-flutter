import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../../config/error_messages.dart';
import '../../buddy_error_types.dart';
import '../../buddy_live.dart';
import '../../shared/buddy_result.dart';
import '../../shared/models/person_models.dart';
import '../../shared/strings_shared.dart';
import '../data/expense_list_cache.dart';
import '../data/expenses_api.dart';
import '../expense_deps.dart';
import '../expense_strings.dart';
import '../models/expense_models.dart';

enum ExpenseLoad { loading, ready, failed, gone }

class TripExpensesController extends GetxController with WidgetsBindingObserver {
  TripExpensesController(this.tripId, {this._api, ExpenseList? initial}) {
    if (initial != null) _apply(initial);
  }

  final String tripId;
  final ExpensesApi? _api;
  final Rx<ExpenseList?> list = Rx<ExpenseList?>(null);
  final RxList<ExpenseItem> items = <ExpenseItem>[].obs;
  final Rx<ExpenseLoad> status = ExpenseLoad.loading.obs;
  final RxBool expanded = false.obs;
  final RxBool loadingMore = false.obs;
  final RxInt tab = 0.obs;
  final RxSet<String> skipped = <String>{}.obs;
  final RxBool skipping = false.obs;
  final RxBool fromCache = false.obs;
  /// Line under "Could not load" when the failure was not the network; null keeps the network line.
  String? failedLine;
  bool latePromptHandled = false;
  bool formerHandled = false;
  String? _cursor;
  Worker? _worker;
  Worker? _gone;
  Future<void>? _loading;
  bool _again = false;

  ExpensesApi get api => _api ?? ExpenseDeps.api;

  static TripExpensesController? maybeOf(String tripId) =>
      Get.isRegistered<TripExpensesController>(tag: tripId) ? Get.find<TripExpensesController>(tag: tripId) : null;

  static final Map<String, int> _users = {};

  static TripExpensesController acquire(String tripId, {ExpenseList? initial}) {
    _users[tripId] = (_users[tripId] ?? 0) + 1;
    return maybeOf(tripId) ?? Get.put(TripExpensesController(tripId, initial: initial), tag: tripId);
  }

  static void release(String tripId) {
    final n = (_users[tripId] ?? 1) - 1;
    if (n > 0) {
      _users[tripId] = n;
      return;
    }
    _users.remove(tripId);
    if (Get.isRegistered<TripExpensesController>(tag: tripId)) Get.delete<TripExpensesController>(tag: tripId);
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _worker = ever(BuddyLive.expenses(tripId), (_) => reload());
    _gone = ever<String?>(BuddyLive.goneTrip, (id) {
      if (id == tripId) reload();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) reload();
  }

  /// Pull to refresh: the money box and balances re-read too.
  Future<void> refreshAll() async {
    BuddyLive.expenses(tripId).value++;
    await Future<void>.value();
    await (_loading ?? reload());
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _gone?.dispose();
    _worker?.dispose();
    super.onClose();
  }

  bool get isOwner => list.value?.isOwner ?? false;
  bool get frozen => list.value?.frozen ?? false;
  bool get isOpen => list.value?.isOpen ?? true;
  bool get canAdd => isOwner && isOpen && !frozen;
  bool get canSend => !isOwner && (list.value?.canRequest ?? false) && !frozen && isOpen;
  bool get hasMore => _cursor != null;

  List<MoneyPerson> get travellers => list.value?.travellers ?? const [];

  int get currentTravellers => travellers.where((p) => !p.isFormer && !p.isDeleted).length;

  ExpenseSuggestion? get suggestion {
    final l = list.value;
    if (l == null || !canAdd) return null;
    for (final s in l.suggestions) {
      if (!skipped.contains(s.sourceId)) return s;
    }
    return null;
  }

  String headerLine() {
    final l = list.value;
    if (l == null) return '';
    if (!l.isOwner) return ExpenseStrings.headerViewer(l.tripTitle, l.ownerName);
    final end = l.endDate;
    if (l.tripEnded && end != null) return ExpenseStrings.headerEnded(l.tripTitle, end);
    return ExpenseStrings.headerOwner(l.tripTitle, l.dayToday);
  }

  void _apply(ExpenseList value) {
    list.value = value;
    items.assignAll(value.items);
    _cursor = value.nextCursor;
    BuddyLive.seenBalancesVersion(tripId, value.balancesVersion);
    status.value = ExpenseLoad.ready;
  }

  // A reload asked while one is running runs once more, so a write is never hidden by an older read.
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
    final r = await api.list(tripId);
    if (isClosed) return;
    switch (r) {
      case BuddyOk<ExpenseList>(:final value):
        fromCache.value = false;
        _apply(value);
        if (!value.isFormer) ExpenseListCache.save(value);
        if (expanded.value) await _loadRest();
      case BuddyRefused<ExpenseList>(:final type) when type == BuddyErrorTypes.tripNotFound || type == BuddyErrorTypes.notOnTrip:
        status.value = ExpenseLoad.gone;
      case BuddyOffline<ExpenseList>():
        failedLine = null;
        if (list.value == null) {
          final cached = ExpenseListCache.read(tripId);
          if (cached != null) {
            _apply(cached);
            fromCache.value = true;
          } else {
            status.value = ExpenseLoad.failed;
          }
        }
      default:
        failedLine = ErrorMessages.isLimit(r) ? ErrorMessages.messageFor(r) : BuddySharedStrings.tryAgain;
        if (list.value == null) status.value = ExpenseLoad.failed;
    }
  }

  Future<void> _loadRest() async {
    while (_cursor != null && !isClosed) {
      final r = await api.list(tripId, cursor: _cursor);
      if (r is! BuddyOk<ExpenseList>) return;
      final known = items.map((i) => i.id).toSet();
      items.addAll(r.value.items.where((i) => !known.contains(i.id)));
      _cursor = r.value.nextCursor;
    }
  }

  Future<void> showAll() async {
    expanded.value = true;
    if (_cursor == null || loadingMore.value) return;
    loadingMore.value = true;
    try {
      await _loadRest();
    } finally {
      loadingMore.value = false;
    }
  }

  Future<void> skipSuggestion(ExpenseSuggestion s) async {
    if (skipping.value) return;
    skipping.value = true;
    try {
      final r = await api.skipSuggestion(tripId, kind: s.kind, sourceId: s.sourceId);
      if (isClosed) return;
      switch (r) {
        case BuddyOk<void>():
          skipped.add(s.sourceId);
        case BuddyOffline<void>(slow: false):
          ExpenseDeps.offline();
        case BuddyRefused<void>(:final type) when type == BuddyErrorTypes.tripExpensesFrozen:
          ExpenseDeps.toast(ExpenseStrings.frozenToast);
          await reload();
        default:
          _toastFailure(r, ErrorMessages.couldNotSkip);
      }
    } finally {
      skipping.value = false;
    }
  }

  Future<bool> keepLate(String userId) async {
    final r = await api.keepLateJoin(tripId, userId);
    if (isClosed) return false;
    switch (r) {
      case BuddyOk<void>():
        await reload();
        return true;
      case BuddyOffline<void>(slow: false):
        ExpenseDeps.offline();
      case BuddyRefused<void>(:final type) when type == BuddyErrorTypes.tripExpensesFrozen:
        ExpenseDeps.toast(ExpenseStrings.frozenToast);
        await reload();
      default:
        _toastFailure(r, ErrorMessages.couldNotSaveChoice);
        await reload();
    }
    return false;
  }

  static void _toastFailure(BuddyResult<Object?> r, String own) {
    final e = AppError.of(r);
    if (e.kind == ErrorKind.signedOut) return;
    final line = e.kind == ErrorKind.slow || ErrorMessages.isLimit(r) ? ErrorMessages.messageFor(r) : own;
    if (line != null) ExpenseDeps.toast(line);
  }
}
