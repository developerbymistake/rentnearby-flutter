import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../../config/error_messages.dart';
import '../../buddy_live.dart';
import '../../../../utils/keyset_page.dart';
import '../../../../utils/paged_list_controller.dart';
import '../../shared/buddy_result.dart';
import '../../shared/models/person_models.dart';
import '../../shared/strings_shared.dart';
import '../ledger_deps.dart';
import '../ledger_rules.dart';
import '../models/ledger_models.dart';

enum LedgerLoad { loading, ready, failed, gone }

class TripBalancesController extends GetxController with WidgetsBindingObserver {
  TripBalancesController(this.tripId);

  final String tripId;
  final Rx<TripBalances?> balances = Rx<TripBalances?>(null);
  final Rx<LedgerLoad> status = LedgerLoad.loading.obs;
  final RxBool offline = false.obs;
  String? failedLine;
  final RxSet<String> changed = <String>{}.obs;
  final Rx<LedgerRace> race = LedgerRace.none.obs;
  final RxSet<String> busy = <String>{}.obs;
  final RxSet<String> reminded = <String>{}.obs;
  /// Older payment rows than the balance answer lists; null when it lists them all. Loaded as the end comes near.
  final Rx<PagedListController<PaymentRow>?> earlier = Rx<PagedListController<PaymentRow>?>(null);
  final RxList<MoneyPerson> earlierPeople = <MoneyPerson>[].obs;
  String? _earlierFrom;
  final Map<String, String> _opIds = {};
  Future<void>? _loading;
  bool _keepMarks = false;
  Worker? _live;
  Worker? _gone;

  static final Map<String, int> _users = {};

  static TripBalancesController of(String tripId) =>
      Get.isRegistered<TripBalancesController>(tag: tripId) ? Get.find<TripBalancesController>(tag: tripId) : Get.put(TripBalancesController(tripId), tag: tripId);

  static TripBalancesController? maybeOf(String tripId) =>
      Get.isRegistered<TripBalancesController>(tag: tripId) ? Get.find<TripBalancesController>(tag: tripId) : null;

  static TripBalancesController acquire(String tripId) {
    _users[tripId] = (_users[tripId] ?? 0) + 1;
    return of(tripId);
  }

  static void release(String tripId) {
    final n = (_users[tripId] ?? 1) - 1;
    if (n > 0) {
      _users[tripId] = n;
      return;
    }
    _users.remove(tripId);
    if (Get.isRegistered<TripBalancesController>(tag: tripId)) Get.delete<TripBalancesController>(tag: tripId);
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _live = ever(BuddyLive.expenses(tripId), (_) => reloadFresh());
    _gone = ever<String?>(BuddyLive.goneTrip, (id) {
      if (id == tripId) reloadFresh();
    });
    reload();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _live?.dispose();
    _gone?.dispose();
    earlier.value?.dispose();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) reload();
  }

  Future<void> reload() => _loading ??= _load().whenComplete(() => _loading = null);

  Future<void> reloadFresh() async {
    final running = _loading;
    if (running != null) {
      final keep = _keepMarks;
      await running;
      if (isClosed) return;
      _keepMarks = keep;
    }
    return reload();
  }

  Future<void> _load() async {
    if (balances.value == null) status.value = LedgerLoad.loading;
    final r = await LedgerDeps.api.balances(tripId);
    if (isClosed) return;
    switch (r) {
      case BuddyOk(:final value):
        _resetEarlier(value.earlierCursor);
        balances.value = value;
        BuddyLive.seenBalancesVersion(tripId, value.balancesVersion);
        offline.value = false;
        status.value = LedgerLoad.ready;
        if (_keepMarks) {
          _keepMarks = false;
        } else {
          changed.clear();
          race.value = LedgerRace.none;
        }
      case BuddyRefused(:final statusCode):
        failedLine = ErrorMessages.isLimit(r) ? ErrorMessages.messageFor(r) : BuddySharedStrings.tryAgain;
        if (statusCode == 404 || statusCode == 403) {
          status.value = LedgerLoad.gone;
        } else if (balances.value == null) {
          status.value = LedgerLoad.failed;
        }
      case BuddyOffline():
        failedLine = null;
        offline.value = true;
        if (balances.value == null) status.value = LedgerLoad.failed;
      case BuddyFailed():
        failedLine = BuddySharedStrings.tryAgain;
        if (balances.value == null) status.value = LedgerLoad.failed;
    }
  }

  // The older rows start where the balance answer ends: they restart only when that point moves.
  void _resetEarlier(String? from) {
    if (from == _earlierFrom) return;
    _earlierFrom = from;
    earlier.value?.dispose();
    earlierPeople.clear();
    earlier.value = from == null
        ? null
        : PagedListController<PaymentRow>(
            fetch: (cursor, {force = false}) => _fetchEarlier(from, cursor),
            idOf: (r) => r.paymentId ?? '${r.fromUserId}>${r.toUserId}@${r.saidPaidAt?.toIso8601String()}',
          );
  }

  Future<KeysetPage<PaymentRow>> _fetchEarlier(String from, String? cursor) async {
    final r = await LedgerDeps.api.earlier(tripId, cursor ?? from);
    switch (r) {
      case BuddyOk(:final value):
        if (!isClosed && from == _earlierFrom) {
          final known = {for (final p in earlierPeople) p.userId};
          earlierPeople.addAll([for (final p in value.people) if (known.add(p.userId)) p]);
        }
        return KeysetPage(items: value.items, nextCursor: value.nextCursor);
      case BuddyOffline():
        throw const PagedOffline();
      default:
        throw r;
    }
  }

  bool begin(String key) {
    if (busy.contains(key)) return false;
    busy.add(key);
    return true;
  }

  void end(String key) => busy.remove(key);

  bool isBusy(PaymentRow r) => busy.contains(LedgerRules.rowKey(r));

  String opIdFor(PaymentRow r) => _opIds.putIfAbsent('${LedgerRules.rowKey(r)}#${r.amount}', LedgerDeps.newOpId);

  void dropOpId(PaymentRow r) => _opIds.remove('${LedgerRules.rowKey(r)}#${r.amount}');

  void markChanged(PaymentRow r) {
    changed.add(LedgerRules.rowKey(r));
    _keepMarks = true;
  }

  void markRace(LedgerRace value) {
    race.value = value;
    _keepMarks = true;
  }

  void clearMarks() {
    changed.clear();
    race.value = LedgerRace.none;
  }

  bool reminderOff(PaymentRow r) => r.reminderSentToday || reminded.contains(LedgerRules.rowKey(r));
}
