import 'package:get/get.dart';

import '../friends/controllers/friend_quota_controller.dart';
import '../friends/friend_state_store.dart';
import '../face/face_gate.dart';
import '../face/face_profile_card.dart';
import '../outings/controllers/my_outings_controller.dart';
import '../outings/data/outing_cache.dart';
import '../outings/data/outing_draft_store.dart';
import 'c/chat/chat_mute.dart';
import 'c/chat/sync/chat_sync_coordinator.dart';
import 'c/chat/sync/chat_list_cache.dart';
import 'c/chat/sync/outbox_store.dart';
import 'c/chat/sync/room_cache_store.dart';
import 'c/chat/sync/room_send_queues.dart';
import 'c/social_bindings_c.dart';
import 'shared/social_area_sync.dart';
import 'shared/social_live.dart';
import 'shared/social_me_controller.dart';

abstract final class SocialSessionHooks {
  static void onLogout() {
    ChatSyncCoordinator.instance.stop();
    SocialMeController.maybe?.clear();
    if (Get.isRegistered<SocialMeController>()) Get.delete<SocialMeController>(force: true);
    SocialLive.reset();
    SocialAreaSync.reset();
    SocialSessionC.clear();
    ChatMute.forgetAll();
    FaceGate.forgetSession();
    FaceCardController.forgetSession();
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
    RoomSendQueues.reset();
    try {
      if (userId != null && userId.isNotEmpty) await OutboxStore.instance.wipeFor(userId);
    } catch (_) {}
    if (userId != null && userId.isNotEmpty) await OutingCache.instance.wipeFor(userId);
    try {
      if (userId != null && userId.isNotEmpty) await RoomCacheStore.instance.wipeFor(userId);
    } catch (_) {}
    try {
      if (userId != null && userId.isNotEmpty) await ChatListCache.instance.wipeFor(userId);
    } catch (_) {}
    await OutingDraftStore.instance.wipe();
  }
}
