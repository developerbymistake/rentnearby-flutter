import 'city_search_rank.dart';
import 'search_fold.dart';

// Photon order stays primary; name tier, preferred state and distance band group rows, place type only orders equal names.
class PlaceSearchRank {
  PlaceSearchRank._();

  static int typeRank(String? osmValue) => switch (osmValue) {
        'city' => 0,
        'town' => 1,
        'suburb' => 2,
        'village' => 3,
        _ => 4,
      };

  static const distanceBandsKm = [25.0, 100.0, 300.0];

  static int distanceBand(double? km) {
    if (km == null) return 0;
    for (var i = 0; i < distanceBandsKm.length; i++) {
      if (km <= distanceBandsKm[i]) return i;
    }
    return distanceBandsKm.length;
  }

  static int nameTier(String foldedName, String foldedQuery) {
    final t = CitySearchRank.tier(foldedName, foldedQuery);
    return t == CitySearchRank.none || t > CitySearchRank.wordPrefix ? CitySearchRank.contains : t;
  }

  static List<T> rank<T>(
    List<T> results,
    String query, {
    required String Function(T) name,
    required String? Function(T) state,
    required String? Function(T) type,
    String? preferState,
    double Function(T)? distanceKm,
  }) {
    final q = SearchFold.fold(query);
    final prefer = preferState?.trim().toLowerCase();
    final rows = <(int, int, int, String, int, int, T)>[];
    for (var i = 0; i < results.length; i++) {
      final r = results[i];
      final s = state(r)?.trim().toLowerCase();
      final stateRank = prefer == null || prefer.isEmpty || s == prefer ? 0 : 1;
      final folded = SearchFold.fold(name(r));
      final band = distanceKm == null ? 0 : distanceBand(distanceKm(r));
      rows.add((q.isEmpty ? 0 : nameTier(folded, q), stateRank, band, folded, typeRank(type(r)), i, r));
    }
    String key((int, int, int, String, int, int, T) row) => '${row.$1}|${row.$2}|${row.$3}|${row.$4}';
    final groupStart = <String, int>{};
    for (final row in rows) {
      groupStart.putIfAbsent(key(row), () => row.$6);
    }
    rows.sort((a, b) {
      var c = a.$1.compareTo(b.$1);
      if (c == 0) c = a.$2.compareTo(b.$2);
      if (c == 0) c = a.$3.compareTo(b.$3);
      if (c == 0) c = groupStart[key(a)]!.compareTo(groupStart[key(b)]!);
      if (c == 0) c = a.$5.compareTo(b.$5);
      return c != 0 ? c : a.$6.compareTo(b.$6);
    });
    return [for (final row in rows) row.$7];
  }
}
