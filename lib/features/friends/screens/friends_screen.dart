import 'package:flutter/material.dart';

import '../../buddy/shared/widgets/buddy_page.dart';
import '../../outings/outing_route_names.dart';
import '../explore/friends_explore_tab.dart';
import '../friends_strings.dart';
import '../models/friend_models.dart';
import '../widgets/friend_requests_tab.dart';
import '../widgets/friends_hub_header.dart';
import '../widgets/friends_hub_tabs.dart';
import '../widgets/friends_list_tab.dart';

export '../widgets/friends_hub_tabs.dart' show FriendsTab;

/// The one Friends page: Requests, Friends, Sent and Explore. Only the selected tab is mounted, so each visit loads fresh.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key, this.initialTab = FriendsTab.friends});

  final FriendsTab initialTab;

  /// The `/friend-requests` route: Sent when its tab argument says so, else Requests.
  static FriendsTab requestsTabOf(Object? tab) => tab == FriendRequestBox.sent.wire ? FriendsTab.sent : FriendsTab.requests;

  /// The `/friends` route: friend pushes name `received`; without a tab it is the Friends tab.
  static FriendsTab friendsTabOf(Object? tab) {
    if (tab == FriendRequestBox.received.wire) return FriendsTab.requests;
    return tab == FriendRequestBox.sent.wire ? FriendsTab.sent : FriendsTab.friends;
  }

  // A list, not one field: a replaced page is disposed only after its successor is already mounted.
  static final List<_FriendsScreenState> _mounted = [];

  /// Whether a push for [route] and [tab] is about the tab on screen; null when there is nothing to compare.
  static bool? showsPushTarget(String route, Object? tab) {
    if (tab == null || _mounted.isEmpty) return null;
    final target = switch (route) {
      OutingRouteNames.friends => friendsTabOf(tab),
      OutingRouteNames.friendRequests => requestsTabOf(tab),
      _ => null,
    };
    return target == null ? null : _mounted.last._tab == target;
  }

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  late FriendsTab _tab = widget.initialTab;

  @override
  void initState() {
    super.initState();
    FriendsScreen._mounted.add(this);
  }

  @override
  void dispose() {
    FriendsScreen._mounted.remove(this);
    super.dispose();
  }

  void _select(FriendsTab tab) {
    if (tab == _tab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = tab);
  }

  Widget _body() => switch (_tab) {
        FriendsTab.requests => const FriendRequestsTab(key: ValueKey(FriendsTab.requests), box: FriendRequestBox.received),
        FriendsTab.friends => FriendsListTab(key: const ValueKey(FriendsTab.friends), onExplore: () => _select(FriendsTab.explore)),
        FriendsTab.sent => const FriendRequestsTab(key: ValueKey(FriendsTab.sent), box: FriendRequestBox.sent),
        FriendsTab.explore => const FriendsExploreTab(),
      };

  @override
  Widget build(BuildContext context) {
    return BuddyPage(
      title: FriendsStrings.friends,
      header: FriendsHubHeader(onBack: () => Navigator.of(context).maybePop()),
      scroll: false,
      top: FriendsHubTabs(selected: _tab, onSelect: _select),
      body: _body(),
    );
  }
}
