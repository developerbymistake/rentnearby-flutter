import 'package:get/get.dart';
import '../../config/app_routes.dart';
import '../../design/design.dart';
import 'enquiries/stay_enquiries_screen.dart';
import 'guest/stay_detail_screen.dart';
import 'guest/v2/stay_landing_screen_v2.dart';
import '../stay_owner/hub/stay_hub_screen.dart';
import 'setup/stay_share_details_screen.dart';
import 'setup/stay_basic_details_screen.dart';
import 'setup/stay_rooms_screen.dart';
import 'setup/stay_rules_screen.dart';
import 'setup/stay_onboarding_screen.dart';

final List<GetPage> stayPages = [
  GetPage(
    name: AppRoutes.staySetup,
    page: () => const StayOnboardingScreen(),
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: AppRoutes.stayBasicDetails,
    page: () => const StayBasicDetailsScreen(),
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: AppRoutes.stayRooms,
    page: () => const StayRoomsScreen(),
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: AppRoutes.stayRules,
    page: () => const StayRulesScreen(),
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: AppRoutes.myStays,
    page: () => const StayHubScreen(),
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: AppRoutes.stayDetail,
    page: () => const StayDetailScreen(),
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: AppRoutes.stayBrowse,
    page: () => const StayLandingScreenV2(root: false),
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: AppRoutes.stayShareDetails,
    page: () => const StayShareDetailsScreen(),
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: AppRoutes.stayEnquiries,
    page: () => const StayEnquiriesScreen(),
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
];
