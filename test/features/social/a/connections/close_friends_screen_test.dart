import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/social/a/connections/close_friends_controller.dart';
import 'package:bakhli/features/social/a/connections/close_friends_screen.dart';
import 'package:bakhli/features/social/a/connections/connections_strings.dart';
import 'package:bakhli/features/social/a/connections/connections_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../../support/buddy_render.dart';
import '../../shared/social_test_support.dart';

Map<String, dynamic> _buddy(String id, String name, {int trips = 0}) =>
    {'userId': id, 'name': name, 'username': 'Bakhli#$id', 'initial': name.substring(0, 1), 'isNew': false, 'tripsTogether': trips, 'mutualCount': 0};

SocialFakeServer _server() {
  final s = installServer();
  s.on('GET', '/buddies', {
    'items': [_buddy('neeraj', 'Neeraj Khani', trips: 2), _buddy('riya', 'Riya Mehra')],
    'count': 2,
    'nextCursor': null,
  });
  return s;
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
  });
  tearDown(Get.reset);

  for (final size in socialSizes) {
    testWidgets('lists My Buddies as close friends with a star, Remove and Add from followers ($size)', (t) async {
      _server();
      await pumpSocial(t, const CloseFriendsScreen(), size: size);
      expect(find.text(ConnectionsStrings.closeFriends), findsOneWidget);
      expect(find.text(ConnectionsStrings.people(2)), findsOneWidget);
      expect(find.byKey(ConnectionRow.starKey), findsNWidgets(2));
      expect(find.byKey(CloseFriendsScreen.removeKey('neeraj')), findsOneWidget);
      expect(find.byKey(CloseFriendsScreen.addKey), findsOneWidget);
      await drain(t);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Remove asks, then removes with the existing buddy call', (t) async {
    final s = _server();
    s.on('DELETE', '/buddies/riya', {});
    await pumpSocial(t, const CloseFriendsScreen());
    await t.tap(find.byKey(CloseFriendsScreen.removeKey('riya')));
    await settle(t);
    await t.tap(find.descendant(of: find.byType(Dialog3D), matching: find.text(ConnectionsStrings.remove)));
    await settle(t);
    expect(s.calls('DELETE', '/buddies/riya'), hasLength(1));
    expect(find.byKey(const ValueKey('close_friend_riya')), findsNothing);
    expect(find.text(ConnectionsStrings.people(1)), findsOneWidget);
    await drain(t);
  });

  testWidgets('Add from followers opens the add buddies page', (t) async {
    _server();
    var opened = false;
    await pumpSocial(t, const CloseFriendsScreen(), pages: [
      GetPage(name: AppRoutes.addBuddies, page: () {
        opened = true;
        return const Scaffold();
      }),
    ]);
    await t.tap(find.byKey(CloseFriendsScreen.addKey));
    await settle(t);
    expect(opened, isTrue);
    await drain(t);
  });

  test('a failed remove puts the friend back', () async {
    final s = _server();
    s.refuse('DELETE', '/buddies/neeraj', status: 500, type: 'Failed');
    final c = CloseFriendsController();
    await c.load();
    expect(await c.remove('neeraj'), isNotNull);
    expect(c.friends.items.map((b) => b.userId), ['neeraj', 'riya']);
    expect(c.friends.total.value, 2);
  });
}
