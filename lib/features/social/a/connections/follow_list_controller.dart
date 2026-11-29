import 'dart:async';

import 'package:get/get.dart';

import '../../shared/data/follow_api.dart';
import '../../shared/social_live.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_models.dart';
import '../../shared/social_nav.dart';
import '../people/people_controller.dart';
import 'people_paging.dart';

class FollowListController extends GetxController {
  FollowListController({String tab = SocialNav.tabFollowers, this.api = const FollowApi(), this.debounce = const Duration(milliseconds: 300)}) : initialTab = tab;

  static const List<String> tabs = [SocialNav.tabFollowers, SocialNav.tabFollowing];

  final FollowApi api;
  final String initialTab;
  final Duration debounce;

  late final selected = (tabs.contains(initialTab) ? tabs.indexOf(initialTab) : 0).obs;
  final followers = PeopleList<PersonRow>();
  final following = PeopleList<PersonRow>();
  final followersCount = 0.obs;
  final followingCount = 0.obs;
  final searching = false.obs;
  final query = ''.obs;
  final _workers = <Worker>[];
  Timer? _timer;

  bool get onFollowers => selected.value == 0;

  PeopleList<PersonRow> get current => onFollowers ? followers : following;

  String? get _q {
    final t = query.value.trim();
    return t.isEmpty ? null : t;
  }

  @override
  void onInit() {
    super.onInit();
    refreshAll();
    _workers.add(ever<int>(SocialLive.followers, (_) => refreshAll()));
  }

  @override
  void onClose() {
    _timer?.cancel();
    for (final w in _workers) {
      w.dispose();
    }
    super.onClose();
  }

  void select(int i) {
    if (i == selected.value || i < 0 || i >= tabs.length) return;
    selected.value = i;
    if (current.state.value == ListLoad.idle) loadCurrent();
  }

  Future<void> refreshAll() => Future.wait([loadFollowers(), loadFollowing()]);

  Future<void> loadCurrent({bool more = false}) => onFollowers ? loadFollowers(more: more) : loadFollowing(more: more);

  Future<void> loadFollowers({bool more = false, bool reset = false}) async {
    final q = _q;
    final page = await PeoplePaging.load(followers, (c) => api.followers(cursor: c, q: q), PeoplePaging.rows, more: more, reset: reset);
    if (page != null && q == null) followersCount.value = page.total;
  }

  Future<void> loadFollowing({bool more = false, bool reset = false}) async {
    final q = _q;
    final page = await PeoplePaging.load(following, (c) => api.following(cursor: c, q: q), PeoplePaging.rows, more: more, reset: reset);
    if (page != null && q == null) followingCount.value = page.total;
  }

  void openSearch() => searching.value = true;

  void closeSearch() {
    searching.value = false;
    if (query.value.isNotEmpty) onQuery('', now: true);
  }

  void onQuery(String q, {bool now = false}) {
    query.value = q;
    _timer?.cancel();
    if (now) {
      _search();
    } else {
      _timer = Timer(debounce, _search);
    }
  }

  void _search() {
    loadFollowers(reset: true);
    loadFollowing(reset: true);
  }

  void _replace(PeopleList<PersonRow> list, String userId, PersonRow Function(PersonRow) change) {
    final i = list.items.indexWhere((r) => r.person.userId == userId);
    if (i >= 0) list.items[i] = change(list.items[i]);
  }

  void onFollowChanged(String userId, bool iFollow, bool requested) {
    _replace(followers, userId, (r) => r.copyWith(iFollow: iFollow, followRequested: requested));
    _replace(following, userId, (r) => r.copyWith(iFollow: iFollow, followRequested: requested));
  }

  Future<String?> removeFollower(String userId) async {
    if (!followers.items.any((r) => r.person.userId == userId)) return null;
    final restore = PeoplePaging.removeRow(followers, (r) => r.person.userId == userId);
    final counted = _q == null && followersCount.value > 0;
    if (counted) followersCount.value--;
    final r = await api.removeFollower(userId);
    if (r.isOk) {
      SocialMeController.maybe?.refreshQuiet();
      return null;
    }
    restore();
    if (counted) followersCount.value++;
    return PeoplePaging.message(r);
  }

  Future<String?> removeBuddy(String userId) async {
    _replace(followers, userId, (r) => r.copyWith(isBuddy: false));
    _replace(following, userId, (r) => r.copyWith(isBuddy: false));
    final r = await api.removeBuddy(userId);
    if (r.isOk) {
      SocialMeController.maybe?.refreshQuiet();
      return null;
    }
    _replace(followers, userId, (r) => r.copyWith(isBuddy: true));
    _replace(following, userId, (r) => r.copyWith(isBuddy: true));
    return PeoplePaging.message(r);
  }

  void onBlocked(String userId) {
    followers.items.removeWhere((r) => r.person.userId == userId);
    following.items.removeWhere((r) => r.person.userId == userId);
    SocialMeController.maybe?.refreshQuiet();
  }
}
