import 'package:flutter/material.dart';

import '../../explore/explore_nav.dart';
import '../../explore/models/explore_models.dart';

/// S10 advanced people filters (EXPLORE_ARCH 4.5). Every value is a Plus value: the app sends none of them while
/// `itemLimits.peopleSearch` is off. A default value is never sent (the server default is the same).
@immutable
class PeopleFilters {
  const PeopleFilters({this.sort = PeopleSort.active, this.active, this.gender, this.ageMin, this.ageMax});

  static const PeopleFilters none = PeopleFilters();

  /// Age slider bounds; the top stop reads "60+" and means no upper bound.
  static const int ageFloor = 18;
  static const int ageTop = 60;

  final PeopleSort sort;
  final PeopleActive? active;
  final PeopleGender? gender;
  final int? ageMin;
  final int? ageMax;

  bool get isEmpty => this == none;

  PeopleSort? get sortParam => sort == PeopleSort.active ? null : sort;

  PeopleFilters withSort(PeopleSort v) => PeopleFilters(sort: v, active: active, gender: gender, ageMin: ageMin, ageMax: ageMax);

  PeopleFilters withActive(PeopleActive? v) => PeopleFilters(sort: sort, active: v, gender: gender, ageMin: ageMin, ageMax: ageMax);

  PeopleFilters withGender(PeopleGender? v) => PeopleFilters(sort: sort, active: active, gender: v, ageMin: ageMin, ageMax: ageMax);

  /// Slider ends map to "no bound": [ageFloor] -> null minimum, [ageTop] -> null maximum.
  PeopleFilters withAges(int min, int max) {
    final lo = min.clamp(ageFloor, ageTop);
    final hi = max.clamp(lo, ageTop);
    return PeopleFilters(sort: sort, active: active, gender: gender, ageMin: lo <= ageFloor ? null : lo, ageMax: hi >= ageTop ? null : hi);
  }

  RangeValues get ageValues => RangeValues((ageMin ?? ageFloor).toDouble(), (ageMax ?? ageTop).toDouble());

  @override
  bool operator ==(Object other) =>
      other is PeopleFilters && other.sort == sort && other.active == active && other.gender == gender && other.ageMin == ageMin && other.ageMax == ageMax;

  @override
  int get hashCode => Object.hash(sort, active, gender, ageMin, ageMax);
}

/// What the Refine Search sheet hands back on Apply: place, dates (null = any time) and the advanced filters.
@immutable
class RefinePeopleResult {
  const RefinePeopleResult({required this.city, this.range, this.filters = PeopleFilters.none});

  final ExploreCityArg city;
  final DateTimeRange? range;
  final PeopleFilters filters;
}
