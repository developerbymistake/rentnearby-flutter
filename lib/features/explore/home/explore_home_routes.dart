import 'package:get/get.dart';

import '../../../design/design.dart';
import '../explore_nav.dart';
import '../explore_route_names.dart';
import 'explore_destinations_screen.dart';
import 'explore_plans_list_screen.dart';

GetPage _page(String name, GetPageBuilder page) =>
    GetPage(name: name, page: page, customTransition: TemplateTransition(), transitionDuration: templateTransitionDuration);

/// E-L0 / E-L1 and E-D1; XA-INT adds them to `AppRoutes.routes` (traveller only).
final List<GetPage> exploreHomePages = [
  _page(ExploreRouteNames.plans, () => ExplorePlansListScreen(mode: ExploreNav.modeOf())),
  _page(ExploreRouteNames.destinations, () => const ExploreDestinationsScreen()),
];
