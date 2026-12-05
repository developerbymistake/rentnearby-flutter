import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/buddy/notices/models/notice_models.dart';
import 'package:bakhli/features/buddy/notices/notice_copy.dart';
import 'package:bakhli/features/buddy/notices/notice_strings.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/buddy/notices/widgets/notice_row.dart';
import 'package:bakhli/features/buddy/notices/widgets/social_notice_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../shared/social_test_support.dart';

Notice _n(String kind, {String? tripId, String? tripTitle = 'Manali trip', String? tripCity = 'Manali', String? refId, String? preview, bool read = false, int count = 1}) => Notice.fromJson({
      'id': 'n-$kind',
      'kind': kind,
      'tripId': tripId,
      'tripTitle': tripTitle,
      'tripCity': tripCity,
      'actorUserId': 'rohan',
      'actorName': 'Rohan M.',
      'refId': refId,
      'actorPhotoUrl': null,
      'actorUsername': 'Bakhli#52190466',
      'preview': preview,
      'count': count,
      'createdAt': '2026-11-26T10:00:00Z',
      'updatedAt': '2026-11-26T10:00:00Z',
      'isRead': read,
    });

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);

  test('all social kinds are known', () {
    expect(NoticeKinds.social, hasLength(8));
    for (final k in NoticeKinds.social) {
      expect(NoticeKinds.known(k), isTrue, reason: k);
    }
  });

  final cases = <(Notice, String, String, String, Map<String, dynamic>)>[
    (_n(NoticeKinds.friendRequest), 'Rohan sent you a friend request', 'Tap to accept or decline', OutingRouteNames.friendRequests, <String, dynamic>{}),
    (_n(NoticeKinds.friendAccepted), 'Rohan accepted your friend request', 'You are now friends', AppRoutes.traveller, {'userId': 'rohan'}),
    (
      _n(NoticeKinds.joinRequest, tripId: 'trip-1', refId: 'jr-1'),
      'Rohan asked to join Manali trip',
      'New request',
      OutingRouteNames.page,
      {'tripId': 'trip-1', 'openRequests': true},
    ),
    (_n(NoticeKinds.planInvite, tripId: 'trip-6'), 'Rohan invited you to Manali trip', 'Accept or decline', OutingRouteNames.page, {'tripId': 'trip-6'}),
    (_n(NoticeKinds.nearbyPosted, tripId: 'trip-5'), NoticeStrings.nearbyRow('Rohan'), NoticeStrings.nearbyLine, OutingRouteNames.page, {'tripId': 'trip-5'}),
  ];

  for (final (n, line, body, route, args) in cases) {
    test('${n.kind}: line, body, route and args', () {
      final v = NoticeCopy.of(n)!;
      expect(v.social, isTrue);
      expect(v.title, line);
      expect(v.body, body);
      expect(v.route, route);
      expect(v.args, args);
    });
  }

  test('an outing the reader can no longer see opens nothing and says a plan', () {
    final v = NoticeCopy.of(_n(NoticeKinds.planInvite, tripId: 't', tripTitle: null))!;
    expect(v.route, isNull);
    expect(v.title, contains(NoticeStrings.aPlan(false)));
  });

  test('accepted and declined join answers go to the page and the feed', () {
    expect(NoticeCopy.of(_n(NoticeKinds.joinAccepted, tripId: 'trip-2'))!.route, OutingRouteNames.page);
    expect(NoticeCopy.of(_n(NoticeKinds.joinDeclined, tripId: 'trip-3'))!.route, OutingRouteNames.feed);
  });

  testWidgets('a social row has no buttons: avatar, line, grey preview, time, unread dot; a tap opens', (t) async {
    Get.reset();
    var taps = 0;
    final n = _n(NoticeKinds.joinRequest, tripId: 'trip-1', refId: 'jr-1', preview: 'Same plan here');
    await pumpSocial(
      t,
      Scaffold(body: ListView(children: [NoticeRow(notice: n, now: DateTime.utc(2026, 11, 26, 10, 2), onTap: () => taps++)])),
    );
    expect(find.byType(SocialNoticeCard), findsOneWidget);
    expect(find.textContaining('asked to join Manali trip', findRichText: true), findsOneWidget);
    expect(find.text('2 min ago'), findsOneWidget);
    expect(find.byKey(SocialNoticeCard.dotKey), findsOneWidget);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);
    expect(find.text('Accept'), findsNothing);
    expect(find.text('Decline'), findsNothing);
    await t.tap(find.byType(SocialNoticeCard));
    expect(taps, 1);
    Get.reset();
  });

  testWidgets('a read social row has no dot', (t) async {
    Get.reset();
    final n = _n(NoticeKinds.friendAccepted, read: true);
    await pumpSocial(t, Scaffold(body: ListView(children: [NoticeRow(notice: n, onTap: () {})])));
    expect(find.byKey(SocialNoticeCard.dotKey), findsNothing);
    Get.reset();
  });
}
