import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/notification_types.dart';
import 'package:bakhli/features/buddy/buddy_live.dart';
import 'package:bakhli/features/buddy/notices/models/notice_models.dart';
import 'package:bakhli/features/buddy/notices/notice_copy.dart';
import 'package:bakhli/features/buddy/notices/notice_strings.dart';
import 'package:bakhli/features/outings/models/outing_inbox_models.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/services/trip_push_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

NoticeRow _row(String kind, {Object? count, String? tripId, String? tripTitle, String? tripKind}) => NoticeRow.fromJson({
      'id': 'n1',
      'kind': kind,
      'count': ?count,
      'tripId': ?tripId,
      'tripTitle': ?tripTitle,
      'tripKind': ?tripKind,
      'createdAt': '2026-12-05T02:30:00Z',
    });

void main() {
  test('the three new kinds are known and are not social rows', () {
    for (final k in NoticeKinds.nudges) {
      expect(NoticeKinds.known(k), isTrue, reason: k);
      expect(NoticeKinds.social, isNot(contains(k)));
    }
  });

  test('profile views: singular, plural, no names, opens Profile views', () {
    final one = NoticeCopy.ofRow(_row(NoticeKinds.profileViewsDaily, count: 1))!;
    expect(one.title, 'Your profile is getting noticed');
    expect(one.body, '1 traveller viewed your profile yesterday.');
    expect(one.route, OutingRouteNames.profileViews);
    expect(one.args, isEmpty);
    expect(one.social, isFalse);
    expect(NoticeCopy.ofRow(_row(NoticeKinds.profileViewsDaily, count: '7'))!.body, '7 travellers viewed your profile yesterday.');
  });

  test('waiting friend requests: opens Friend requests on Received', () {
    final v = NoticeCopy.ofRow(_row(NoticeKinds.friendReqWaiting, count: 1))!;
    expect(v.title, 'Friend requests are waiting');
    expect(v.body, '1 person is waiting for your reply.');
    expect(v.route, OutingRouteNames.friendRequests);
    expect(v.args, {OutingRouteArgs.tab: 'received'});
    expect(NoticeCopy.ofRow(_row(NoticeKinds.friendReqWaiting, count: 3))!.body, '3 people are waiting for your reply.');
  });

  test('a count row with no count or zero draws nothing', () {
    for (final k in [NoticeKinds.profileViewsDaily, NoticeKinds.friendReqWaiting]) {
      expect(NoticeCopy.ofRow(_row(k)), isNull);
      expect(NoticeCopy.ofRow(_row(k, count: 0)), isNull);
      expect(NoticeCopy.ofRow(_row(k, count: 'x')), isNull);
    }
  });

  test('seats full: names the plan and opens it; without a visible title it opens nothing', () {
    final v = NoticeCopy.ofRow(_row(NoticeKinds.joinSeatsFull, tripId: 't1', tripTitle: 'Nainital trip', tripKind: 'plan'))!;
    expect(v.title, 'Seats are full');
    expect(v.body, 'Nainital trip has no seats left. Your join request has been closed.');
    expect(v.route, OutingRouteNames.page);
    expect(v.args, {'tripId': 't1'});
    final hidden = NoticeCopy.ofRow(_row(NoticeKinds.joinSeatsFull, tripId: 't1', tripKind: 'event'))!;
    expect(hidden.body, 'An event has no seats left. Your join request has been closed.');
    expect(hidden.route, isNull);
    expect(NoticeCopy.ofRow(_row(NoticeKinds.joinSeatsFull))!.body, startsWith('A plan has no seats left.'));
  });

  test('every tap target survives the live-route mapping', () {
    for (final n in [
      _row(NoticeKinds.profileViewsDaily, count: 2),
      _row(NoticeKinds.friendReqWaiting, count: 2),
      _row(NoticeKinds.joinSeatsFull, tripId: 't1', tripTitle: 'X'),
    ]) {
      final v = NoticeCopy.ofRow(n)!;
      final live = AppRoutes.liveTarget(v.route, v.args)!;
      expect(live.route, v.route);
      expect(live.args, v.args);
      expect(AppRoutes.travellerOnly, contains(live.route));
    }
  });

  test('an unknown kind draws nothing', () {
    expect(NoticeCopy.ofRow(_row('SomethingNew', count: 4, tripId: 't', tripTitle: 'T')), isNull);
  });

  test('the owner list keeps the count from Amount', () {
    final v = NoticeCopy.of(Notice.fromJson({'id': 'x', 'kind': NoticeKinds.profileViewsDaily, 'amount': 4}))!;
    expect(v.body, NoticeStrings.profileViewsBody(4));
  });

  test('hub type constants map to the wire values', () {
    expect(NotificationTypeKeys.toWire(NotificationTypeKeys.joinSeatsFull), NotificationTypeKeys.joinSeatsFullWire);
    expect(NotificationTypeKeys.toWire(NotificationTypeKeys.friendRequestsWaiting), NotificationTypeKeys.friendRequestsWaitingWire);
  });

  group('push refresh', () {
    setUp(() {
      Get.reset();
      SocialLive.reset();
    });
    tearDown(() {
      SocialLive.reset();
      SocialLive.meRefresher = null;
      Get.reset();
    });

    testWidgets('friend_requests_waiting refreshes friend requests and me', (t) async {
      var me = 0;
      SocialLive.meRefresher = () async => me++;
      final buddies = BuddyLive.buddies.value;
      TripPushSync.onPush('friend_requests_waiting', OutingRouteNames.friendRequests, {'tab': 'received'});
      await t.pump(const Duration(seconds: 6));
      expect(SocialLive.friendRequests.value, 1);
      expect(BuddyLive.buddies.value, buddies + 1);
      expect(SocialLive.joinRequests.value, 0);
      expect(me, 1);
    });

    testWidgets('join_seats_full refreshes that outing requests and the limits', (t) async {
      var me = 0;
      SocialLive.meRefresher = () async => me++;
      TripPushSync.onPush('join_seats_full', OutingRouteNames.page, {'tripId': 'seats-1'});
      await t.pump(const Duration(seconds: 6));
      expect(SocialLive.joinRequests.value, 1);
      expect(SocialLive.trip('seats-1', PlanScopes.requests).value, 1);
      expect(me, 1);
      SocialLive.forgetTrip('seats-1');
    });

    testWidgets('profile_viewed refreshes nothing social', (t) async {
      var me = 0;
      SocialLive.meRefresher = () async => me++;
      TripPushSync.onPush('profile_viewed', OutingRouteNames.profileViews, null);
      await t.pump(const Duration(seconds: 6));
      expect(SocialLive.friendRequests.value + SocialLive.joinRequests.value + me, 0);
    });
  });
}
