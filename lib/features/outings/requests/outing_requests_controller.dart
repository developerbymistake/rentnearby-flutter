import 'package:get/get.dart';

import '../../social/shared/social_live.dart';
import '../../social/shared/social_me_controller.dart';
import '../data/outing_errors.dart';
import '../data/outing_join_repository.dart';
import '../models/outing_join_models.dart';
import '../models/outing_models.dart';

enum RequestsLoad { loading, ready, gone, offline, failed }

/// Outcome of one row action, for the one toast of the sheet.
sealed class RequestAction {
  const RequestAction();
}

class RequestDone extends RequestAction {
  const RequestDone();
}

/// The row is back in the list (rollback or kept, e.g. `TripFull`); [failure] says why.
class RequestKept extends RequestAction {
  const RequestKept(this.failure);

  final OutingFailure failure;
}

/// The request ended elsewhere (cancelled, expired, accepted on another phone): the row stays out.
class RequestGone extends RequestAction {
  const RequestGone();
}

class OutingRequestsController extends GetxController {
  OutingRequestsController({required this.tripId, OutingJoinRepository? repo}) : _repo = repo ?? OutingJoinRepository.instance;

  final String tripId;
  final OutingJoinRepository _repo;

  final state = RequestsLoad.loading.obs;
  final items = <JoinRequestRow>[].obs;
  final loadingMore = false.obs;
  final busy = <String>{}.obs;
  String? _cursor;
  int _gen = 0;
  Worker? _live;

  bool get hasMore => _cursor != null;

  /// Called by the sheet when it is on screen (controllers never fetch on init).
  void start() {
    _live ??= ever<int>(SocialLive.trip(tripId, PlanScopes.requests), (_) => load(force: true));
    load();
  }

  Future<void> load({bool force = false}) async {
    final gen = ++_gen;
    if (items.isEmpty) state.value = RequestsLoad.loading;
    final r = await _repo.list(tripId, force: force);
    if (gen != _gen) return;
    switch (r) {
      case OutingOk<OutingPageOf<JoinRequestRow>>(:final value):
        items.assignAll(value.items);
        _cursor = value.nextCursor;
        state.value = RequestsLoad.ready;
      case OutingErr<OutingPageOf<JoinRequestRow>>(:final failure):
        if (failure is OutingNotFound) {
          items.clear();
          _cursor = null;
          state.value = RequestsLoad.gone;
        } else if (items.isEmpty) {
          state.value = failure is OutingOffline ? RequestsLoad.offline : RequestsLoad.failed;
        }
    }
  }

  Future<void> loadMore() async {
    final cursor = _cursor;
    if (cursor == null || loadingMore.value) return;
    final gen = _gen;
    loadingMore.value = true;
    final r = await _repo.list(tripId, cursor: cursor);
    loadingMore.value = false;
    if (gen != _gen) return;
    if (r case OutingOk<OutingPageOf<JoinRequestRow>>(:final value)) {
      final known = items.map((i) => i.requestId).toSet();
      items.addAll(value.items.where((i) => !known.contains(i.requestId)));
      _cursor = value.nextCursor;
    }
  }

  /// Rows on screen: a row under an accept / decline collapses at once (optimistic) and comes back on a refusal.
  List<JoinRequestRow> get visible => [for (final i in items) if (!busy.contains(i.requestId)) i];

  int get waiting => visible.length;

  static bool _gone(OutingFailure f) => f.type == OutingErrorTypes.joinRequestGone || f is OutingNotFound;

  Future<RequestAction?> accept(JoinRequestRow row) => _act(row, () => _repo.accept(tripId, row.requestId));

  Future<RequestAction?> decline(JoinRequestRow row) => _act(row, () => _repo.decline(tripId, row.requestId));

  Future<RequestAction?> _act(JoinRequestRow row, Future<OutingResult<void>> Function() call) async {
    final id = row.requestId;
    if (busy.contains(id) || !items.any((e) => e.requestId == id)) return null;
    busy.add(id);
    _gen++;
    final r = await call();
    switch (r) {
      case OutingOk<void>():
        _drop(id);
        SocialMeController.maybe?.invalidate();
        return const RequestDone();
      case OutingErr<void>(:final failure):
        if (_gone(failure)) {
          _drop(id);
          return const RequestGone();
        }
        busy.remove(id);
        return RequestKept(failure);
    }
  }

  void _drop(String id) {
    items.removeWhere((e) => e.requestId == id);
    busy.remove(id);
  }

  void removePerson(String userId) => items.removeWhere((e) => e.person.userId == userId);

  @override
  void onClose() {
    _live?.dispose();
    super.onClose();
  }
}
