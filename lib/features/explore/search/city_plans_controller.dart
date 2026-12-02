import 'package:get/get.dart';

import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../../outings/models/outing_models.dart';

/// Plans and events of one city (`/trips/feed?kind=all&cityKey`), keyset paged: S7 with no filter, the Plans tab of S8
/// with dates and the join rule. The server decides which events the viewer may see (EXPLORE_ARCH Z5).
class CityPlansController extends GetxController {
  CityPlansController({required int cityKey, DateTime? from, DateTime? to, String? who, OutingRepository? repository})
      : _repo = repository ?? OutingRepository.instance {
    _cityKey = cityKey;
    _from = from != null && to != null ? from : null;
    _to = from != null && to != null ? to : null;
    _who = who;
  }

  final OutingRepository _repo;

  static const int pageSize = 20;

  late int _cityKey;
  DateTime? _from;
  DateTime? _to;
  String? _who;

  final items = <Outing>[].obs;
  final state = FeedLoad.idle.obs;
  String? _cursor;
  bool _done = false;
  int _seq = 0;
  bool _moreRunning = false;

  int get cityKey => _cityKey;
  DateTime? get from => _from;
  DateTime? get to => _to;
  String? get who => _who;
  bool get hasMore => !_done && _cursor != null;
  bool get hasDates => _from != null && _to != null;

  Future<void> open() => _reload();

  @override
  Future<void> refresh() => _reload(force: true);

  /// A new place, dates or join rule: the list restarts (dates go as a pair or not at all).
  Future<void> setQuery({required int cityKey, DateTime? from, DateTime? to, String? who}) {
    final pair = from != null && to != null;
    final f = pair ? from : null;
    final t = pair ? to : null;
    if (cityKey == _cityKey && f == _from && t == _to && who == _who && state.value != FeedLoad.idle) return Future.value();
    _cityKey = cityKey;
    _from = f;
    _to = t;
    _who = who;
    items.clear();
    return _reload();
  }

  Future<void> _reload({bool force = false}) async {
    final seq = ++_seq;
    state.value = FeedLoad.loading;
    _cursor = null;
    _done = false;
    final r = await _repo.feed(all: true, cityKey: _cityKey, from: _from, to: _to, who: _who, limit: pageSize, force: force);
    if (seq != _seq) return;
    _take(r, replace: true);
  }

  void _take(OutingResult<OutingPageOf<Outing>> r, {required bool replace}) {
    switch (r) {
      case OutingOk<OutingPageOf<Outing>>(:final value):
        if (replace) {
          items.assignAll(value.items);
        } else {
          final known = items.map((o) => o.tripId).toSet();
          items.addAll(value.items.where((o) => known.add(o.tripId)));
        }
        _cursor = value.nextCursor;
        _done = value.nextCursor == null;
        state.value = FeedLoad.ready;
      case OutingErr<OutingPageOf<Outing>>(:final failure):
        _done = true;
        if (items.isEmpty) {
          state.value = failure is OutingOffline ? FeedLoad.offline : FeedLoad.failed;
        } else {
          state.value = FeedLoad.ready;
        }
    }
  }

  /// Next page; a reload started meanwhile drops the answer.
  Future<void> loadMore() async {
    final cursor = _cursor;
    if (_moreRunning || _done || cursor == null || state.value == FeedLoad.loading) return;
    _moreRunning = true;
    final seq = _seq;
    try {
      final r = await _repo.feed(all: true, cityKey: _cityKey, from: _from, to: _to, who: _who, cursor: cursor, limit: pageSize);
      if (seq == _seq) _take(r, replace: false);
    } finally {
      _moreRunning = false;
    }
  }
}
