import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../design/design.dart';
import 'edit/outing_edit_screen.dart';
import 'feed/outing_feed_screen.dart';
import 'hub/outing_hub_page.dart';
import 'list/my_outings_screen.dart';
import 'outing_nav.dart';
import 'outing_route_names.dart';
import 'page/outing_page_screen.dart';
import 'page/states/outing_page_states.dart';
import 'places/outing_days_board.dart';
import 'places/outing_places_screen.dart';
import 'models/outing_models.dart';

/// Routes of lane APP-2 (page, My Trips, places, days, edit, feed); APP-7 adds them to `AppRoutes.routes`.
/// A route opened without a trip id shows the one neutral "not available" page (X1).
GetPage _page(String name, GetPageBuilder page) =>
    GetPage(name: name, page: page, customTransition: TemplateTransition(), transitionDuration: templateTransitionDuration);

Widget _withTrip(Widget Function(String tripId) build) {
  final id = OutingNav.tripIdOf();
  if (id != null) return build(id);
  return _NoTrip();
}

class _NoTrip extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: DesignColors.brandTint,
        body: SafeArea(child: OutingNotAvailable(kind: OutingKind.plan, removed: false, onBack: () => Navigator.of(context).maybePop())),
      );
}

final List<GetPage> outingPagePages = [
  _page(OutingRouteNames.page, () => _withTrip((id) => OutingPageScreen(tripId: id, openRequests: OutingRouteArgs.opensRequests(OutingNav.args())))),
  _page(OutingRouteNames.myOutings, () => const MyOutingsScreen()),
  _page(OutingRouteNames.places, () => _withTrip((id) => OutingPlacesScreen(tripId: id, day: int.tryParse('${OutingNav.args()['day'] ?? ''}')))),
  _page(OutingRouteNames.days, () => _withTrip((id) => OutingDaysBoard(tripId: id))),
  _page(OutingRouteNames.edit, () => _withTrip((id) => OutingEditScreen(tripId: id))),
  _page(OutingRouteNames.feed, () => const OutingFeedScreen()),
  _page(OutingRouteNames.plansHub, () => const OutingHubPage(kind: OutingKind.plan)),
  _page(OutingRouteNames.eventsHub, () => const OutingHubPage(kind: OutingKind.event)),
  _page(OutingRouteNames.ridesHub, () => const OutingHubPage(kind: OutingKind.ride)),
];
