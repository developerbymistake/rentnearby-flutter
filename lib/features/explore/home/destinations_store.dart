import 'package:get/get.dart';

import '../../owner_core/data/single_flight.dart';
import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/data/outing_cache.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../models/explore_models.dart';

/// `GET /trips/destinations` for the E-D1 grid and the search rail: one copy per user, 5 min memo, single flight.
class DestinationsStore extends GetxController {
  DestinationsStore({OutingRepository? repository, DateTime Function()? clock, String? Function()? userIdOf})
      : _repo = repository ?? OutingRepository.instance,
        _clock = clock ?? DateTime.now,
        _userIdOf = userIdOf ?? (() => OutingCache.instance.userId);

  static DestinationsStore? get maybe => Get.isRegistered<DestinationsStore>() ? Get.find<DestinationsStore>() : null;

  static DestinationsStore get to => maybe ?? Get.put(DestinationsStore());

  static const Duration memo = Duration(minutes: 5);
  static const int limit = 30;

  final OutingRepository _repo;
  final DateTime Function() _clock;
  final String? Function() _userIdOf;

  final items = <Destination>[].obs;
  final state = FeedLoad.idle.obs;

  final _flight = SingleFlight<void>();
  DateTime? _loadedAt;
  String? _loadedFor;

  bool get _fresh {
    final at = _loadedAt;
    return at != null && _loadedFor == _userIdOf() && _clock().difference(at) < memo;
  }

  Future<void> load({bool force = false}) {
    if (!force && _fresh) return Future.value();
    return _flight.run(() => _load(force));
  }

  Future<void> _load(bool force) async {
    final user = _userIdOf();
    if (user != _loadedFor) {
      items.clear();
      _loadedAt = null;
    }
    if (items.isEmpty) state.value = FeedLoad.loading;
    final r = await _repo.destinations(limit: limit, force: force);
    if (isClosed || user != _userIdOf()) return;
    switch (r) {
      case OutingOk<List<Destination>>(:final value):
        _loadedAt = _clock();
        _loadedFor = user;
        items.assignAll(value);
        state.value = FeedLoad.ready;
      case OutingErr<List<Destination>>(:final failure):
        if (items.isEmpty) {
          state.value = failure is OutingOffline ? FeedLoad.offline : FeedLoad.failed;
        } else {
          state.value = FeedLoad.ready;
        }
    }
  }

  void clear() {
    items.clear();
    state.value = FeedLoad.idle;
    _loadedAt = null;
    _loadedFor = null;
  }
}
