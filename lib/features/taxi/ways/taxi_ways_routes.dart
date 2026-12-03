import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import '../../../config/app_routes.dart';
import '../../../design/design.dart';
import 'journey_plan_screen.dart';
import 'journey_road_screen.dart';
import 'taxi_ways_feed_screen.dart';

GetPage _page(String name, Widget Function() page) => GetPage(
      name: name,
      page: page,
      customTransition: TemplateTransition(),
      transitionDuration: templateTransitionDuration,
    );

final List<GetPage> taxiWaysPages = [
  _page(AppRoutes.taxiWays, () => const TaxiWaysFeedScreen()),
  _page(AppRoutes.journeyPlan, () => const JourneyPlanScreen()),
  _page(AppRoutes.journeyRoad, () => const JourneyRoadScreen()),
];
