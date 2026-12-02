import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(SocialLive.reset);

  test('every social and outing page is pushed on top of main, so a push never rebuilds main', () {
    for (final route in [
      AppRoutes.settings,
      AppRoutes.editProfile,
      AppRoutes.traveller,
      AppRoutes.dmRoom,
      AppRoutes.travelLevels,
      AppRoutes.plansBilling,
      ...OutingRouteNames.all,
    ]) {
      expect(NotificationService.isOnTopOfMain(route), isTrue, reason: route);
    }
  });

  test('an open outing page, My Trips, feed or friend list refreshes in place', () {
    for (final route in [OutingRouteNames.page, OutingRouteNames.myOutings, OutingRouteNames.feed, OutingRouteNames.friends, OutingRouteNames.friendRequests]) {
      expect(NotificationService.refreshesInPlace(route), isTrue, reason: route);
    }
  });

  test('a push for an open outing page bumps the scope that page reloads on', () {
    final page = SocialLive.trip('t1', PlanScopes.page).value;
    final requests = SocialLive.trip('t1', PlanScopes.requests).value;
    NotificationService.bumpSocialFor(OutingRouteNames.page, {OutingRouteArgs.tripId: 't1'});
    NotificationService.bumpSocialFor(OutingRouteNames.page, {OutingRouteArgs.tripId: 't1', OutingRouteArgs.openRequests: 'true'});
    NotificationService.bumpSocialFor(OutingRouteNames.friendRequests);
    NotificationService.bumpSocialFor(AppRoutes.tripReplies);
    expect(SocialLive.trip('t1', PlanScopes.page).value, page + 1);
    expect(SocialLive.trip('t1', PlanScopes.requests).value, requests + 1);
    expect(SocialLive.joinRequests.value, 1);
    expect(SocialLive.friendRequests.value, 1);
  });
}
