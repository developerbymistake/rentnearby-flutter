import 'package:get/get.dart';

import '../../navigation/traveller_gate.dart';
import '../taxi/guest/v2/taxi_seeker_cache.dart';
import '../outings/controllers/my_outings_controller.dart';
import 'seeker_feed_controller.dart';
import 'seeker_session.dart';

abstract final class SeekerHomeBindings {
  static void ensure() {
    SeekerSession.register();
    TaxiSeekerSession.register();
    // A1 bindings
    if (TravellerGate.allowed && !Get.isRegistered<SeekerFeedController>()) {
      final home = MyOutingsController.to.home;
      Get.put(SeekerFeedController()).attachTripsList(home.items, offline: home.offline);
    }
    // end A1
  }
}
