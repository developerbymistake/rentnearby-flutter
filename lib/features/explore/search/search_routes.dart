import 'package:get/get.dart';

import '../../../design/design.dart';
import '../explore_route_names.dart';
import 'city_plans_screen.dart';
import 'explore_search_screen.dart';
import 'place_search_page.dart';
import 'search_results_screen.dart';

GetPage _page(String name, GetPageBuilder page) =>
    GetPage(name: name, page: page, customTransition: TemplateTransition(), transitionDuration: templateTransitionDuration);

/// S2, S3, S8 and S7; XA-INT adds them to `AppRoutes.routes` (traveller only, none offline or location exempt).
final List<GetPage> exploreSearchPages = [
  _page(ExploreRouteNames.search, () => const ExploreSearchScreen()),
  _page(ExploreRouteNames.place, () => const PlaceSearchPage()),
  _page(ExploreRouteNames.results, () => const SearchResultsScreen()),
  _page(ExploreRouteNames.cityPlans, () => const CityPlansScreen()),
];
