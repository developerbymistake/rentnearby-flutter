import 'package:get/get.dart';

import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../../outings/models/outing_models.dart';
import '../explore_route_names.dart';
import '../models/explore_models.dart';

/// E-L0 Trending (one page, `sort=popular`) and E-L1 Upcoming (keyset, `sort=start`) of the mixed feed.
class ExplorePlansListController extends GetxController {
  ExplorePlansListController(this.mode, {OutingRepository? repository}) : _repo = repository ?? OutingRepository.instance;

  final ExplorePlansMode mode;
  final OutingRepository _repo;

  static const int trendingLimit = 30;
  static const int pageSize = 20;

  final items = <Outing>[].obs;
  final state = FeedLoad.idle.obs;
  String? _cursor;
  bool _done = false;
  int _seq = 0;
  bool _moreRunning = false;

  bool get hasMore => !_done && _cursor != null;

  FeedSort get _sort => mode == ExplorePlansMode.trending ? FeedSort.popular : FeedSort.start;

  int get _limit => mode == ExplorePlansMode.trending ? trendingLimit : pageSize;

  Future<void> open() => _reload(force: false);

  Future<void> reload() => _reload(force: true);

  Future<void> _reload({required bool force}) async {
    final seq = ++_seq;
    if (items.isEmpty) state.value = FeedLoad.loading;
    final r = await _repo.feed(all: true, sort: _sort, limit: _limit, force: force);
    if (isClosed || seq != _seq) return;
    switch (r) {
      case OutingOk<OutingPageOf<Outing>>(:final value):
        items.assignAll(value.items);
        _cursor = mode == ExplorePlansMode.trending ? null : value.nextCursor;
        _done = _cursor == null;
        state.value = FeedLoad.ready;
      case OutingErr<OutingPageOf<Outing>>(:final failure):
        if (items.isEmpty) {
          _done = true;
          state.value = failure is OutingOffline ? FeedLoad.offline : FeedLoad.failed;
        } else {
          state.value = FeedLoad.ready;
        }
    }
  }

  /// Next keyset page of Upcoming; a reload started meanwhile drops the answer (seq guard).
  Future<void> loadMore() async {
    final cursor = _cursor;
    if (_moreRunning || _done || cursor == null || state.value != FeedLoad.ready) return;
    _moreRunning = true;
    final seq = _seq;
    try {
      final r = await _repo.feed(all: true, sort: _sort, cursor: cursor, limit: _limit);
      if (isClosed || seq != _seq) return;
      if (r case OutingOk<OutingPageOf<Outing>>(:final value)) {
        final known = items.map((o) => o.tripId).toSet();
        items.addAll(value.items.where((o) => known.add(o.tripId)));
        _cursor = value.nextCursor;
        _done = _cursor == null;
      }
    } finally {
      _moreRunning = false;
    }
  }
}
