import 'dart:io';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/notification_types.dart';
import 'package:bakhli/features/buddy/buddy_live.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every route of the new pushes is a registered page', () {
    for (final route in [
      '/outing',
      '/outing-feed',
      '/my-enquiries',
      '/trip-taxi-status',
      '/notifications',
      '/my-stays',
      '/my-taxi',
      '/my-jobs',
      '/taxi-requests',
      '/listing-reports',
    ]) {
      final live = AppRoutes.liveTarget(route, const {})!;
      expect(AppRoutes.isRegistered(live.route), isTrue, reason: route);
    }
    expect(AppRoutes.liveTarget('/trip-plan', const {'tripId': 't1'})!.route, OutingRouteNames.page);
    expect(NotificationService.refreshesInPlace(OutingRouteNames.feed), isTrue);
  });

  test('openRequests is read from the server string and the in-app bool', () {
    expect(OutingRouteArgs.opensRequests({'openRequests': 'true'}), isTrue);
    expect(OutingRouteArgs.opensRequests({'openRequests': true}), isTrue);
    expect(OutingRouteArgs.opensRequests({'openRequests': 'false'}), isFalse);
    expect(OutingRouteArgs.opensRequests(const {}), isFalse);
    expect(File('lib/features/outings/page_routes.dart').readAsStringSync(), contains('OutingRouteArgs.opensRequests('));
  });

  test('the type sets cover the new and the missed types', () {
    expect(NotificationTypeKeys.isTravellerTaxi('taxi_choose_driver'), isTrue);
    expect(NotificationTypeKeys.isDriverTaxi('taxi_selection_missed'), isTrue);
    expect(NotificationTypeKeys.ownerTaxi, containsAll(['driver_photo_removed', 'taxi_removed_by_admin']));
    expect(NotificationTypeKeys.ownerStay,
        containsAll(['stay_removed_by_admin', 'stay_job_closed_by_admin', 'stay_job_removed_by_admin']));
    for (final type in ['stay_removed_by_admin', 'StayRemovedByAdmin', 'stay_approved', 'StayRejected']) {
      expect(NotificationTypeKeys.refreshesStayStatus(type), isTrue, reason: type);
    }
    for (final type in ['taxi_removed_by_admin', 'TaxiRemovedByAdmin', 'driver_photo_removed', 'DriverPhotoRemoved']) {
      expect(NotificationTypeKeys.refreshesTaxiStatus(type), isTrue, reason: type);
    }
    expect(NotificationTypeKeys.refreshesTaxiStatus('stay_approved'), isFalse);
    expect(BuddyWireTypes.all, containsAll(['friend_request_received', 'friend_request_accepted']));
  });

  test('asks at most three times, three days apart', () {
    final now = DateTime.utc(2030, 1, 10);
    bool due(int asks, Duration? ago) =>
        NotificationService.askDue(asks: asks, lastAt: ago == null ? null : now.subtract(ago), now: now);
    expect(due(0, null), isTrue);
    expect(due(1, const Duration(days: 2, hours: 23)), isFalse);
    expect(due(1, const Duration(days: 3)), isTrue);
    expect(due(3, const Duration(days: 30)), isFalse);
  });

  test('app side of the data-only path', () {
    final src = File('lib/services/notification_service.dart').readAsStringSync();
    expect(src, isNot(contains('onMessageOpenedApp')));
    expect(src, isNot(contains('getInitialMessage')));
    expect(src, isNot(contains('message.notification')));
    // Both entry points gate before anything else.
    expect('PushGate.check('.allMatches(src).length, 2);
    expect(src, contains('if (StorageService.isLoggedIn || _remoteClear != null) return;'));
    expect(File('lib/controllers/auth_controller.dart').readAsStringSync(), isNot(contains("'/auth/logout'")));
  });
}
