import 'package:get/get.dart';

import '../../../config/app_routes.dart';
import '../../../design/design.dart';
import '../../buddy/buddy_routes.dart';
import 'connections/close_friends_screen.dart';
import 'connections/follow_list_screen.dart';
import 'connections/follow_requests_screen.dart';
import 'edit/edit_profile_screen.dart';
import 'people/add_buddies_screen.dart';
import 'people/people_route.dart';
import 'profile/travel_levels_screen.dart';
import 'profile/traveller_profile_screen.dart';
import 'settings/notification_settings_screen.dart';
import 'settings/settings_screen.dart';
import '../shared/social_nav.dart';

GetPage<dynamic> _page(String name, GetPageBuilder page) =>
    GetPage(name: name, page: page, customTransition: TemplateTransition(), transitionDuration: templateTransitionDuration);

final List<GetPage<dynamic>> socialPagesA = [
  _page(AppRoutes.settings, () => const SettingsScreen()),
  _page(AppRoutes.notificationSettings, () => const NotificationSettingsScreen()),
  _page(AppRoutes.editProfile, () => const EditProfileScreen()),
  _page(AppRoutes.traveller, () => TravellerProfileScreen(userId: BuddyArgs.text(BuddyArgs.current, 'userId'))),
  _page(AppRoutes.people, () => PeopleRoute.forTab(BuddyArgs.textOrNull(BuddyArgs.current, 'tab'))),
  _page(AppRoutes.addBuddies, () => const AddBuddiesScreen()),
  _page(AppRoutes.followList, () => FollowListScreen(tab: BuddyArgs.textOrNull(BuddyArgs.current, 'tab') ?? SocialNav.tabFollowers)),
  _page(AppRoutes.closeFriends, () => const CloseFriendsScreen()),
  _page(AppRoutes.followRequests, () => FollowRequestsScreen(tab: BuddyArgs.textOrNull(BuddyArgs.current, 'tab') ?? SocialNav.tabReceived)),
  _page(AppRoutes.travelLevels, () => const TravelLevelsScreen()),
];
