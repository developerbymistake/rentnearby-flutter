import 'package:get/get.dart';

import '../buddy/shared/buddy_json.dart';
import 'explore_route_names.dart';

/// A city picked on the search page or a destination tile (route arguments of results and city plans).
class ExploreCityArg {
  const ExploreCityArg({required this.cityKey, required this.name});

  final int cityKey;
  final String name;
}

/// The ONE way into the Explore, search and people pages; pushed on the global navigator so the dock is hidden.
/// A person card opens `SocialNav.openTraveller`, a plan card `OutingNav.openPage`.
/// Untyped on purpose: GetX builds named routes as `GetPageRoute<dynamic>`, so a typed push throws; callers type-check the result.
abstract final class ExploreNav {
  static Future<Object?>? openSearch() => Get.toNamed<dynamic>(ExploreRouteNames.search);

  /// Pops with the picked catalog city (`TripCityModel`) or null.
  static Future<Object?>? openPlace() => Get.toNamed<dynamic>(ExploreRouteNames.place);

  static Future<Object?>? openResults({required int cityKey, required String cityName, DateTime? from, DateTime? to}) => Get.toNamed<dynamic>(
        ExploreRouteNames.results,
        arguments: {ExploreRouteArgs.cityKey: cityKey, ExploreRouteArgs.cityName: cityName, ExploreRouteArgs.from: ?from, ExploreRouteArgs.to: ?to},
      );

  static Future<Object?>? openCityPlans({required int cityKey, required String cityName}) => Get.toNamed<dynamic>(
        ExploreRouteNames.cityPlans,
        arguments: {ExploreRouteArgs.cityKey: cityKey, ExploreRouteArgs.cityName: cityName},
        preventDuplicates: false,
      );

  static Future<Object?>? openPlans(ExplorePlansMode mode) => Get.toNamed<dynamic>(ExploreRouteNames.plans, arguments: {ExploreRouteArgs.mode: mode.wire});

  static Future<Object?>? openDestinations() => Get.toNamed<dynamic>(ExploreRouteNames.destinations);

  /// [cityKey] = the teleport city of the Happening tab; null = the viewer's own district.
  static Future<Object?>? openPeopleNear({int? cityKey}) => Get.toNamed<dynamic>(ExploreRouteNames.peopleNear, arguments: {ExploreRouteArgs.cityKey: ?cityKey});

  static Map<String, dynamic> args([Object? raw]) {
    final a = raw ?? Get.arguments;
    return a is Map ? Map<String, dynamic>.from(a) : const {};
  }

  static ExplorePlansMode modeOf([Object? raw]) => ExplorePlansMode.parse(args(raw)[ExploreRouteArgs.mode]);

  static int? cityKeyOf([Object? raw]) {
    final k = BuddyJson.intOrNull(args(raw)[ExploreRouteArgs.cityKey]);
    return k == null || k <= 0 ? null : k;
  }

  /// Null when the arguments carry no valid city (a stale push): the page then pops.
  static ExploreCityArg? cityOf([Object? raw]) {
    final key = cityKeyOf(raw);
    final name = BuddyJson.str(args(raw)[ExploreRouteArgs.cityName]).trim();
    return key == null || name.isEmpty ? null : ExploreCityArg(cityKey: key, name: name);
  }

  static DateTime? fromOf([Object? raw]) => _date(args(raw)[ExploreRouteArgs.from]);

  static DateTime? toOf([Object? raw]) => _date(args(raw)[ExploreRouteArgs.to]);

  static DateTime? _date(Object? v) => v is DateTime ? DateTime(v.year, v.month, v.day) : BuddyJson.date(v);
}
