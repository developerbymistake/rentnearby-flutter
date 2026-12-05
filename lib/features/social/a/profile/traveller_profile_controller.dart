import 'package:get/get.dart';

import '../../../buddy/shared/buddy_result.dart';
import '../../../friends/friend_state_store.dart';
import '../../../friends/models/friend_models.dart';
import '../../shared/data/social_me_api.dart';
import '../../shared/social_error_types.dart';
import '../../shared/social_models.dart';

enum TravellerLoad { loading, ready, gone, offline, failed }

/// P4a-P4d: `GET /social/travellers/{userId}`; the friend state lives in [FriendStateStore] so the one button and every
/// other button of this person flip together. A friends-only profile reloads once the viewer becomes a friend.
class TravellerProfileController extends GetxController {
  TravellerProfileController({required this.userId, SocialMeApi api = const SocialMeApi()}) : _api = api;

  final String userId;
  final SocialMeApi _api;

  final state = TravellerLoad.loading.obs;
  final profile = Rxn<TravellerProfile>();
  int _gen = 0;
  Worker? _friend;
  BuddyResult<Object?>? loadError;

  @override
  void onInit() {
    super.onInit();
    _friend = ever<Map<String, FriendState>>(FriendStateStore.to.states, (m) {
      final p = profile.value;
      if (p != null && p.privateLocked && m[userId]?.state == FriendStateKind.friends) load();
    });
    load();
  }

  @override
  void onClose() {
    _friend?.dispose();
    super.onClose();
  }

  Future<void> load() async {
    final gen = ++_gen;
    if (profile.value == null) state.value = TravellerLoad.loading;
    final r = await _api.traveller(userId);
    if (gen != _gen) return;
    loadError = r.isOk ? null : r;
    switch (r) {
      case BuddyOk(:final value):
        FriendStateStore.to.fromServer(userId, value.friend);
        profile.value = value;
        state.value = TravellerLoad.ready;
      case BuddyRefused(:final statusCode, :final type):
        if (profile.value == null || statusCode == 404 || type == SocialErrorTypes.personNotFound) {
          profile.value = null;
          state.value = statusCode == 404 || type == SocialErrorTypes.personNotFound ? TravellerLoad.gone : TravellerLoad.failed;
        }
      case BuddyOffline():
        if (profile.value == null) state.value = TravellerLoad.offline;
      case BuddyFailed():
        if (profile.value == null) state.value = TravellerLoad.failed;
    }
  }
}
