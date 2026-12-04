import 'dart:async';
import 'dart:math' as math;

import 'package:get/get.dart';

import '../../../utils/app_toast.dart';
import '../../../utils/keyset_page.dart';
import '../../../utils/paged_list_controller.dart';
import '../../explore/models/explore_models.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/outing_strings.dart';
import '../../people/going/people_going_controller.dart';
import '../../people/people_pager.dart';
import '../../social/shared/social_live.dart';
import '../../social/shared/social_me_controller.dart';
import '../data/friends_api.dart';
import '../friend_state_store.dart';
import '../models/friend_models.dart';
import 'friends_explore_model.dart';

/// Friends > Explore (`GET /friends/explore`): keyset paged for Plus; free = open cards + a locked count and no cursor.
class FriendsExploreController extends GetxController {
  FriendsExploreController({FriendsApi? api}) : _api = api;

  final FriendsApi? _api;

  late final PeoplePager<PersonCard> _pager = PeoplePager<PersonCard>(fetch: _fetch, idOf: (p) => p.userId, onFailure: _fail);
  final lockedCount = 0.obs;

  final List<Worker> _workers = [];
  String? _plan;
  int _head = 0;
  FriendState? _visited;
  Timer? _echo;

  /// The server tells the sender about his own friend change too; that event trails the visit by the live debounce.
  static final Duration echoWindow = SocialLive.debounce + const Duration(milliseconds: SocialLive.jitterMs) + const Duration(seconds: 2);

  FriendsApi get api => _api ?? FriendsApi.instance;

  /// The paged rows, for the scroll trigger and the footer.
  PagedListController<PersonCard> get list => _pager.list;
  RxList<PersonCard> get items => _pager.list.items;
  Rx<PeopleLoad> get state => _pager.state;

  bool get hasData => items.isNotEmpty || lockedCount.value > 0;

  // The server leaves these out of Explore (friend, or a request waiting either way).
  static const Set<FriendStateKind> _connected = {FriendStateKind.friends, FriendStateKind.requested, FriendStateKind.received};

  @override
  void onInit() {
    super.onInit();
    _workers.addAll([
      ever<int>(SocialLive.friends, (_) => _onLive()),
      ever<int>(SocialLive.friendRequests, (_) => _onLive()),
    ]);
    final me = SocialMeController.maybe;
    if (me != null) {
      _plan = me.itemLimits.planStateWire;
      _workers.add(ever(me.me, (_) => _onPlan()));
    }
    // Forced: a block or a plan change while this tab was closed must not show from the 30 s cache.
    unawaited(load(force: true));
  }

  @override
  void onClose() {
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    _echo?.cancel();
    _pager.dispose();
    super.onClose();
  }

  // A reload would lose the scroll position, so not for what the viewer himself did on an opened profile.
  void _onLive() {
    if (_visited == null && _echo == null) unawaited(retry());
  }

  void _onPlan() {
    final now = SocialMeController.maybe?.itemLimits.planStateWire;
    if (now == null || now == _plan) return;
    final known = _plan?.isNotEmpty ?? false;
    _plan = now;
    if (known) unawaited(retry());
  }

  Future<void> retry() => load(force: true);

  /// Page 1. Shown people stay on screen while a reload runs or fails.
  Future<void> load({bool force = false}) => _pager.first(force: force);

  /// Call before opening the profile of [userId].
  void beforeProfile(String userId) => _visited = FriendStateStore.to.of(userId);

  /// Back from the profile of [userId]: drops that one person when the server would no longer list him. The free view is
  /// one page with no place to lose, so it reloads and fills up again.
  void afterProfile(String userId, {bool blocked = false}) {
    final before = _visited ?? FriendState.none;
    _visited = null;
    final now = FriendStateStore.to.of(userId);
    if (blocked || now.state != before.state) {
      _echo?.cancel();
      _echo = Timer(echoWindow, () => _echo = null);
    }
    if (!blocked && !_connected.contains(now.state)) return;
    list.removeWhere((p) => p.userId == userId);
    if (lockedCount.value > 0) unawaited(retry());
  }

  Future<KeysetPage<PersonCard>> _fetch(String? cursor, {bool force = false}) async {
    final first = cursor == null;
    final head = first ? ++_head : _head;
    final r = await api.explore(cursor: cursor, force: force || !first);
    switch (r) {
      case OutingOk<FriendsExplore>(:final value):
        if (first && head == _head) lockedCount.value = math.max(0, value.lockedCount);
        return KeysetPage<PersonCard>(items: value.items, nextCursor: value.nextCursor);
      case OutingErr<FriendsExplore>(:final failure):
        throw PeoplePager.errorOf(failure);
    }
  }

  Future<void> _fail(Object error, {required bool next}) async {
    // A next page asked after the plan ended: page 1 again, as the server now allows.
    if (next && error is OutingPlusRequired) {
      SocialMeController.maybe?.invalidate();
      _pager.stop();
      await retry();
      return;
    }
    if (error is OutingRateLimited) AppToast.error(OutingStrings.waitMoment);
    if (!next && hasData) state.value = PeopleLoad.ready;
  }
}
