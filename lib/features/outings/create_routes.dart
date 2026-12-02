import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../navigation/traveller_gate.dart';
import '../buddy/shared/buddy_json.dart';
import 'create/outing_create_screen.dart';
import 'create/steps/when_step.dart';
import 'outing_nav.dart';
import 'outing_route_names.dart';

/// GetPages of the create flow (APP-7 adds [pages] to `AppRoutes.routes`). Both are traveller-only.
abstract final class CreateRoutes {
  static const String startArg = 'start';
  static const String endArg = 'end';

  static final List<GetPage<dynamic>> pages = [
    GetPage<dynamic>(
      name: OutingRouteNames.create,
      page: OutingCreateScreen.fromRoute,
      transition: Transition.rightToLeft,
      middlewares: [TravellerOnlyMiddleware()],
    ),
    GetPage<DateTimeRange>(
      name: OutingRouteNames.calendar,
      page: _calendar,
      fullscreenDialog: true,
      middlewares: [TravellerOnlyMiddleware()],
    ),
  ];

  static Widget _calendar() {
    final a = OutingNav.args();
    return WhenStep.calendarPage(start: BuddyJson.date(a[startArg]), end: BuddyJson.date(a[endArg]), now: DateTime.now());
  }
}
