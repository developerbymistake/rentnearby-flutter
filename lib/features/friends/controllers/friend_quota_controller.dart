import 'package:get/get.dart';

import '../../outings/data/outing_errors.dart';
import '../data/friends_api.dart';
import '../models/friend_models.dart';

/// `GET /friends/quota`, read when the own profile opens and after a refused send; drives P1b and the P7 countdown.
class FriendQuotaController extends GetxController {
  FriendQuotaController({FriendsApi? api}) : _api = api;

  static FriendQuotaController get to =>
      Get.isRegistered<FriendQuotaController>() ? Get.find<FriendQuotaController>() : Get.put(FriendQuotaController(), permanent: true);

  final FriendsApi? _api;
  final quota = Rxn<FriendQuota>();

  /// Server clock minus device clock at the last answer (countdowns run on the server clock).
  Duration skew = Duration.zero;
  int _gen = 0;
  bool _running = false;

  FriendsApi get api => _api ?? FriendsApi.instance;

  DateTime serverNow([DateTime? deviceNow]) => (deviceNow ?? DateTime.now()).toUtc().add(skew);

  Future<void> load() async {
    if (_running) return;
    _running = true;
    final gen = ++_gen;
    try {
      final r = await api.quota();
      if (gen != _gen) return;
      if (r case OutingOk<FriendQuota>(:final value)) apply(value);
    } finally {
      _running = false;
    }
  }

  void apply(FriendQuota q) {
    skew = q.skewFrom(DateTime.now());
    quota.value = q;
  }

  /// A `FriendDailyLimit` refusal carries the same numbers: the banner shows at once, no second call.
  void applyDailyLimit(FriendLimitData d) {
    final cur = quota.value;
    if (d.serverNow != null) skew = d.serverNow!.difference(DateTime.now().toUtc());
    quota.value = FriendQuota(
      used: d.used,
      max: d.max,
      availableAt: d.availableAt,
      waiting: cur?.waiting ?? 0,
      waitingMax: cur?.waitingMax ?? 0,
      waitingFreesAt: cur?.waitingFreesAt,
      canUpgrade: d.canUpgrade,
      heldUntil: cur?.heldUntil,
      serverNow: d.serverNow,
    );
  }

  /// Time left until the next free request, on the server clock; null when nothing is waiting.
  Duration? leftUntil(DateTime? at, [DateTime? deviceNow]) {
    if (at == null) return null;
    final left = at.toUtc().difference(serverNow(deviceNow));
    return left.isNegative ? null : left;
  }

  bool get dailyBlocked {
    final q = quota.value;
    return q != null && q.dailyReached && leftUntil(q.availableAt) != null;
  }

  void bumpSent() {
    final q = quota.value;
    if (q == null) return;
    quota.value = FriendQuota(
      used: q.used + 1,
      max: q.max,
      availableAt: q.availableAt,
      waiting: q.waiting + 1,
      waitingMax: q.waitingMax,
      waitingFreesAt: q.waitingFreesAt,
      canUpgrade: q.canUpgrade,
      heldUntil: q.heldUntil,
      serverNow: q.serverNow,
    );
  }

  void dropWaiting() {
    final q = quota.value;
    if (q == null || q.waiting <= 0) return;
    quota.value = FriendQuota(
      used: q.used,
      max: q.max,
      availableAt: q.availableAt,
      waiting: q.waiting - 1,
      waitingMax: q.waitingMax,
      waitingFreesAt: q.waitingFreesAt,
      canUpgrade: q.canUpgrade,
      heldUntil: q.heldUntil,
      serverNow: q.serverNow,
    );
  }

  void clear() {
    _gen++;
    quota.value = null;
    skew = Duration.zero;
  }
}
