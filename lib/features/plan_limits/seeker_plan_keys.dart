import 'package:get/get.dart';

import '../../controllers/plan_controller.dart';
import '../../models/my_plan_model.dart';
import '../../models/plan_model.dart';
import '../../widgets/plan_subscription_card.dart';

abstract final class SeekerPlanKeys {
  static const String featureKey = 'Seeker';
  static const String plansLimit = 'SeekerPlans';
  static const String eventsLimit = 'SeekerEvents';
  static const String ridesLimit = 'SeekerRides';
  static const String friendRequests = 'SeekerFriendRequestsPerDay';
  static const String joinRequests = 'SeekerOpenJoinRequests';
  static const String newChats = 'SeekerNewChatsPerDay';
  static const String genderOnly = 'SeekerGenderOnlyTrips';
  static const String nearMe = 'SeekerNearMe';
  static const String travelMode = 'SeekerTravelMode';
  static const String profileViews = 'SeekerProfileViews';
  static const String groupChat = 'SeekerGroupChat';
  static const String peopleSearch = 'SeekerPeopleSearch';

  static PlanController? get plans => Get.isRegistered<PlanController>() ? Get.find<PlanController>() : null;

  static List<PlanModel> seekerPlans(PlanCatalogModel? catalog) => catalog?.plansOf(featureKey) ?? const [];

  static MyPlanModel? seekerPlan() {
    final me = plans?.myPlan.value;
    return me == null || me.featureKey != featureKey ? null : me;
  }

  static String? statusLine() {
    final me = seekerPlan();
    return me == null ? null : PlanStateCopy.status(me);
  }

  static PlanModel? plusPlan(PlanCatalogModel? catalog) {
    for (final p in seekerPlans(catalog)) {
      if (!p.isDefault && p.prices.isNotEmpty) return p;
    }
    return null;
  }

  static PlanModel? freePlan(PlanCatalogModel? catalog) {
    for (final p in seekerPlans(catalog)) {
      if (p.isDefault) return p;
    }
    return null;
  }

  /// Plus value of a key from the catalog; null while the catalog is not loaded (never a guessed constant).
  static int? paid(String key) {
    final p = plusPlan(plans?.catalog.value);
    return p == null || !p.features.containsKey(key) ? null : p.feature(key);
  }

  static int? free(String key) {
    final p = freePlan(plans?.catalog.value);
    return p == null || !p.features.containsKey(key) ? null : p.feature(key);
  }
}
