import 'package:get/get.dart';

import '../../../config/app_routes.dart';
import '../../../design/design.dart';
import '../../buddy/buddy_routes.dart';
import '../../face/face_flow_screen.dart';
import 'edit/edit_profile_screen.dart';
import 'photos/photos_page.dart';
import 'profile/travel_levels_screen.dart';
import 'profile/traveller_profile_screen.dart';
import 'settings/notification_settings_screen.dart';
import 'settings/settings_screen.dart';

GetPage<dynamic> _page(String name, GetPageBuilder page) =>
    GetPage(name: name, page: page, customTransition: TemplateTransition(), transitionDuration: templateTransitionDuration);

final List<GetPage<dynamic>> socialPagesA = [
  _page(AppRoutes.settings, () => const SettingsScreen()),
  _page(AppRoutes.notificationSettings, () => const NotificationSettingsScreen()),
  _page(AppRoutes.editProfile, () => const EditProfileScreen()),
  _page(AppRoutes.yourPhotos, () => const PhotosPage()),
  _page(AppRoutes.faceVerify, () => const FaceFlowScreen()),
  _page(
    AppRoutes.traveller, () => TravellerProfileScreen(userId: BuddyArgs.text(BuddyArgs.current, 'userId'))),
  _page(AppRoutes.travelLevels, () => const TravelLevelsScreen()),
];
