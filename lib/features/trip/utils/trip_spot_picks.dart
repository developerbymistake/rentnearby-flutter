import '../models/trip_spot_model.dart';

class TripSpotPicks {
  static const int mustSeeMax = 8;

  static int _rank(TripSpotModel s) => s.rank <= 0 ? 1 << 30 : s.rank;

  static List<TripSpotModel> byRank(Iterable<TripSpotModel> spots) {
    final list = spots.toList();
    final order = {for (var i = 0; i < list.length; i++) list[i].id: i};
    list.sort((a, b) {
      final c = _rank(a).compareTo(_rank(b));
      return c != 0 ? c : order[a.id]!.compareTo(order[b.id]!);
    });
    return list;
  }

  static List<TripSpotModel> mustSee(List<TripSpotModel> items) {
    if (!items.any((s) => s.isFeatured)) return const [];
    final featured = byRank(items.where((s) => s.isFeatured));
    final rest = byRank(items.where((s) => !s.isFeatured));
    return [...featured, ...rest].take(mustSeeMax).toList();
  }
}
