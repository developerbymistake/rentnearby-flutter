import 'package:bakhli/design/extra/ext_buddy.dart';
import 'package:bakhli/design/extra/ext_chat.dart';
import 'package:bakhli/features/buddy/widgets/username_qr_sheet.dart';
import 'package:bakhli/features/buddy/buddy_strings.dart';
import 'package:bakhli/features/friends/controllers/friend_quota_controller.dart';
import 'package:bakhli/features/friends/explore/friends_explore_tab.dart';
import 'package:bakhli/features/friends/friends_pages.dart';
import 'package:bakhli/features/friends/friends_strings.dart';
import 'package:bakhli/features/friends/models/friend_models.dart';
import 'package:bakhli/features/friends/screens/friends_screen.dart';
import 'package:bakhli/features/friends/widgets/friend_requests_tab.dart';
import 'package:bakhli/features/friends/widgets/friends_hub_empty.dart';
import 'package:bakhli/features/friends/widgets/friends_hub_header.dart';
import 'package:bakhli/features/friends/widgets/friends_hub_tabs.dart';
import 'package:bakhli/features/friends/widgets/friends_list_tab.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:flutter/material.dart';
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

  FakeOutingTransport stub(FakeOutingTransport t) {
    t.when('GET', OutingPaths.friends, (_) => page(const []));
    t.when('GET', OutingPaths.friendRequests, (c) => page(const []));
    return t;
  }

  bool selected(WidgetTester t, FriendsTab tab) => t.widget<Semantics>(find.byKey(FriendsHubTabs.tabKey(tab))).properties.selected!;

  testWidgets('header, four tabs, Friends selected by default; only the open tab is loaded', (t) async {
    final tr = stub(installFriends());
    await pumpSocial(t, const FriendsScreen());
    expect(find.text(FriendsStrings.travelConnections), findsOneWidget);
    for (final tab in FriendsTab.values) {
      expect(find.byKey(FriendsHubTabs.tabKey(tab)), findsOneWidget);
      expect(selected(t, tab), tab == FriendsTab.friends);
    }
    expect(find.byKey(FriendsListTab.searchKey), findsOneWidget);
    expect(tr.calls.where((c) => c.path == OutingPaths.friendRequests), isEmpty);
  });

  testWidgets('tapping a tab swaps the body; the search field is only on Friends', (t) async {
    final tr = stub(installFriends());
    await pumpSocial(t, const FriendsScreen());
    await t.tap(find.byKey(FriendsHubTabs.tabKey(FriendsTab.requests)));
    await settle(t);
    expect(find.byType(FriendRequestsTab), findsOneWidget);
    expect(find.byKey(FriendsListTab.searchKey), findsNothing);
    expect(tr.calls.last.params!['box'], 'received');
    await t.tap(find.byKey(FriendsHubTabs.tabKey(FriendsTab.sent)));
    await settle(t);
    expect(find.text(FriendsStrings.noSent), findsOneWidget);
    expect(tr.calls.last.params!['box'], 'sent');
    await t.tap(find.byKey(FriendsHubTabs.tabKey(FriendsTab.explore)));
    await settle(t);
    expect(find.byType(FriendsExploreTab), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('Accept on Requests, then the Friends tab reads the list again and shows the new friend', (t) async {
    final tr = installFriends();
    var accepted = false;
    tr.when('GET', OutingPaths.friends, (_) => page(accepted ? [friend('u1', 'Aman Rawat')] : const []));
    tr.when('GET', OutingPaths.friendRequests, (_) => page(accepted ? const [] : [received('r1', 'u1', 'Aman Rawat')]));
    tr.when('POST', OutingPaths.acceptFriend('r1'), (_) {
      accepted = true;
      return envelope({'state': 'accepted', 'friend': person('u1', 'Aman Rawat')});
    });
    await pumpSocial(t, const FriendsScreen());
    await t.tap(find.byKey(FriendsHubTabs.tabKey(FriendsTab.requests)));
    await settle(t);
    await t.tap(find.byKey(FriendRequestsTab.acceptKey('r1')));
    await settle(t);
    await t.tap(find.byKey(FriendsHubTabs.tabKey(FriendsTab.friends)));
    await settle(t);
    expect(find.byKey(FriendsListTab.messageKey('u1')), findsOneWidget);
    await drain(t);
  });

  testWidgets('Explore travellers on the empty Friends tab opens the Explore tab', (t) async {
    stub(installFriends());
    await pumpSocial(t, const FriendsScreen());
    await t.tap(find.byKey(FriendsHubEmpty.actionKey));
    await settle(t);
    expect(selected(t, FriendsTab.explore), isTrue);
    expect(find.byType(FriendsExploreTab), findsOneWidget);
  });

  testWidgets('badges show the held counts only and no quota call is made', (t) async {
    final server = installServer();
    final tr = stub(await putMe(server, me: meJson(friendRequests: 2)));
    FriendQuotaController.to.apply(const FriendQuota(used: 0, max: 2, waiting: 1));
    await pumpSocial(t, const FriendsScreen());
    expect(find.descendant(of: find.byKey(FriendsHubTabs.badgeKey(FriendsTab.requests)), matching: find.text('2')), findsOneWidget);
    expect(find.descendant(of: find.byKey(FriendsHubTabs.badgeKey(FriendsTab.sent)), matching: find.text('1')), findsOneWidget);
    expect(find.byKey(FriendsHubTabs.badgeKey(FriendsTab.friends)), findsNothing);
    expect(find.byKey(FriendsHubTabs.badgeKey(FriendsTab.explore)), findsNothing);
    expect(tr.calls.where((c) => c.path == OutingPaths.friendQuota), isEmpty);
    await drain(t);
  });

  testWidgets('no counts held = no badge; no username = My QR disabled', (t) async {
    stub(installFriends());
    await pumpSocial(t, const FriendsScreen());
    expect(find.byKey(FriendsHubTabs.badgeKey(FriendsTab.requests)), findsNothing);
    expect(find.byKey(FriendsHubTabs.badgeKey(FriendsTab.sent)), findsNothing);
    expect(t.widget<ChatRoundButton3D>(find.byKey(FriendsHubHeader.qrKey)).onTap, isNull);
  });

  testWidgets('Search opens Find by username', (t) async {
    putSeeker();
    stub(installFriends());
    await pumpSocial(t, const FriendsScreen());
    await t.tap(find.byKey(FriendsHubHeader.searchKey));
    await settle(t);
    expect(find.text(SocialStringsA.findByUsername), findsOneWidget);
    await drain(t);
  });

  testWidgets('QR opens My QR', (t) async {
    putSeeker();
    stub(installFriends());
    await pumpSocial(t, const FriendsScreen());
    await t.tap(find.byKey(FriendsHubHeader.qrKey));
    await settle(t);
    final sheet = find.byType(UsernameQrSheet);
    expect(sheet, findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.byType(UsernameQrCard)), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text(BuddyStrings.qrSubtitle)), findsOneWidget);
    expect(find.byKey(UsernameQrSheet.scanKey), findsOneWidget);
    expect(find.byKey(UsernameQrSheet.findKey), findsOneWidget);
    await drain(t);
  });

  for (final (name, route, args, tab) in <(String, String, Object?, FriendsTab)>[
    ('/friends', OutingRouteNames.friends, null, FriendsTab.friends),
    ('/friends tab=received', OutingRouteNames.friends, {OutingRouteArgs.tab: 'received'}, FriendsTab.requests),
    ('/friends tab=friends', OutingRouteNames.friends, {OutingRouteArgs.tab: 'friends'}, FriendsTab.friends),
    ('/friends tab=sent', OutingRouteNames.friends, {OutingRouteArgs.tab: 'sent'}, FriendsTab.sent),
    ('/friend-requests', OutingRouteNames.friendRequests, const <String, dynamic>{}, FriendsTab.requests),
    ('/friend-requests tab=sent', OutingRouteNames.friendRequests, {OutingRouteArgs.tab: FriendRequestBox.sent.wire}, FriendsTab.sent),
  ]) {
    testWidgets('route $name opens the page on ${tab.name}', (t) async {
      stub(installFriends());
      await pumpSocial(t, const SizedBox(), pages: friendsPages);
      Get.toNamed(route, arguments: args);
      await settle(t);
      expect(find.byType(FriendsScreen), findsOneWidget);
      expect(selected(t, tab), isTrue);
      await drain(t);
    });
  }

  testWidgets('app already on the page: a push is in place only for the tab on screen', (t) async {
    stub(installFriends());
    await pumpSocial(t, const SizedBox(), pages: friendsPages);
    Get.toNamed(OutingRouteNames.friends, arguments: {OutingRouteArgs.tab: 'received'});
    await settle(t);
    bool inPlace(String tab) => NotificationService.isOpenScreen(OutingRouteNames.friends, {OutingRouteArgs.tab: tab});
    expect(inPlace('received'), isTrue);
    expect(inPlace('friends'), isFalse);
    await t.tap(find.byKey(FriendsHubTabs.tabKey(FriendsTab.friends)));
    await settle(t);
    expect(inPlace('received'), isFalse, reason: 'the page opened on Requests but the user left it');
    expect(inPlace('friends'), isTrue);
    await drain(t);
  });

  testWidgets('an accepted push handled in place reloads the friends list', (t) async {
    final tr = installFriends();
    var accepted = false;
    tr.when('GET', OutingPaths.friends, (_) => page(accepted ? [friend('u1', 'Aman Rawat')] : const []));
    await pumpSocial(t, const FriendsScreen());
    accepted = true;
    NotificationService.bumpSocialFor(OutingRouteNames.friends, {OutingRouteArgs.tab: 'friends'});
    await settle(t);
    expect(find.byKey(FriendsListTab.messageKey('u1')), findsOneWidget);
    await drain(t);
  });

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('header and tabs fit at ${sizeLabel(size)} @$scale', (t) async {
        final server = installServer();
        stub(await putMe(server, me: meJson(friendRequests: 120)));
        await pumpAtSize(t, const FriendsScreen(), size, textScale: scale);
        await settle(t);
        expect(t.takeException(), isNull);
        await drain(t);
      });
    }
  }
}
