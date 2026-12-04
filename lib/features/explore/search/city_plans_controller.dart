import 'dart:async';

import 'package:get/get.dart';

import '../../../utils/paged_list_controller.dart';
import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../../outings/models/outing_models.dart';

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

  final near = Rxn<PagedListController<Outing>>();

  final moreFailed = false.obs;
  // Observable: the last page can be empty, and then nothing else changes.
  final _cursor = RxnString();
  int _seq = 0;
  int _moreSeq = -1;

  int get cityKey => _cityKey;
  DateTime? get from => _from;
  DateTime? get to => _to;
  String? get who => _who;
  bool get hasMore => _cursor.value != null;
  bool get hasDates => _from != null && _to != null;

  Future<void> open() => _reload();

  @override
  Future<void> refresh() => _reload(force: true);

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
    _cursor.value = null;
    moreFailed.value = false;
    _dropNear();
    return _reload();
  }

  // Paging state changes only when page 1 answers, so a failed refresh keeps paging.
  Future<void> _reload({bool force = false}) async {
    final seq = ++_seq;
    state.value = FeedLoad.loading;
    final r = await _repo.feed(all: true, cityKey: _cityKey, from: _from, to: _to, who: _who, limit: pageSize, force: force);
    if (seq != _seq) return;
    if (r is OutingOk<OutingPageOf<Outing>>) _dropNear();
    _take(r, replace: true, force: force);
    // A page can be empty and still have a cursor: there is nothing to scroll, so ask on at once.
    if (items.isEmpty && hasMore && !moreFailed.value) await loadMore();
  }

  void _take(OutingResult<OutingPageOf<Outing>> r, {required bool replace, bool force = false, String? sent}) {
    switch (r) {
      case OutingOk<OutingPageOf<Outing>>(:final value):
        if (replace) {
          moreFailed.value = false;
          items.assignAll(value.items);
        } else {
          final known = items.map((o) => o.tripId).toSet();
          items.addAll(value.items.where((o) => known.add(o.tripId)));
        }
        _cursor.value = value.nextCursor == sent ? null : value.nextCursor;
        state.value = FeedLoad.ready;
        if (!hasMore) _startNear(force: force);
      case OutingErr<OutingPageOf<Outing>>(:final failure):
        if (!replace) {
          moreFailed.value = true;
          return;
        }
        if (items.isEmpty) {
          _cursor.value = null;
          moreFailed.value = false;
          state.value = failure is OutingOffline ? FeedLoad.offline : FeedLoad.failed;
        } else {
          state.value = FeedLoad.ready;
        }
    }
  }

  void _startNear({required bool force}) {
    if (near.value != null) return;
    final cityKey = _cityKey;
    final from = _from;
    final to = _to;
    final who = _who;
    final own = items.map((o) => o.tripId).toSet();
    final list = PagedListController<Outing>(
      fetch: (cursor, {force = false}) async => (await _repo.feed(
              all: true, cityKey: cityKey, around: true, from: from, to: to, who: who, cursor: cursor, limit: pageSize, force: force))
          .toKeysetPage(),
      idOf: (o) => o.tripId,
      visible: (o) => !own.contains(o.tripId),
    );
    near.value = list;
    unawaited(force ? list.refresh() : list.load());
  }

  void _dropNear() {
    final old = near.value;
    near.value = null;
    old?.dispose();
  }

  /// The next city page, one request at a time; a page that adds no row is followed at once. After the city list, "Near".
  Future<void> loadMore() async {
    if (state.value == FeedLoad.loading) return;
    if (_cursor.value == null) {
      await near.value?.loadMore();
      return;
    }
    final seq = _seq;
    if (_moreSeq == seq || moreFailed.value) return;
    _moreSeq = seq;
    try {
      var cursor = _cursor.value;
      while (cursor != null) {
        final before = items.length;
        final r = await _repo.feed(all: true, cityKey: _cityKey, from: _from, to: _to, who: _who, cursor: cursor, limit: pageSize);
        if (seq != _seq) return;
        _take(r, replace: false, sent: cursor);
        if (moreFailed.value || items.length > before) return;
        cursor = _cursor.value;
      }
    } finally {
      if (_moreSeq == seq) _moreSeq = -1;
    }
  }

  Future<void> retryMore() {
    moreFailed.value = false;
    return loadMore();
  }

  @override
  void onClose() {
    _dropNear();
    super.onClose();
  }
}
