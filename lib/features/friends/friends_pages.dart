import 'package:get/get.dart';

import '../../design/design.dart';
import '../outings/outing_nav.dart';
import '../outings/outing_route_names.dart';
import '../profile_views/profile_views_screen.dart';
import 'screens/friend_requests_screen.dart';
import 'screens/friends_screen.dart';

GetPage<dynamic> _page(String name, GetPageBuilder page) =>
    GetPage(name: name, page: page, customTransition: TemplateTransition(), transitionDuration: templateTransitionDuration);

/// Pages of lane APP-3 reached by route name (OutingRouteNames); APP-7 registers them with the traveller gate.
final List<GetPage<dynamic>> friendsPages = [
  _page(OutingRouteNames.friends, () => const FriendsScreen()),
  _page(OutingRouteNames.friendRequests, () => FriendRequestsScreen(box: FriendRequestsScreen.boxOf(OutingNav.args()[OutingRouteArgs.tab]))),
  _page(OutingRouteNames.profileViews, () => const ProfileViewsScreen()),
];
