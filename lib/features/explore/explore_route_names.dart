// Frozen route names of Explore, search and people (EXPLORE_ARCH 9.3); each owner lane registers its GetPage, XA-INT adds the lists.
abstract final class ExploreRouteNames {
  static const String search = '/explore-search';
  static const String place = '/explore-place';
  static const String results = '/explore-results';
  static const String cityPlans = '/city-plans';
  static const String plans = '/explore-plans';
  static const String destinations = '/explore-destinations';
  static const String peopleNear = '/people-near';

  static const List<String> all = [search, place, results, cityPlans, plans, destinations, peopleNear];

  /// Seeker-only pages (`AppRoutes.travellerOnly`); none is an offline route (location exemptions are in `GlobalLocationGates`).
  static const Set<String> travellerOnly = {search, place, results, cityPlans, plans, destinations, peopleNear};
}

/// Argument keys of the routes above (a `Map<String, dynamic>` in `Get.arguments`, memory only).
abstract final class ExploreRouteArgs {
  static const String mode = 'mode';
  static const String cityKey = 'cityKey';
  static const String cityName = 'cityName';
  static const String from = 'from';
  static const String to = 'to';
}

enum ExplorePlansMode {
  trending('trending'),
  upcoming('upcoming');

  const ExplorePlansMode(this.wire);

  final String wire;

  static ExplorePlansMode parse(Object? raw) => ExplorePlansMode.values.firstWhere((m) => m.wire == raw || m == raw, orElse: () => ExplorePlansMode.upcoming);
}
