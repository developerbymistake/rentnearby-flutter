import 'package:bakhli/features/trip/utils/trip_stay_rank.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _stay(String id, double lat, double lng, {int rank = 0, bool? fits}) =>
    {'id': id, 'latitude': lat, 'longitude': lng, 'priorityRank': rank, 'fits': ?fits};

void main() {
  const centre = (lat: 29.3919, lng: 79.4542);
  const lake = (lat: 29.3925, lng: 79.4530);
  const snowView = (lat: 29.3986, lng: 79.4620);

  test('CASE A: one anchor (the centre): nearer first', () {
    final ranked = TripStayRank.rank([_stay('far', 29.42, 79.49), _stay('near', 29.392, 79.455)], TripStayAnchor([centre]));
    expect(ranked.map((f) => f.id), ['near', 'far']);
  });

  test('CASE B: the average km to all places decides, and the card shows that average (07 D12)', () {
    final anchor = TripStayAnchor([lake, snowView]);
    final between = _stay('between', 29.3955, 79.4575);
    final byLake = _stay('byLake', 29.3926, 79.4531);
    final ranked = TripStayRank.rank([byLake, between], anchor);
    expect(ranked.first.id, 'between');
    final m = anchor.measure((lat: 29.3955, lng: 79.4575));
    expect(ranked.first.avgKm, closeTo(m.avg, 1e-9));
    expect(ranked.first.nearestKm, ranked.first.avgKm, reason: 'TripStayRow reads nearestKm as the shown distance');
  });

  test('fits the party, then paid rank, then distance, then id', () {
    final anchor = TripStayAnchor([centre]);
    final ranked = TripStayRank.rank([
      _stay('noFit', 29.3919, 79.4542, fits: false),
      _stay('paidFar', 29.40, 79.46, rank: 5, fits: true),
      _stay('b', 29.3920, 79.4543, fits: true),
      _stay('a', 29.3920, 79.4543, fits: true),
    ], anchor);
    expect(ranked.map((f) => f.id), ['paidFar', 'a', 'b', 'noFit']);
  });

  test('a stay more than 50 km from every place is cut; duplicates keep the first', () {
    final ranked = TripStayRank.rank([_stay('x', 29.39, 79.45), _stay('x', 29.0, 79.0), _stay('delhi', 28.61, 77.21)], TripStayAnchor([centre]));
    expect(ranked.map((f) => f.id), ['x']);
  });

  test('the isolate runs only above 20,000 stay x place pairs; the async rank equals the sync one', () async {
    expect(TripStayRank.needsIsolate(5000, 4), isFalse);
    expect(TripStayRank.needsIsolate(5000, 5), isTrue);
    final rows = [for (var i = 0; i < 50; i++) _stay('s$i', 29.39 + i / 1000, 79.45)];
    final anchor = TripStayAnchor([lake, snowView]);
    final a = await TripStayRank.rankAsync(rows, anchor);
    expect(a.map((f) => f.id), TripStayRank.rank(rows, anchor).map((f) => f.id));
  });

  test('anchor drops invalid points (0,0)', () {
    expect(TripStayAnchor([(lat: 0.0, lng: 0.0), lake]).points.length, 1);
  });
}
