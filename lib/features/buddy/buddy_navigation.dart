import 'package:get/get.dart';

import '../../config/app_routes.dart';
import '../trip/trip_navigation.dart';
import 'scan/scan_outcome.dart';

abstract final class BuddyNavigation {
  static Future<dynamic>? _go(String route, Map<String, dynamic> args, {bool replace = false}) =>
      replace ? Get.offNamed(route, arguments: args) : Get.toNamed(route, arguments: args);

  static Future<ScanOutcome?> openScan() async {
    final r = await Get.toNamed(AppRoutes.buddyScan);
    return r is ScanOutcome ? r : null;
  }

  static Future<dynamic>? openMyShare(String tripId, {bool replace = false}) => _go(AppRoutes.tripMyShare, {'tripId': tripId}, replace: replace);

  static Future<dynamic>? openExpenses(String tripId, {String? tab, int? day, bool replace = false}) =>
      _go(AppRoutes.tripExpenses, {'tripId': tripId, 'tab': ?tab, 'day': ?day}, replace: replace);

  static Future<dynamic>? openExpenseRequests(String tripId) => _go(AppRoutes.tripExpenseRequests, {'tripId': tripId});

  static Future<dynamic>? openExpense(String tripId, String expenseId) => _go(AppRoutes.tripExpense, {'tripId': tripId, 'expenseId': expenseId});

  static Future<dynamic>? openSettleUp(String tripId) => _go(AppRoutes.tripSettle, {'tripId': tripId});

  static Future<dynamic>? openMoneySummary(String tripId) => _go(AppRoutes.tripMoneySummary, {'tripId': tripId});

  static Future<dynamic>? openMoneyHome(String tripId, {required bool tripEnded, required bool settled}) {
    if (!tripEnded) return openExpenses(tripId);
    return settled ? openMoneySummary(tripId) : openSettleUp(tripId);
  }

  static void openPlanATrip() => TripNavigation.openTripsTab();

  static void backToMyTrips() => TripNavigation.openTripsTab();
}
