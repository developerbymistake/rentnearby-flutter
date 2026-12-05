import 'package:get/get.dart';

import '../../../utils/paged_list_controller.dart';
import '../../owner_core/data/single_flight.dart';
import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/data/outing_cache.dart';
import '../../outings/data/outing_repository.dart';
import '../../trip/models/trip_city_model.dart';
import '../../trip/widgets/trip_popular_rail.dart';
import '../models/explore_models.dart';

/// `GET /trips/destinations` for the E-D1 grid (20 a page) and the search rail (the first 20): one copy per user, 5 min
/// memo, single flight.
class DestinationsStore extends GetxController {
  DestinationsStore({OutingRepository? repository, DateTime Function()? clock, String? Function()? userIdOf})
      : _repo = repository ?? OutingRepository.instance,
        _clock = clock ?? DateTime.now,
        _userIdOf = userIdOf ?? (() => OutingCache.instance.userId);

  static DestinationsStore? get maybe => Get.isRegistered<DestinationsStore>() ? Get.find<DestinationsStore>() : null;

  static DestinationsStore get to => maybe ?? Get.put(DestinationsStore(), permanent: true);

  static PopularRailCity tileOf(Destination d) {
    final c = d.toTileCity();
    if (d.activePlans > 0) return (city: c, activePlans: d.activePlans);
    return (
      city: TripCityModel(cityKey: c.cityKey, name: c.name, stateName: '', latitude: 0, longitude: 0, imageUrl: c.imageUrl, coverUrl: c.coverUrl, isPopularDestination: true),
      activePlans: null,
    );
  }

  static const Duration memo = Duration(minutes: 5);
  static const int pageSize = 20;

  final OutingRepository _repo;
  final DateTime Function() _clock;
  final String? Function() _userIdOf;

  late final PagedListController<Destination> pages = PagedListController<Destination>(
    fetch: (cursor, {force = false}) async => (await _repo.destinationsPage(cursor: cursor, force: force)).toKeysetPage(),
    idOf: (d) => '${d.cityKey}',
  );

  RxList<Destination> get items => pages.items;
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
    final otherUser = user != _loadedFor;
    if (otherUser) {
      items.clear();
      _loadedAt = null;
    }
    if (items.isEmpty) state.value = FeedLoad.loading;
    await (otherUser ? pages.load() : (force ? pages.refresh() : pages.load(clear: false)));
    if (isClosed) return;
    if (user != _userIdOf()) {
      items.clear();
      state.value = FeedLoad.idle;
      return;
    }
    if (pages.state.value == PagedState.ready && pages.error == null) {
      _loadedAt = _clock();
      _loadedFor = user;
    }
    state.value = switch (pages.state.value) {
      PagedState.ready => FeedLoad.ready,
      PagedState.offline => FeedLoad.offline,
      PagedState.failed => FeedLoad.failed,
      PagedState.idle || PagedState.loading => FeedLoad.loading,
    };
  }

  /// The next page of the grid.
  Future<void> loadMore() => pages.loadMore();

  void clear() {
    items.clear();
    state.value = FeedLoad.idle;
    _loadedAt = null;
    _loadedFor = null;
  }

  @override
  void onClose() {
    pages.dispose();
    super.onClose();
  }
}
