import 'package:get/get.dart';

import '../../../utils/paged_list_controller.dart';
import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../../outings/models/outing_models.dart';
import '../explore_route_names.dart';
import '../models/explore_models.dart';

/// E-L0 Trending (`sort=popular`, on [trending]) and E-L1 Upcoming (`sort=start`) of the mixed feed, both keyset paged.
class ExplorePlansListController extends GetxController {
  ExplorePlansListController(this.mode, {OutingRepository? repository}) : _repo = repository ?? OutingRepository.instance;

  final ExplorePlansMode mode;
  final OutingRepository _repo;

  static const int pageSize = 20;

  static const int upcomingDays = 20;

  /// The Trending list; null for Upcoming.
  late final PagedListController<Outing>? trending = mode != ExplorePlansMode.trending
      ? null
      : PagedListController<Outing>(
          fetch: (cursor, {force = false}) async =>
              (await _repo.feed(all: true, sort: FeedSort.popular, cursor: cursor, limit: pageSize, force: force)).toKeysetPage(),
          idOf: (o) => o.tripId,
        );

  late final RxList<Outing> items = trending?.items ?? <Outing>[].obs;
  final state = FeedLoad.idle.obs;
  String? _cursor;
  bool _done = false;
  int _seq = 0;
  bool _moreRunning = false;

  bool get hasMore => trending?.hasMore ?? (!_done && _cursor != null);

  Future<void> open() {
    final t = trending;
    return t == null ? _reload(force: false) : _runTrending(t, () => t.load(clear: false));
  }

  Future<void> reload() {
    final t = trending;
    return t == null ? _reload(force: true) : _runTrending(t, t.refresh);
  }

  Future<void> _runTrending(PagedListController<Outing> t, Future<void> Function() run) async {
    if (items.isEmpty) state.value = FeedLoad.loading;
    await run();
    if (isClosed) return;
    state.value = switch (t.state.value) {
      PagedState.ready => FeedLoad.ready,
      PagedState.offline => FeedLoad.offline,
      PagedState.failed => FeedLoad.failed,
      PagedState.idle || PagedState.loading => FeedLoad.loading,
    };
  }

  Future<void> _reload({required bool force}) async {
    final seq = ++_seq;
    if (items.isEmpty) state.value = FeedLoad.loading;
    final r = await _repo.feed(all: true, sort: FeedSort.start, days: upcomingDays, limit: pageSize, force: force);
    if (isClosed || seq != _seq) return;
    switch (r) {
      case OutingOk<OutingPageOf<Outing>>(:final value):
        items.assignAll(value.items);
        _cursor = value.nextCursor;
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

  /// Next keyset page; a reload started meanwhile drops the answer (seq guard).
  Future<void> loadMore() async {
    final t = trending;
    if (t != null) return t.loadMore();
    final cursor = _cursor;
    if (_moreRunning || _done || cursor == null || state.value != FeedLoad.ready) return;
    _moreRunning = true;
    final seq = _seq;
    try {
      final r = await _repo.feed(all: true, sort: FeedSort.start, days: upcomingDays, cursor: cursor, limit: pageSize);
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

  /// For the screen that made this controller.
  void close() => trending?.dispose();
}
