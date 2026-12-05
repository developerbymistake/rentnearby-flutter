import '../../navigation/traveller_gate.dart';
import '../explore/home/explore_home_controller.dart';
import '../taxi/guest/v2/taxi_seeker_cache.dart';
import 'seeker_session.dart';

abstract final class SeekerHomeBindings {
  static void ensure() {
    SeekerSession.register();
    TaxiSeekerSession.register();
    if (TravellerGate.allowed) ExploreHomeController.to;
  }
}
