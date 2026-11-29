import 'package:flutter/widgets.dart';

import '../../shared/social_nav.dart';
import '../connections/close_friends_screen.dart';
import '../connections/follow_list_screen.dart';
import '../connections/follow_requests_screen.dart';
import 'people_screen.dart';

/// The /people and /buddies routes: old list tabs (pushes, notices) open their own pages.
abstract final class PeopleRoute {
  static Widget forTab(String? tab) => switch (tab) {
        SocialNav.tabFollowers || SocialNav.tabFollowing => FollowListScreen(tab: tab!),
        SocialNav.tabBuddies => const CloseFriendsScreen(),
        SocialNav.tabRequests => const FollowRequestsScreen(),
        _ => const PeopleScreen(),
      };
}
