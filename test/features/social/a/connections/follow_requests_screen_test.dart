import 'package:bakhli/features/social/a/connections/connections_strings.dart';
import 'package:bakhli/features/social/a/connections/follow_requests_controller.dart';
import 'package:bakhli/features/social/a/connections/follow_requests_screen.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/features/social/shared/social_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../../support/buddy_render.dart';
import '../../shared/social_test_support.dart';

SocialFakeServer _server() {
  final s = installServer();
  s.on('GET', '/social/follow-requests', {
    'items': [rowJson('kavya', 'Kavya Rao', followsMe: false)],
    'nextCursor': null,
    'total': 1,
  });
  s.on('GET', '/social/follow-requests/sent', {
    'items': [
      rowJson('meera', 'Meera T', followsMe: false, requested: true),
      rowJson('vikram', 'Vikram S', followsMe: false, requested: true),
    ],
    'nextCursor': null,
    'total': 2,
  });
  return s;
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    SocialLive.reset();
    putSeeker();
  });
  tearDown(Get.reset);

  for (final size in socialSizes) {
    testWidgets('Received shows Accept and Decline with the waiting count ($size)', (t) async {
      _server();
      await pumpSocial(t, const FollowRequestsScreen(), size: size);
      expect(find.text(ConnectionsStrings.followRequests), findsOneWidget);
      expect(find.text(SocialStringsA.waiting(1)), findsOneWidget);
      expect(find.byKey(const ValueKey('accept_kavya')), findsOneWidget);
      expect(find.byKey(const ValueKey('decline_kavya')), findsOneWidget);
      await drain(t);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Sent lists my pending requests with Cancel, the sent count and the limit note', (t) async {
    _server();
    await pumpSocial(t, const FollowRequestsScreen(tab: SocialNav.tabSent));
    expect(find.text(ConnectionsStrings.sentCount(2)), findsOneWidget);
    expect(find.byKey(FollowRequestsScreen.cancelKey('meera')), findsOneWidget);
    expect(find.byKey(FollowRequestsScreen.cancelKey('vikram')), findsOneWidget);
    expect(find.text(ConnectionsStrings.cancelNote), findsOneWidget);
    await drain(t);
  });

  testWidgets('Cancel uses the unfollow call, drops the row and shows a snack', (t) async {
    final s = _server();
    s.on('DELETE', '/social/travellers/meera/follow', {'state': 'none'});
    await pumpSocial(t, const FollowRequestsScreen(tab: SocialNav.tabSent));
    await t.tap(find.byKey(FollowRequestsScreen.cancelKey('meera')));
    await settle(t);
    expect(s.calls('DELETE', '/social/travellers/meera/follow'), hasLength(1));
    expect(find.byKey(const ValueKey('sent_meera')), findsNothing);
    expect(find.text(ConnectionsStrings.sentCount(1)), findsOneWidget);
    expect(find.text(ConnectionsStrings.requestCancelled), findsOneWidget);
    await drain(t);
  });

  testWidgets('switching tabs swaps the list', (t) async {
    _server();
    await pumpSocial(t, const FollowRequestsScreen());
    await t.tap(find.text(ConnectionsStrings.sent));
    await settle(t);
    expect(find.byKey(const ValueKey('sent_meera')), findsOneWidget);
    expect(find.byKey(const ValueKey('request_kavya')), findsNothing);
    await drain(t);
  });

  group('controller', () {
    test('accept removes the request and bumps the followers signal', () async {
      final s = _server();
      s.on('POST', '/social/follow-requests/kavya/accept', {});
      final c = FollowRequestsController();
      await c.refreshAll();
      final before = SocialLive.followers.value;
      expect(await c.answer('kavya', accept: true), isNull);
      expect(c.received.items, isEmpty);
      expect(c.received.total.value, 0);
      expect(SocialLive.followers.value, before + 1);
    });

    test('a failed cancel puts the row back', () async {
      final s = _server();
      s.refuse('DELETE', '/social/travellers/vikram/follow', status: 500, type: 'Failed');
      final c = FollowRequestsController();
      await c.refreshAll();
      expect(await c.cancel('vikram'), isNotNull);
      expect(c.sent.items.map((r) => r.person.userId), ['meera', 'vikram']);
      expect(c.sent.total.value, 2);
    });

    test('an unfollow from another screen drops that sent row', () async {
      _server();
      final c = FollowRequestsController();
      c.onInit();
      await c.refreshAll();
      SocialLive.followChange.trigger(('meera', false, false));
      expect(c.sent.items.map((r) => r.person.userId), ['vikram']);
      c.onClose();
    });
  });
}
