import 'dart:io';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:bakhli/services/trip_push_sync.dart';
import 'package:flutter_test/flutter_test.dart';

const _id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

void main() {
  test('every reminder push (15, 7, 3 days, start day) opens the page of that trip', () {
    for (final type in ['trip_starts_in_15_days', 'trip_starts_in_7_days', 'trip_starts_in_3_days', 'trip_starts_today']) {
      expect(TripPushSync.isTripType(type), isTrue, reason: type);
    }
    final live = AppRoutes.liveTarget('/trip-plan', const {'tripId': _id})!;
    expect(live.route, OutingRouteNames.page);
    expect(live.args, {OutingRouteArgs.tripId: _id});
    expect(AppRoutes.isRegistered(live.route), isTrue);
    expect(AppRoutes.travellerOnly, contains(live.route));
  });

  test('a tap and a cold start use the same data: /outing over main, refreshed in place when already open', () {
    final data = NotificationService.liveRouteData(const {
      'notification_type': 'trip_starts_in_15_days',
      'action_route': '/trip-plan',
      'action_args_json': '{"tripId":"$_id"}',
    });
    expect(data['action_route'], OutingRouteNames.page);
    expect(data['action_args_json'], contains(_id));
    expect(NotificationService.isOnTopOfMain(OutingRouteNames.page), isTrue);
    expect(NotificationService.refreshesInPlace(OutingRouteNames.page), isTrue);
  });

  test('every push and every in-place tap re-reads the Home card, before any early return', () {
    final src = File('lib/services/trip_push_sync.dart').readAsStringSync().replaceAll('\r\n', '\n');
    final push = src.indexOf('static void onPush(');
    final now = src.indexOf('static void refreshNow(');
    final first = src.indexOf('NextUpController.onPushIfRegistered();', push);
    expect(first, greaterThan(push));
    expect(first, lessThan(src.indexOf('if (!driver && !trip) return;', push)));
    expect(src.indexOf('NextUpController.onPushIfRegistered();', now), greaterThan(now));
    expect('NextUpController.onPushIfRegistered();'.allMatches(src).length, 2);
  });
}
