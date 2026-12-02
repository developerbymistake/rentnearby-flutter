import 'package:get/get.dart';

import 'notices/controllers/notices_controller.dart';
import 'offline/offline_registration.dart';

abstract final class BuddyBindings {
  static void ensure({required bool traveller}) {
    if (!Get.isRegistered<NoticesController>()) Get.put(NoticesController());
    if (!traveller) return;
    registerOfflineQueue();
  }
}
