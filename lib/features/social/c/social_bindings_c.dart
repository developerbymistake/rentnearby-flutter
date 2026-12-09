import 'package:get/get.dart';

import 'chat/official/official_chat_controller.dart';

import 'chat/open_room_tracker.dart';
import 'chat/rooms_controller.dart';

abstract final class SocialBindingsC {
  static void ensure() {
    if (!Get.isRegistered<RoomsController>()) Get.put(RoomsController(), permanent: true);
    if (!Get.isRegistered<OfficialChatController>())
      Get.put(OfficialChatController(), permanent: true);
  }
}

abstract final class SocialSessionC {
  static void clear() {
    RoomsController.maybe?.clear();
    if (Get.isRegistered<RoomsController>()) Get.delete<RoomsController>(force: true);
    if (Get.isRegistered<OfficialChatController>())
      Get.delete<OfficialChatController>(force: true);
    OpenRoomTracker.clear();
  }
}
