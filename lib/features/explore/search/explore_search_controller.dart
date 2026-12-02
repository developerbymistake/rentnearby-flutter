import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../trip/models/trip_city_model.dart';
import '../explore_nav.dart';

enum SearchTab { plans, people }

/// Join rule of the Plans filter (S11): Everyone = no `who`, Men only = `M`, Women only = `F` (the feed wire).
enum PlanWho {
  everyone(null),
  men('M'),
  women('F');

  const PlanWho(this.wire);

  final String? wire;

  static PlanWho of(String? wire) => PlanWho.values.firstWhere((w) => w.wire == wire, orElse: () => PlanWho.everyone);
}

/// Place, dates, tab and join rule of one search (S2, S8). Any time = no dates; the Plans and People tabs share the place and
/// the dates. Plain state: the screen that creates it owns it (no Get registry).
class ExploreSearchController extends GetxController {
  ExploreSearchController({ExploreCityArg? city, DateTimeRange? range, SearchTab tab = SearchTab.plans}) {
    this.city.value = city;
    this.range.value = range;
    this.tab.value = tab;
  }

  final city = Rxn<ExploreCityArg>();
  final range = Rxn<DateTimeRange>();
  final tab = SearchTab.plans.obs;
  final who = PlanWho.everyone.obs;

  bool get hasPlace => city.value != null;

  DateTime? get from => range.value?.start;

  DateTime? get to => range.value?.end;

  void pickCity(TripCityModel c) => city.value = ExploreCityArg(cityKey: c.cityKey, name: c.name);

  void setRange(DateTimeRange? r) => range.value = r == null ? null : DateTimeRange(start: _day(r.start), end: _day(r.end));

  void clearDates() => range.value = null;

  void setTab(SearchTab t) => tab.value = t;

  /// One apply of a Refine sheet: a change of place or dates reaches both tabs.
  void apply({required ExploreCityArg city, DateTimeRange? range, PlanWho? who}) {
    this.city.value = city;
    setRange(range);
    if (who != null) this.who.value = who;
  }

  /// S6: false (no navigation) while no place is picked; else opens the results with the dates or none.
  bool submit() {
    final c = city.value;
    if (c == null) return false;
    ExploreNav.openResults(cityKey: c.cityKey, cityName: c.name, from: from, to: to);
    return true;
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
}
