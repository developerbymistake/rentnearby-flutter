import 'package:get/get.dart';

import '../../config/error_messages.dart';
import '../friends/data/friends_api.dart';
import '../outings/data/outing_errors.dart';
import '../outings/data/outing_join_repository.dart';
import '../outings/data/outing_repository.dart';
import '../outings/models/outing_inbox_models.dart';
import '../outings/models/outing_models.dart';
import '../social/shared/social_live.dart';
import '../social/shared/social_me_controller.dart';

enum InboxLoad { idle, loading, ready, failed, offline }

/// Frames N1b / N1c: friend requests, join requests and plan invites in one list (`GET /requests/inbox`), with inline
/// Accept / Decline (optimistic: the row collapses at once and comes back on a refusal).
class RequestsInboxController extends GetxController {
  RequestsInboxController({OutingJoinRepository? join, OutingRepository? reads, FriendsApi? friends})
      : _join = join ?? OutingJoinRepository.instance,
        _reads = reads ?? OutingRepository.instance,
        _friends = friends ?? FriendsApi.instance;

  final OutingJoinRepository _join;
  final OutingRepository _reads;
  final FriendsApi _friends;

  final state = InboxLoad.idle.obs;
  final rows = <RequestInboxRow>[].obs;
  final busy = <String>{}.obs;
  final loadingMore = false.obs;
  String? _cursor;
  int _gen = 0;
  final List<Worker> _live = [];

  bool get hasMore => _cursor != null;

  List<RequestInboxRow> get visible => [for (final r in rows) if (!busy.contains(r.id)) r];

  /// Called when the Requests tab is first shown (controllers never fetch on init).
  void start() {
    if (_live.isEmpty) {
      _live
        ..add(ever<int>(SocialLive.friendRequests, (_) => load(force: true)))
        ..add(ever<int>(SocialLive.joinRequests, (_) => load(force: true)));
    }
    if (state.value == InboxLoad.idle) load();
  }

  Future<void> load({bool force = false}) async {
    final gen = ++_gen;
    if (rows.isEmpty) state.value = InboxLoad.loading;
    final r = await _join.inbox(force: true);
    if (gen != _gen) return;
    switch (r) {
      case OutingOk<OutingPageOf<RequestInboxRow>>(:final value):
        rows.assignAll(value.items);
        _cursor = value.nextCursor;
        state.value = InboxLoad.ready;
      case OutingErr<OutingPageOf<RequestInboxRow>>(:final failure):
        if (rows.isEmpty) state.value = failure is OutingOffline ? InboxLoad.offline : InboxLoad.failed;
    }
  }

  Future<void> loadMore() async {
    final c = _cursor;
    if (c == null || loadingMore.value) return;
    final gen = _gen;
    loadingMore.value = true;
    final r = await _join.inbox(cursor: c);
    loadingMore.value = false;
    if (gen != _gen) return;
    if (r case OutingOk<OutingPageOf<RequestInboxRow>>(:final value)) {
      final known = rows.map((x) => x.id).toSet();
      rows.addAll(value.items.where((x) => !known.contains(x.id)));
      _cursor = value.nextCursor;
    }
  }

  Future<OutingFailure?> _call(RequestInboxRow row, bool accept) async {
    switch (row.kind) {
      case InboxKind.friend:
        if (accept) return (await _friends.accept(row.id)).failureOrNull;
        return (await _friends.decline(row.id)).failureOrNull;
      case InboxKind.join:
        final trip = row.tripId ?? '';
        if (accept) return (await _join.accept(trip, row.id)).failureOrNull;
        return (await _join.decline(trip, row.id)).failureOrNull;
      case InboxKind.invite:
        if (accept) return (await _reads.acceptInvite(row.id)).failureOrNull;
        return (await _reads.declineInvite(row.id)).failureOrNull;
    }
  }

  static bool isGone(OutingFailure f) => f is OutingNotFound || AppError.of(f).gone;

  /// Null only when done. A failure for an ended or already done request also drops the row; any other brings it back.
  Future<OutingFailure?> answer(RequestInboxRow row, {required bool accept}) async {
    if (busy.contains(row.id)) return null;
    busy.add(row.id);
    _gen++;
    final f = await _call(row, accept);
    final over = f == null ||
        isGone(f) ||
        f.type == OutingErrorTypes.alreadyFriends ||
        row.kind == InboxKind.invite && f.type == OutingErrorTypes.alreadyMember;
    if (over) {
      rows.removeWhere((x) => x.id == row.id);
      SocialMeController.maybe?.invalidate();
    }
    busy.remove(row.id);
    return f;
  }

  @override
  void onClose() {
    for (final w in _live) {
      w.dispose();
    }
    super.onClose();
  }
}
