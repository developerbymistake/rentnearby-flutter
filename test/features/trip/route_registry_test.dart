import 'package:bakhli/config/app_map_state.dart';
import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart' show AppTabKeys;
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/services/map_pause_observer.dart';
import 'package:bakhli/widgets/global_location_gates.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _contract = <String, String>{
  'outingPage': '/outing',
  'myOutings': '/my-outings',
  'tripTaxiRequest': '/trip-taxi-request',
  'tripTaxiStatus': '/trip-taxi-status',
  'taxiRequestRing': '/taxi-request-ring',
  'taxiRequests': '/taxi-requests',
  'taxiRequestDetail': '/taxi-request-detail',
  'taxiBookings': '/taxi-bookings',
  'taxiRating': '/taxi-rating',
  'taxiReady': '/taxi-ready',
};

final _constants = <String, String>{
  'outingPage': OutingRouteNames.page,
  'myOutings': OutingRouteNames.myOutings,
  'tripTaxiRequest': AppRoutes.tripTaxiRequest,
  'tripTaxiStatus': AppRoutes.tripTaxiStatus,
  'taxiRequestRing': AppRoutes.taxiRequestRing,
  'taxiRequests': AppRoutes.taxiRequests,
  'taxiRequestDetail': AppRoutes.taxiRequestDetail,
  'taxiBookings': AppRoutes.taxiBookings,
  'taxiRating': AppRoutes.taxiRating,
  'taxiReady': AppRoutes.taxiReady,
};

const _travellerFour = {'/outing', '/my-outings', '/trip-taxi-request', '/trip-taxi-status'};

const _driverSix = [
  '/taxi-request-ring',
  '/taxi-requests',
  '/taxi-request-detail',
  '/taxi-bookings',
  '/taxi-rating',
  '/taxi-ready',
];

void main() {
  test('every_new_route_constant_has_the_contract_value', () {
    expect(_constants, _contract);
    expect(_constants.length, 10);
    expect(AppRoutes.isRegistered('/trip-name'), isFalse);
  });

  test('all_six_driver_routes_are_driver_only_and_taxi_tab_keyed', () {
    for (final r in _driverSix) {
      expect(AppRoutes.taxiDriverOnly.contains(r), isTrue, reason: r);
      expect(AppRoutes.tabKeyForRoute(r), AppTabKeys.taxi, reason: r);
    }
    expect(AppRoutes.taxiDriverOnly.contains('/trip-taxi-status'), isFalse);
    expect(AppRoutes.tabKeyForRoute(AppRoutes.tripLeads), AppTabKeys.taxi);
  });

  test('map_pauses_on_every_new_full_page_route', () {
    final observer = MapPauseObserver();
    for (final name in _contract.values) {
      mapShouldPause.value = false;
      final route = MaterialPageRoute<void>(settings: RouteSettings(name: name), builder: (_) => const SizedBox());
      observer.didPush(route, null);
      expect(mapShouldPause.value, isTrue, reason: name);
      observer.didPop(route, null);
      expect(mapShouldPause.value, isFalse, reason: name);
    }
    mapShouldPause.value = false;
  });

  test('trip_pages_skip_the_district_gate_only_and_driver_pages_do_not', () {
    for (final r in _contract.values.where((r) => r.startsWith('/trip-') || r.contains('outing'))) {
      expect(GlobalLocationGates.areaExempt(r), isTrue, reason: r);
      expect(GlobalLocationGates.lockExempt(r), isFalse, reason: r);
    }
    for (final r in _driverSix) {
      expect(GlobalLocationGates.areaExempt(r), isFalse, reason: r);
    }
  });

  test('can_open_route_is_false_until_a_page_is_registered', () {
    final auth = AuthController();
    expect(_travellerFour.length + _driverSix.length, _contract.length);
    for (final r in _contract.values) {
      expect(AppRoutes.isRegistered(r), isTrue, reason: r);
    }
    for (final r in _travellerFour) {
      expect(auth.canOpenRoute(r), isTrue, reason: r);
    }
    const unregistered = '/taxi-request-unknown';
    expect(AppRoutes.isRegistered(unregistered), isFalse);
    expect(auth.canOpenRoute(unregistered), isFalse);
  });

  test('a_seeker_cannot_open_the_registered_driver_pages', () {
    final auth = AuthController();
    expect(auth.canListTaxis.value, isFalse);
    for (final r in _driverSix) {
      expect(auth.canOpenRoute(r), isFalse, reason: r);
    }
  });
}
