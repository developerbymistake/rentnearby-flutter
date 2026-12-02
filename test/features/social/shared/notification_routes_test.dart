import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the outing, friends and chat pages sit on top of main, so a push keeps a half-filled page below', () {
    for (final route in [OutingRouteNames.page, OutingRouteNames.friends, OutingRouteNames.friendRequests, AppRoutes.settings, AppRoutes.editProfile, AppRoutes.dmRoom]) {
      expect(NotificationService.isOnTopOfMain(route), isTrue, reason: route);
    }
  });

  test('the outing page, My Trips and friend lists refresh in place when the push is for the open page', () {
    for (final route in [OutingRouteNames.page, OutingRouteNames.myOutings, OutingRouteNames.friends, OutingRouteNames.friendRequests]) {
      expect(NotificationService.refreshesInPlace(route), isTrue, reason: route);
    }
  });
}
