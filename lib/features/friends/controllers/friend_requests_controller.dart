import 'package:get/get.dart';

import '../../social/shared/social_live.dart';
import '../../social/shared/social_me_controller.dart';
import '../data/friends_api.dart';
import '../friend_state_store.dart';
import '../models/friend_models.dart';
import '../widgets/friend_list_parts.dart';
import 'friend_actions.dart';
import 'friend_paging.dart';

/// P5 (received) or P5b (sent): one box per screen, keyset paging, optimistic row actions through [FriendActions].
class FriendRequestsController extends GetxController {
  FriendRequestsController({this.box = FriendRequestBox.received, FriendsApi? api}) : _api = api;

  final FriendRequestBox box;
  final FriendsApi? _api;

  final received = PeopleList<ReceivedFriendRequest>();
  final sent = PeopleList<SentFriendRequest>();
  Worker? _live;

  FriendsApi get api => _api ?? FriendsApi.instance;

  bool get onReceived => box == FriendRequestBox.received;

  @override
  void onInit() {
    super.onInit();
    load();
    _live = ever<int>(SocialLive.friendRequests, (_) => load(force: true));
  }

  @override
  void onClose() {
    _live?.dispose();
    super.onClose();
  }

  Future<void> load({bool more = false, bool force = false}) => onReceived ? _loadReceived(more: more, force: force) : _loadSent(more: more, force: force);

  Future<void> refreshList() => load(force: true);

  Future<void> _loadReceived({bool more = false, bool force = false}) async {
    final page = await FriendPaging.load<ReceivedFriendRequest>(received, (c) => api.received(cursor: c, force: force || more), more: more);
    if (page == null) return;
    for (final r in page.items) {
      FriendStateStore.to.fromServer(r.person.userId, FriendState(state: FriendStateKind.received, requestId: r.requestId));
    }
    if (!more && page.nextCursor == null) SocialMeController.maybe?.applyFriendRequests(page.items.length);
  }

  Future<void> _loadSent({bool more = false, bool force = false}) async {
    final page = await FriendPaging.load<SentFriendRequest>(sent, (c) => api.sent(cursor: c, force: force || more), more: more);
    if (page == null) return;
    for (final r in page.items) {
      FriendStateStore.to.fromServer(r.person.userId, FriendState(state: FriendStateKind.requested, requestId: r.requestId));
    }
  }

  Future<void> answer(ReceivedFriendRequest r, {required bool accept}) async {
    final restore = FriendPaging.removeRow(received, (x) => x.requestId == r.requestId);
    final ok = accept
        ? await FriendActions.accept(userId: r.person.userId, requestId: r.requestId, firstName: r.person.firstName)
        : await FriendActions.decline(userId: r.person.userId, requestId: r.requestId);
    if (!ok) restore();
  }

  Future<void> withdraw(SentFriendRequest r) async {
    final restore = FriendPaging.removeRow(sent, (x) => x.requestId == r.requestId);
    if (!await FriendActions.withdraw(userId: r.person.userId, requestId: r.requestId)) restore();
  }

  void onBlocked(String userId) {
    received.items.removeWhere((r) => r.person.userId == userId);
    sent.items.removeWhere((r) => r.person.userId == userId);
    FriendStateStore.to.set(userId, FriendState.none);
    SocialMeController.maybe?.invalidate();
  }
}
