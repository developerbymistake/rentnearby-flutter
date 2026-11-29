import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/social/a/connections/connections_strings.dart';
import 'package:bakhli/features/social/a/connections/follow_list_controller.dart';
import 'package:bakhli/features/social/a/connections/follow_list_screen.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/features/social/shared/social_nav.dart';
import 'package:bakhli/features/social/shared/social_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../../support/buddy_render.dart';
import '../../shared/social_test_support.dart';

SocialFakeServer _server() {
  final s = installServer();
  s.on('GET', '/social/followers', {
    'items': [
      rowJson('neeraj', 'Neeraj Khani', iFollow: true),
      rowJson('aman', 'Aman Kumar'),
    ],
    'nextCursor': null,
    'total': 24,
    'buddies': 1,
  });
  s.on('GET', '/social/following', {
    'items': [rowJson('riya', 'Riya Mehra', followsMe: false, iFollow: true)],
    'nextCursor': null,
    'total': 31,
  });
  return s;
}

Finder _inDialog(String text) => find.descendant(of: find.byType(Dialog3D), matching: find.text(text));

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
  });
  tearDown(Get.reset);

  for (final size in socialSizes) {
    testWidgets('followers tab: counts in the subtitle, Remove for a followed-back row, Follow back for the other ($size)', (t) async {
      _server();
      await pumpSocial(t, const FollowListScreen(), size: size);
      expect(find.text('${SocialStringsA.followersCount(24)} · ${SocialStringsA.followingCount(31)}'), findsOneWidget);
      expect(find.byKey(FollowListScreen.removeKey('neeraj')), findsOneWidget);
      expect(find.byKey(FollowListScreen.removeKey('aman')), findsNothing);
      expect(find.descendant(of: find.byKey(const ValueKey('follower_aman')), matching: find.text(SocialStrings.followBack)), findsOneWidget);
      expect(find.text(SocialStrings.followEachOther), findsOneWidget);
      await drain(t);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('the following argument opens on the Following tab', (t) async {
    _server();
    await pumpSocial(t, const FollowListScreen(tab: SocialNav.tabFollowing));
    expect(find.byKey(const ValueKey('following_riya')), findsOneWidget);
    expect(find.byKey(const ValueKey('follower_neeraj')), findsNothing);
    await drain(t);
  });

  testWidgets('Remove asks first, then removes the row and lowers the count', (t) async {
    final s = _server();
    s.on('DELETE', '/social/followers/neeraj', {});
    await pumpSocial(t, const FollowListScreen());
    await t.tap(find.byKey(FollowListScreen.removeKey('neeraj')));
    await settle(t);
    expect(find.text(ConnectionsStrings.removeFollowerAsk), findsOneWidget);
    await t.tap(_inDialog(ConnectionsStrings.remove));
    await settle(t);
    expect(s.calls('DELETE', '/social/followers/neeraj'), hasLength(1));
    expect(find.byKey(const ValueKey('follower_neeraj')), findsNothing);
    expect(find.text('${SocialStringsA.followersCount(23)} · ${SocialStringsA.followingCount(31)}'), findsOneWidget);
    await drain(t);
  });

  testWidgets('cancelling the confirm keeps the follower', (t) async {
    final s = _server();
    await pumpSocial(t, const FollowListScreen());
    await t.tap(find.byKey(FollowListScreen.removeKey('neeraj')));
    await settle(t);
    await t.tap(_inDialog('Cancel'));
    await settle(t);
    expect(s.calls('DELETE', '/social/followers/neeraj'), isEmpty);
    expect(find.byKey(const ValueKey('follower_neeraj')), findsOneWidget);
    await drain(t);
  });

  testWidgets('search sends q to both lists and keeps the header counts', (t) async {
    final s = _server();
    await pumpSocial(t, const FollowListScreen());
    await t.tap(find.byKey(FollowListScreen.searchButtonKey));
    await settle(t);
    await t.enterText(find.byKey(FollowListScreen.searchFieldKey), 'ne');
    await t.pump(const Duration(milliseconds: 350));
    await settle(t);
    expect(s.calls('GET', '/social/followers').last.queryParameters['q'], 'ne');
    expect(s.calls('GET', '/social/following').last.queryParameters['q'], 'ne');
    expect(find.text('${SocialStringsA.followersCount(24)} · ${SocialStringsA.followingCount(31)}'), findsOneWidget);
    await drain(t);
  });

  group('controller', () {
    test('a failed remove puts the row and the count back', () async {
      final s = _server();
      s.refuse('DELETE', '/social/followers/neeraj', status: 500, type: 'Failed');
      final c = FollowListController();
      await c.refreshAll();
      expect(c.followers.items, hasLength(2));
      final error = await c.removeFollower('neeraj');
      expect(error, isNotNull);
      expect(c.followers.items.map((r) => r.person.userId), ['neeraj', 'aman']);
      expect(c.followersCount.value, 24);
    });

    test('a follow change updates the row in both lists', () async {
      _server();
      final c = FollowListController();
      await c.refreshAll();
      c.onFollowChanged('aman', false, true);
      expect(c.followers.items.firstWhere((r) => r.person.userId == 'aman').followRequested, isTrue);
    });
  });
}
