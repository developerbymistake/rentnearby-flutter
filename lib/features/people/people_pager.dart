import 'dart:async';

import 'package:get/get.dart';

import '../../utils/paged_list_controller.dart';
import '../outings/data/outing_errors.dart';
import 'going/people_going_controller.dart';

/// What the three people lists add to [PagedListController]: the [PeopleLoad] state of their screens, and one place
/// that reacts to a failed page whoever asked for it (page 1 here, a next page from the scroll trigger or the retry link).
class PeoplePager<T> {
  PeoplePager({
    required PagedFetch<T> fetch,
    required String Function(T) idOf,
    required Future<void> Function(Object error, {required bool next}) onFailure,
  })  : list = PagedListController<T>(fetch: fetch, idOf: idOf),
        _onFailure = onFailure {
    _subs = [
      list.state.listen((s) => state.value = PeopleLoad.values.byName(s.name)),
      list.moreFailed.listen(_moreFailed),
    ];
  }

  /// What a fetch throws for a refused or failed read.
  static Object errorOf(OutingFailure failure) => failure is OutingOffline ? const PagedOffline() : failure;

  final PagedListController<T> list;
  final Future<void> Function(Object error, {required bool next}) _onFailure;
  final state = PeopleLoad.idle.obs;
  late final List<StreamSubscription<Object?>> _subs;
  int _call = 0;
  bool _disposed = false;

  /// Page 1. [force] asks past the short cache and keeps the rows until it answers, else [clear] drops them at once.
  /// Completes after the reaction to a failure.
  Future<void> first({bool clear = false, bool force = false}) async {
    if (_disposed) return;
    final call = ++_call;
    await (force ? list.refresh() : list.load(clear: clear));
    final error = list.error;
    if (call == _call && !_disposed && error != null) await _onFailure(error, next: false);
  }

  /// The server refused this list: the rows go and no further page is asked until [first].
  void stop() {
    list.items.clear();
    list.state.value = PagedState.idle;
  }

  void _moreFailed(bool failed) {
    final error = list.error;
    if (!failed || error == null) return;
    final call = _call;
    // After the controller has finished the failed call: the reaction may start a new load.
    scheduleMicrotask(() {
      if (call == _call && !_disposed) unawaited(_onFailure(error, next: true));
    });
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    list.dispose();
  }
}
