import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/buddy/notices/notice_strings.dart';
import 'package:bakhli/features/friends/friends_strings.dart';
import 'package:bakhli/features/friends/screens/friends_screen.dart';
import 'package:bakhli/features/friends/widgets/friend_requests_tab.dart';
import 'package:bakhli/features/friends/widgets/friend_row.dart';
import 'package:bakhli/features/friends/widgets/friends_hub_empty.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/five_sizes.dart';
import '../outings/data/fake_outing_transport.dart';
import '../social/shared/social_test_support.dart';
import 'friends_test_kit.dart';

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  FakeOutingTransport withBoxes({List<Map<String, dynamic>> inbox = const [], List<Map<String, dynamic>> outbox = const []}) {
    final t = installFriends();
    t.when('GET', OutingPaths.friendRequests, (c) => page(c.params!['box'] == 'sent' ? outbox : inbox));
    return t;
  }

  testWidgets('P5: received rows with Decline and Accept; Accept leaves at once and shows the toast', (t) async {
    final tr = withBoxes(inbox: [received('r1', 'u1', 'Aman Rawat'), received('r2', 'u2', 'Riya Sen')]);
    final gate = Completer<void>();
    tr.when('POST', OutingPaths.acceptFriend('r1'), (_) async {
      await gate.future;
      return envelope({'state': 'accepted', 'friend': person('u1', 'Aman Rawat')});
    });
    await pumpSocial(t, const FriendsScreen(initialTab: FriendsTab.requests));
    expect(find.text('Aman Rawat'), findsOneWidget);
    expect(find.text(NoticeStrings.friendRequestKind), findsNWidgets(2));
    expect(find.byKey(FriendRequestsTab.declineKey('r1')), findsOneWidget);
    await t.tap(find.byKey(FriendRequestsTab.acceptKey('r1')));
    await t.pump();
    expect(find.text('Aman Rawat'), findsNothing, reason: 'optimistic');
    gate.complete();
    await settle(t);
    expect(find.text(FriendsStrings.nowFriends('Aman')), findsOneWidget);
    await drain(t);
  });

  testWidgets('P5: a failed Decline puts the row back (rollback) and toasts', (t) async {
    final tr = withBoxes(inbox: [received('r1', 'u1', 'Aman Rawat')]);
    tr.when('POST', OutingPaths.declineFriend('r1'), (c) => throw refusal(c.path, 500, 'Boom'));
    await pumpSocial(t, const FriendsScreen(initialTab: FriendsTab.requests));
    await t.tap(find.byKey(FriendRequestsTab.declineKey('r1')));
    await settle(t);
    expect(find.text('Aman Rawat'), findsOneWidget);
    await drain(t);
  });

  testWidgets('P5e: no friend requests shows the title and the line, no button', (t) async {
    withBoxes();
    await pumpSocial(t, const FriendsScreen(initialTab: FriendsTab.requests));
    expect(find.text(FriendsStrings.noReceived), findsOneWidget);
    expect(find.text(FriendsStrings.noReceivedLine), findsOneWidget);
    expect(find.byKey(FriendsHubEmpty.actionKey), findsNothing);
    expect(find.byType(StateCard), findsNothing);
  });

  testWidgets('P5c: no sent requests shows one line under the tabs', (t) async {
    withBoxes();
    await pumpSocial(t, const FriendsScreen(initialTab: FriendsTab.sent));
    expect(find.text(FriendsStrings.noSent), findsOneWidget);
    expect(find.byType(StateCard), findsNothing);
  });

  testWidgets('P5b: sent rows "Sent 3 hours ago" and Withdraw; P5c after the last one', (t) async {
    final tr = withBoxes(outbox: [sent('s1', 'u3', 'Niharika Rao')]);
    tr.when('DELETE', OutingPaths.cancelFriend('s1'), (_) => envelope(null));
    await pumpSocial(t, const FriendsScreen(initialTab: FriendsTab.sent));
    expect(find.text(FriendsStrings.sentAgo('3 hours ago')), findsOneWidget);
    expect(t.widget<RowPill>(find.byKey(FriendRequestsTab.withdrawKey('s1'))).look, RowPillLook.neutral);
    await t.tap(find.byKey(FriendRequestsTab.withdrawKey('s1')));
    await settle(t);
    expect(find.text('Niharika Rao'), findsNothing);
    expect(find.text(FriendsStrings.requestWithdrawn), findsOneWidget);
    expect(find.text(FriendsStrings.noSent), findsOneWidget);
    await drain(t);
  });

  testWidgets('load error = StateCard with Retry', (t) async {
    final tr = installFriends();
    tr.when('GET', OutingPaths.friendRequests, (c) => throw refusal(c.path, 500, 'Boom'));
    await pumpSocial(t, const FriendsScreen(initialTab: FriendsTab.requests));
    expect(find.text('Retry'), findsOneWidget);
  });

  test('route arg picks the tab', () {
    expect(FriendsScreen.requestsTabOf('sent'), FriendsTab.sent);
    expect(FriendsScreen.requestsTabOf(null), FriendsTab.requests);
  });

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('P5 and P5b fit at ${sizeLabel(size)} @$scale', (t) async {
        withBoxes(inbox: [received('r1', 'u1', 'Aman Rawat Singh Bisht')], outbox: [sent('s1', 'u3', 'Niharika Rao')]);
        await pumpAtSize(t, const FriendsScreen(initialTab: FriendsTab.requests), size, textScale: scale);
        await settle(t);
        expect(t.takeException(), isNull);
        await pumpAtSize(t, const FriendsScreen(initialTab: FriendsTab.sent), size, textScale: scale);
        await settle(t);
        expect(t.takeException(), isNull);
      });
    }
  }
}
