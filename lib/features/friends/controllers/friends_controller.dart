import 'dart:async';

import 'package:get/get.dart';

import '../../social/shared/social_live.dart';
import '../../social/shared/social_me_controller.dart';
import '../data/friends_api.dart';
import '../friend_state_store.dart';
import '../models/friend_models.dart';
import '../widgets/friend_list_parts.dart';
import 'friend_actions.dart';
import 'friend_paging.dart';

/// P6: the friends list with server search (`q`, debounce 300 ms) and keyset paging.
class FriendsController extends GetxController {
  FriendsController({FriendsApi? api, this.debounce = const Duration(milliseconds: 300)}) : _api = api;

  final FriendsApi? _api;
  final Duration debounce;

  final friends = PeopleList<FriendItem>();
  final count = 0.obs;
  final query = ''.obs;
  Timer? _timer;
  Worker? _live;

  FriendsApi get api => _api ?? FriendsApi.instance;

  String? get _q {
    final t = query.value.trim();
    return t.isEmpty ? null : t;
  }

  bool get searching => _q != null;

  @override
  void onInit() {
    super.onInit();
    count.value = SocialMeController.maybe?.counts.friends ?? 0;
    load();
    _live = ever<int>(SocialLive.friends, (_) => load(force: true));
  }

  @override
  void onClose() {
    _timer?.cancel();
    _live?.dispose();
    super.onClose();
  }

  Future<void> load({bool more = false, bool force = false, bool reset = false}) async {
    final q = _q;
    final page = await FriendPaging.load<FriendItem>(friends, (c) => api.friends(q: q, cursor: c, force: force || more || reset), more: more, reset: reset);
    if (page == null) return;
    for (final f in page.items) {
      FriendStateStore.to.fromServer(f.person.userId, const FriendState(state: FriendStateKind.friends));
    }
    if (q == null && !more) count.value = page.count ?? (page.nextCursor == null ? page.items.length : count.value);
  }

  Future<void> refreshList() => load(force: true);

  void onQuery(String q) {
    query.value = q;
    _timer?.cancel();
    // A cleared search reloads at once: the empty filtered result must not read as "no friends".
    if (_q == null) {
      load(reset: true);
      return;
    }
    _timer = Timer(debounce, () => load(reset: true));
  }

  Future<void> remove(FriendItem f) async {
    final restore = FriendPaging.removeRow(friends, (x) => x.person.userId == f.person.userId);
    final had = count.value;
    if (_q == null && had > 0) count.value = had - 1;
    if (!await FriendActions.remove(userId: f.person.userId)) {
      restore();
      count.value = had;
    }
  }

  void onBlocked(String userId) {
    friends.items.removeWhere((f) => f.person.userId == userId);
    FriendStateStore.to.set(userId, FriendState.none);
    SocialMeController.maybe?.invalidate();
  }
}
