import 'package:get/get.dart';

import '../../../utils/paged_list_controller.dart';
import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../../outings/models/outing_models.dart';
import '../explore_route_names.dart';
import '../models/explore_models.dart';

/// E-L0 Trending (`sort=popular`, on [trending]) and E-L1 Upcoming (`sort=start`), both keyset paged. `kind=all` without a city is plans only on the server.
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
  int? _moreSeq;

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
        if (items.isEmpty && hasMore) await loadMore();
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
    final seq = _seq;
    var sent = _cursor;
    if (_moreSeq == seq || _done || sent == null || state.value != FeedLoad.ready) return;
    _moreSeq = seq;
    final before = items.length;
    try {
      // A merged page can be empty and still have a cursor: ask on until a row, the end or a failure.
      while (sent != null && items.length == before) {
        final r = await _repo.feed(all: true, sort: FeedSort.start, days: upcomingDays, cursor: sent, limit: pageSize);
        if (isClosed || seq != _seq) return;
        if (r is! OutingOk<OutingPageOf<Outing>>) return;
        final value = r.value;
        final known = items.map((o) => o.tripId).toSet();
        items.addAll(value.items.where((o) => known.add(o.tripId)));
        _cursor = value.nextCursor == sent ? null : value.nextCursor;
        _done = _cursor == null;
        sent = _cursor;
      }
    } finally {
      if (_moreSeq == seq) _moreSeq = null;
    }
  }

  /// For the screen that made this controller.
  void close() => trending?.dispose();
}
