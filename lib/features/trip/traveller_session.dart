import 'package:get/get.dart';

import '../../config/offline_copy.dart';
import '../../services/storage_service.dart';
import '../buddy/buddies/data/buddies_api.dart';
import '../buddy/buddy_live.dart';
import '../explore/home/destinations_store.dart';
import '../explore/home/explore_home_controller.dart';
import '../happening/happening_controller.dart';
import '../social/social_session_hooks.dart';
import '../taxi/journeys/journeys_controller.dart';
import '../outings/controllers/my_outings_controller.dart';
import 'enquiries/my_enquiry_count_controller.dart';

abstract final class TravellerSession {
  static void clear() {
    StorageService.clearAllTripCaches();
    BuddiesApi.clearSessionCache();
    BuddyLive.reset();
    clearExplore();
    if (Get.isRegistered<MyOutingsController>()) Get.delete<MyOutingsController>(force: true);
    if (Get.isRegistered<JourneysController>()) Get.delete<JourneysController>(force: true);
    if (Get.isRegistered<MyEnquiryCountController>()) Get.delete<MyEnquiryCountController>(force: true);
    SocialSessionHooks.onLogout();
  }

  static void clearExplore() {
    if (Get.isRegistered<ExploreHomeController>()) Get.delete<ExploreHomeController>(force: true);
    if (Get.isRegistered<DestinationsStore>()) Get.delete<DestinationsStore>(force: true);
    if (Get.isRegistered<HappeningController>()) Get.delete<HappeningController>(force: true);
    OfflineCopy.clear();
  }
}
