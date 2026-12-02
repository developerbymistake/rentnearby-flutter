import 'package:get/get.dart';

import '../../design/design.dart';
import '../explore/explore_nav.dart';
import '../explore/explore_route_names.dart';
import 'near/people_near_screen.dart';

/// Routes of lane XA-PEOPLE; XA-INT adds them to `AppRoutes.routes` (traveller-only, see `ExploreRouteNames.travellerOnly`).
GetPage _page(String name, GetPageBuilder page) =>
    GetPage(name: name, page: page, customTransition: TemplateTransition(), transitionDuration: templateTransitionDuration);

final List<GetPage> peoplePages = [
  _page(ExploreRouteNames.peopleNear, () => PeopleNearScreen(cityKey: ExploreNav.cityKeyOf())),
];
