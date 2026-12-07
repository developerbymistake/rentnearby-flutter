import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import '../../config/app_routes.dart';
import '../../controllers/auth_controller.dart';
import '../../utils/app_toast.dart';
import '../outings/data/outing_repository.dart';
import '../outings/dates/travel_details_gate.dart';
import '../outings/dates/travel_refusals.dart';
import '../outings/models/outing_models.dart';
import '../outings/outing_nav.dart';
import '../outings/outing_route_names.dart';
import '../plan_limits/item_limit_gate.dart';
import '../rides/page/ride_page_strings.dart';
import 'controllers/trip_taxi_request_controller.dart';

class TripNavigation {
  static void openTripsTab() {
    Get.until((r) => r.settings.name == AppRoutes.main || r.isFirst);
    Get.find<AuthController>().openPlace(AppPlace.trips);
  }

  static Future<void>? openTaxiStatus({required String tripId, required String requestId, bool replace = false}) {
    final args = {'tripId': tripId, 'requestId': requestId};
    return replace
        ? Get.offNamed(AppRoutes.tripTaxiStatus, arguments: args)
        : Get.toNamed(AppRoutes.tripTaxiStatus, arguments: args);
  }

  /// Taxi entry of the outing page (frame 14): an active request opens its status; a rough plan asks the real dates
  /// first (14f); an event goes straight to pickup and car (E12). Owner only; a locked, hidden or ended outing refuses.
  static Future<bool> openTaxiFlow(BuildContext context, Outing outing) async {
    if (outing.isRide) {
      AppToast.info(RidePageStrings.noTaxi);
      return false;
    }
    if (TravelRefusals.blocked(outing)) return false;
    final current = await TripTaxiRequestController.to.loadForTrip(outing.tripId);
    final active = current.valueOrNull;
    if (active != null && active.tripId == outing.tripId && active.state.active) {
      await openTaxiStatus(tripId: outing.tripId, requestId: active.id);
      return true;
    }
    if (!context.mounted || !await TravelDetailsGate.ensureExact(context, outing, TravelPurpose.taxi)) return false;
    await openTaxiRequest(outing.tripId);
    return true;
  }

  static Future<void>? openTaxiRequest(String tripId, {bool keepChoices = true, bool replace = false}) {
    final args = {'tripId': tripId, 'keepChoices': keepChoices};
    return replace ? Get.offNamed(AppRoutes.tripTaxiRequest, arguments: args) : Get.toNamed(AppRoutes.tripTaxiRequest, arguments: args);
  }

  /// Stay entry of the outing page (frame 14): a rough plan asks dates and people first (14k), then Find stay (14g / 14i).
  /// Never for an event (server `StayNotForEvents`); a ride asks its one night.
  static Future<bool> openStayFlow(BuildContext context, Outing outing) async {
    if (outing.isEvent || TravelRefusals.blocked(outing)) return false;
    if (!await TravelDetailsGate.ensureExact(context, outing, TravelPurpose.stay)) return false;
    await openStay(outing.tripId);
    return true;
  }

  /// The same entries from a trip id (old screens, problem sheet, my enquiries): reads the outing card first.
  static Future<bool> openTaxiFlowById(BuildContext context, String tripId) async {
    final o = await _outing(tripId);
    return o != null && context.mounted && await openTaxiFlow(context, o);
  }

  static Future<bool> openStayFlowById(BuildContext context, String tripId) async {
    final o = await _outing(tripId);
    return o != null && context.mounted && await openStayFlow(context, o);
  }

  static Future<Outing?> _outing(String tripId) async {
    final r = await OutingRepository.instance.page(tripId);
    final f = r.failureOrNull;
    if (f != null) TravelRefusals.show(f);
    return r.valueOrNull?.card;
  }

  static void backToPlan() => Get.until((r) => r.settings.name == OutingRouteNames.page || r.isFirst);

  static void backToList() => Get.until((r) => r.settings.name == OutingRouteNames.page || r.settings.name == AppRoutes.main || r.isFirst);

  /// Find stay (14g / 14i); [nightByNight] opens the per-night view, [nearLat] / [nearLng] centre the list on a point.
  static Future<void>? openStay(String tripId, {bool nightByNight = false, double? nearLat, double? nearLng}) => Get.toNamed(AppRoutes.tripStay, arguments: {
        'tripId': tripId,
        if (nightByNight) 'split': true,
        'nearLat': ?nearLat,
        'nearLng': ?nearLng,
      });

  static Future<void>? openReplies(String tripId, {String? enquiryId}) =>
      Get.toNamed(AppRoutes.tripReplies, arguments: {'tripId': tripId, 'enquiryId': ?enquiryId});

  static Future<void>? openMyEnquiries({String? enquiryId, String? bucket}) =>
      Get.toNamed(AppRoutes.myEnquiries, arguments: {'enquiryId': ?enquiryId, 'bucket': ?bucket});

  static Future<void> openWhereToNext() async {
    if (!await ItemLimitGate.ensureCanCreate(ItemKind.plan)) return;
    await OutingNav.openCreate(OutingKind.plan);
  }

  static Future<void>? openMyTrips() => OutingNav.openMyOutings<void>();

  static Future<void>? replaceWithMyTrips() => Get.offNamed<void>(OutingRouteNames.myOutings);
}
