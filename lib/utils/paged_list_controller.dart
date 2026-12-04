import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'dio_error_mapper.dart';
import 'keyset_page.dart';

/// One page of a list: the first with a null [cursor], the next with the `nextCursor` of the one before. Throws on failure.
typedef PagedFetch<T> = Future<KeysetPage<T>> Function(String? cursor, {bool force});

enum PagedState { idle, loading, ready, failed, offline }

/// For a fetch whose own layer already knows that the phone is offline.
class PagedOffline implements Exception {
  const PagedOffline();
}

/// The one keyset list of the app (Buddy_resume/search_gap/PLAN_PAGING.md section 7).
///
/// Every answer is checked against the sequence number of the call that asked for it (a stale one is dropped). A page that
/// adds no visible row while there is more continues at once, one request at a time. A cursor equal to the one just sent
/// ends the list. A failed next page keeps the rows and sets [moreFailed]: only [retryMore] (or a reload) asks again.
class PagedListController<T> extends GetxController {
  PagedListController({required PagedFetch<T> fetch, required String Function(T) idOf, bool Function(T)? visible})
      : _fetch = fetch,
        _idOf = idOf,
        _visible = visible;

  PagedFetch<T> _fetch;
  final String Function(T) _idOf;
  final bool Function(T)? _visible;

  final items = <T>[].obs;
  final state = PagedState.idle.obs;
  final loadingMore = false.obs;
  final moreFailed = false.obs;

  String? _cursor;
  Object? _error;
  int _seq = 0;
  int _firstSeq = -1;
  bool _gone = false;

  /// What the last failed call threw (screens react to a Plus refusal or a rate limit); null after a good one.
  Object? get error => _error;
  bool get hasMore => _cursor != null;
  bool get _loadingFirst => _firstSeq == _seq;

  /// Page 1. [clear] drops the rows at once; else they stay until page 1 answers.
  Future<void> load({bool clear = true}) => _first(clear: clear, force: false);

  /// Pull to refresh: page 1 again, past any cache, keeping the rows until it answers.
  @override
  Future<void> refresh() => _first(clear: false, force: true);

  Future<void> _first({required bool clear, required bool force}) async {
    if (_gone) return;
    final seq = ++_seq;
    _firstSeq = seq;
    _error = null;
    loadingMore.value = false;
    moreFailed.value = false;
    if (clear) {
      _cursor = null;
      items.clear();
    }
    if (items.isEmpty) state.value = PagedState.loading;
    await _pull(seq, null, replace: true, force: force);
    if (seq == _seq) _firstSeq = -1;
  }

  /// No-op while page 1 or a next page is in flight, after a failed one, and at the end.
  Future<void> loadMore() async {
    final cursor = _cursor;
    if (_gone || cursor == null || _loadingFirst || loadingMore.value || moreFailed.value) return;
    if (state.value != PagedState.ready) return;
    final seq = _seq;
    loadingMore.value = true;
    await _pull(seq, cursor, replace: false, force: false);
    if (seq == _seq) loadingMore.value = false;
  }

  Future<void> retryMore() {
    if (!moreFailed.value) return Future.value();
    moreFailed.value = false;
    if (items.isEmpty) state.value = PagedState.ready;
    return loadMore();
  }

  /// A new query: the rows go and page 1 of [fetch] loads.
  void setFetch(PagedFetch<T> fetch) {
    _fetch = fetch;
    unawaited(load());
  }

  void removeWhere(bool Function(T) test) {
    items.removeWhere(test);
    if (items.isEmpty && hasMore) unawaited(loadMore());
  }

  // Asks from [cursor] until a page adds a visible row, the list ends or a call fails. With [replace] the rows and the
  // cursor of the list change only then, so a refresh never blanks the list on the way.
  Future<void> _pull(int seq, String? cursor, {required bool replace, required bool force}) async {
    var sent = cursor;
    while (true) {
      final KeysetPage<T> page;
      try {
        page = await _fetch(sent, force: force);
      } catch (e) {
        if (seq == _seq) _fail(e, replace: replace);
        return;
      }
      if (seq != _seq) return;
      _error = null;
      final visible = _visible;
      final shown = visible == null ? page.items : page.items.where(visible).toList();
      final fresh = KeysetPage.appendNew<T>(replace ? <T>[] : items, shown, _idOf);
      final next = page.nextCursor == sent ? null : page.nextCursor;
      final done = fresh.isNotEmpty || next == null;
      if (!replace) {
        _cursor = next;
        if (fresh.isNotEmpty) items.addAll(fresh);
      } else if (done) {
        _cursor = next;
        items.assignAll(fresh);
        state.value = PagedState.ready;
      }
      if (done) return;
      sent = next;
    }
  }

  void _fail(Object e, {required bool replace}) {
    _error = e;
    if (!replace) moreFailed.value = true;
    if (items.isEmpty) {
      state.value = _isOffline(e) ? PagedState.offline : PagedState.failed;
    } else {
      state.value = PagedState.ready;
    }
  }

  static bool _isOffline(Object e) => e is PagedOffline || DioErrorMapper.isNetworkError(e) || (e is DioException && e.response == null);

  @override
  void onClose() {
    _gone = true;
    _seq++;
    super.onClose();
  }

  // A screen that owns the controller (not registered with Get) disposes it directly.
  @override
  void dispose() {
    _gone = true;
    _seq++;
    super.dispose();
  }
}

/// Several sources shown one after another as one list: the cursor is `index|cursor of that source`.
PagedFetch<T> chainedFetch<T>(List<PagedFetch<T>> sources) => (String? cursor, {bool force = false}) async {
      var index = 0;
      String? inner;
      if (cursor != null) {
        final bar = cursor.indexOf('|');
        index = int.parse(cursor.substring(0, bar));
        final rest = cursor.substring(bar + 1);
        inner = rest.isEmpty ? null : rest;
      }
      if (index >= sources.length) return KeysetPage<T>(items: <T>[]);
      final page = await sources[index](inner, force: force);
      // A source that answers the cursor it was given is at its end.
      final more = page.nextCursor == inner ? null : page.nextCursor;
      final next = more != null ? '$index|$more' : (index + 1 < sources.length ? '${index + 1}|' : null);
      return KeysetPage<T>(items: page.items, nextCursor: next);
    };
