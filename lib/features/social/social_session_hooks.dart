import 'package:get/get.dart';

import '../friends/controllers/friend_quota_controller.dart';
import '../friends/friend_state_store.dart';
import '../outings/controllers/my_outings_controller.dart';
import '../outings/data/outing_cache.dart';
import '../outings/data/outing_draft_store.dart';
import 'c/chat/chat_mute.dart';
import 'c/social_bindings_c.dart';
import 'shared/social_area_sync.dart';
import 'shared/social_live.dart';
import 'shared/social_me_controller.dart';

abstract final class SocialSessionHooks {
  static void onLogout() {
    SocialMeController.maybe?.clear();
    if (Get.isRegistered<SocialMeController>()) Get.delete<SocialMeController>(force: true);
    SocialLive.reset();
    SocialAreaSync.reset();
    SocialSessionC.clear();
    ChatMute.forgetAll();
    MyOutingsController.maybe?.clear();
    if (Get.isRegistered<FriendStateStore>()) {
      FriendStateStore.to.clear();
      Get.delete<FriendStateStore>(force: true);
    }
    if (Get.isRegistered<FriendQuotaController>()) {
      FriendQuotaController.to.clear();
      Get.delete<FriendQuotaController>(force: true);
    }
  }

  /// Logout, a forced 401, a role change: the outing caches and the create draft of [userId] leave the phone.
  static Future<void> wipeOutings(String? userId) async {
    if (userId != null && userId.isNotEmpty) await OutingCache.instance.wipeFor(userId);
    await OutingDraftStore.instance.wipe();
  }
}
