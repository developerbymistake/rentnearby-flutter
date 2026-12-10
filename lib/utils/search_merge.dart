import 'city_search_rank.dart';
import 'search_fold.dart';

/// One result list for the city + place searches: exact, starts with, word starts with, contains, then district-only
/// matches. Inside one tier the cities come first; both keep the order they came in.
List<Object> mergeSearch<C extends Object, P extends Object>(
  String query, {
  required Iterable<C> cities,
  required String Function(C) cityName,
  required String Function(C) cityDistrict,
  required Iterable<P> places,
  required String Function(P) placeName,
}) {
  final q = SearchFold.fold(query);
  final tiers = List.generate(CitySearchRank.district + 1, (_) => <Object>[]);
  void add(Object item, int tier) => tiers[tier == CitySearchRank.none ? CitySearchRank.district : tier].add(item);
  for (final c in cities) {
    add(c, CitySearchRank.tier(SearchFold.fold(cityName(c)), q, SearchFold.fold(cityDistrict(c))));
  }
  for (final p in places) {
    add(p, CitySearchRank.tier(SearchFold.fold(placeName(p)), q));
  }
  return [for (final t in tiers) ...t];
}
