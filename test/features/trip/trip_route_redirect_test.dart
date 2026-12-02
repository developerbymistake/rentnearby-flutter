import 'dart:convert';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('removed trip pages land on the outing page of the same trip', () {
    for (final old in ['/trip-plan', '/trip-overview', '/trip-view', '/trip-day-plan', '/trip-post', '/trip-customize', '/trip-travellers', '/trip-invite']) {
      test(old, () {
        final live = AppRoutes.liveTarget(old, {'tripId': 't1', 'step': 'stay:1', 'day': 2})!;
        expect(live.route, OutingRouteNames.page);
        expect(live.args, {OutingRouteArgs.tripId: 't1'});
      });
    }

    test('an old join requests push opens the page with its requests sheet', () {
      final live = AppRoutes.liveTarget('/join-requests', {'tripId': 't1'})!;
      expect(live.route, OutingRouteNames.page);
      expect(live.args, {OutingRouteArgs.tripId: 't1', OutingRouteArgs.openRequests: true});
    });

    test('a deleted trip push opens its page, which shows the gone state', () {
      final live = AppRoutes.liveTarget('/my-trips', {'deletedTripId': 't9'})!;
      expect(live.route, OutingRouteNames.page);
      expect(live.args, {OutingRouteArgs.tripId: 't9'});
    });

    test('no trip id: My Trips, and an old invite without a trip goes to the inbox', () {
      expect(AppRoutes.liveTarget('/trip-plan', {'step': 'taxi'})!.route, OutingRouteNames.myOutings);
      expect(AppRoutes.liveTarget('/trip-invite', {'memberId': 'm1'})!.route, AppRoutes.notifications);
    });

    test('retired taxi pages open the outing page', () {
      for (final r in AppRoutes.retiredTripTaxiRoutes) {
        final live = AppRoutes.liveTarget(r, {'tripId': 't1', 'day': 2})!;
        expect(live.route, OutingRouteNames.page, reason: r);
      }
    });

    test('liveRouteData rewrites the push payload', () {
      final data = NotificationService.liveRouteData({
        'notification_type': 'TripGuideNudge',
        'action_route': '/trip-plan',
        'action_args_json': jsonEncode({'tripId': 't1', 'nudge': true}),
      });
      expect(data['action_route'], OutingRouteNames.page);
      expect(jsonDecode(data['action_args_json'] as String), {OutingRouteArgs.tripId: 't1'});
      expect(data['notification_type'], 'TripGuideNudge');
    });
  });

  group('removed list pages move to their replacements', () {
    test('old names', () {
      expect(AppRoutes.liveTarget('/my-trips')!.route, OutingRouteNames.myOutings);
      expect(AppRoutes.liveTarget('/travel-buddies')!.route, OutingRouteNames.feed);
      expect(AppRoutes.liveTarget('/follow-requests')!.route, OutingRouteNames.friendRequests);
      for (final r in ['/people', '/buddies', '/close-friends', '/follow-list', '/add-buddies']) {
        expect(AppRoutes.liveTarget(r)!.route, OutingRouteNames.friends, reason: r);
      }
      expect(AppRoutes.liveTarget('/seeker-plus')!.route, AppRoutes.plansBilling);
      final create = AppRoutes.liveTarget('/post-trip')!;
      expect(create.route, OutingRouteNames.create);
      expect(create.args, {OutingRouteArgs.kind: 'plan'});
    });
  });

  group('other targets are unchanged', () {
    test('a live route keeps its data object', () {
      final data = {'action_route': OutingRouteNames.page, 'action_args_json': '{"tripId":"t1"}'};
      expect(identical(NotificationService.liveRouteData(data), data), isTrue);
    });

    test('a step argument on another route is left alone', () {
      final args = {'tripId': 't1', 'step': 'stay:1'};
      final live = AppRoutes.liveTarget(AppRoutes.tripReplies, args)!;
      expect(live.route, AppRoutes.tripReplies);
      expect(identical(live.args, args), isTrue);
    });

    test('a null route gives null', () {
      expect(AppRoutes.liveTarget(null), isNull);
    });

    test('no removed route name is registered any more', () {
      for (final r in ['/trip-plan', '/trip-overview', '/trip-view', '/trip-post', '/post-trip', '/my-trips', '/travel-buddies', '/people', '/seeker-plus', '/trip-where']) {
        expect(AppRoutes.isRegistered(r), isFalse, reason: r);
      }
      for (final r in [...OutingRouteNames.all, AppRoutes.plansBilling, AppRoutes.planHistory]) {
        expect(AppRoutes.isRegistered(r), isTrue, reason: r);
      }
    });
  });
}
