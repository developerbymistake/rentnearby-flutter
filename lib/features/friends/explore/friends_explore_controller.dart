import 'dart:async';

import 'package:get/get.dart';

import '../../../utils/app_toast.dart';
import '../../explore/models/explore_models.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/outing_strings.dart';
import '../../people/going/people_going_controller.dart';
import '../../social/shared/social_live.dart';
import '../../social/shared/social_me_controller.dart';
import '../data/friends_api.dart';
import 'friends_explore_model.dart';

class FriendsExploreController extends GetxController {
  FriendsExploreController({FriendsApi? api}) : _api = api;

  final FriendsApi? _api;

  final items = <PersonCard>[].obs;
  final lockedCount = 0.obs;
  final state = PeopleLoad.idle.obs;

  final List<Worker> _workers = [];
  String? _plan;
  int _seq = 0;

  FriendsApi get api => _api ?? FriendsApi.instance;

  bool get hasData => items.isNotEmpty || lockedCount.value > 0;

  @override
  void onInit() {
    super.onInit();
    _workers.addAll([
      ever<int>(SocialLive.friends, (_) => retry()),
      ever<int>(SocialLive.friendRequests, (_) => retry()),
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
    super.onClose();
  }

  void _onPlan() {
    final now = SocialMeController.maybe?.itemLimits.planStateWire;
    if (now == null || now == _plan) return;
    final known = _plan?.isNotEmpty ?? false;
    _plan = now;
    if (known) unawaited(retry());
  }

  Future<void> retry() => load(force: true);

  /// Shown people stay on screen while a reload runs or fails.
  Future<void> load({bool force = false}) async {
    final seq = ++_seq;
    if (state.value != PeopleLoad.ready) state.value = PeopleLoad.loading;
    final r = await api.explore(force: force);
    if (seq != _seq || isClosed) return;
    switch (r) {
      case OutingOk<FriendsExplore>(:final value):
        items.assignAll(value.items);
        lockedCount.value = value.lockedCount;
        state.value = PeopleLoad.ready;
      case OutingErr<FriendsExplore>(:final failure):
        if (failure is OutingRateLimited) AppToast.error(OutingStrings.waitMoment);
        if (hasData) {
          state.value = PeopleLoad.ready;
          return;
        }
        state.value = failure is OutingOffline ? PeopleLoad.offline : PeopleLoad.failed;
    }
  }
}
