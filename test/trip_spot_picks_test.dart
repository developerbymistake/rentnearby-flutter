import 'package:bakhli/features/trip/models/trip_spot_model.dart';
import 'package:bakhli/features/trip/utils/trip_spot_picks.dart';
import 'package:flutter_test/flutter_test.dart';

TripSpotModel _s(String id, String cat, int rank, {bool featured = false}) =>
    TripSpotModel(
      id: id,
      source: 's',
      name: id,
      latitude: 29.0,
      longitude: 79.0,
      category: cat,
      visitMinutes: 60,
      rank: rank,
      isFeatured: featured,
    );

void main() {
  group('mustSee', () {
    test('hidden without a featured spot', () {
      expect(TripSpotPicks.mustSee([_s('a', 'lake', 1), _s('b', 'lake', 2)]), isEmpty);
    });

    test('featured first then rank, capped at 8', () {
      final items = [
        for (var i = 1; i <= 12; i++) _s('s$i', 'lake', i, featured: i == 10 || i == 11),
      ];
      final out = TripSpotPicks.mustSee(items).map((e) => e.id).toList();
      expect(out.take(2), ['s10', 's11']);
      expect(out.length, 8);
      expect(out[2], 's1');
    });
  });
}
