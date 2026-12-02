import 'package:flutter/foundation.dart';

import 'trip_geo.dart';

class TripStayQuoteLine {
  final String roomName;
  final int units;
  final int guests;
  final int? pricePerNight;

  const TripStayQuoteLine({required this.roomName, required this.units, required this.guests, this.pricePerNight});

  factory TripStayQuoteLine.fromJson(Map<String, dynamic> json) => TripStayQuoteLine(
        roomName: json['roomName'] as String? ?? '',
        units: (json['units'] as num?)?.toInt() ?? 0,
        guests: (json['guests'] as num?)?.toInt() ?? 0,
        pricePerNight: (json['pricePerNight'] as num?)?.toInt(),
      );
}

/// What a stay is measured against: CASE A the city centre (one point), CASE B every place of the plan (07 D12).
class TripStayAnchor {
  final List<TripPoint> points;

  TripStayAnchor(Iterable<TripPoint> points) : points = List.unmodifiable(points.where(TripGeo.valid));

  bool get isEmpty => points.isEmpty;

  /// Average km from [p] to all anchor points, and the nearest one (for the 50 km early cut).
  ({double avg, double nearest}) measure(TripPoint p) {
    if (points.isEmpty) return (avg: double.infinity, nearest: double.infinity);
    var sum = 0.0;
    var near = double.infinity;
    for (final a in points) {
      final d = TripGeo.km(p, a);
      sum += d;
      if (d < near) near = d;
    }
    return (avg: sum / points.length, nearest: near);
  }
}

class TripStayFit {
  final String id;
  final int priorityRank;
  final bool? fits;
  final int? quotePerNight;
  final int? quoteTotal;
  final List<TripStayQuoteLine> quoteLines;

  /// The distance the card shows ("About N km away"): the average km to the anchor points.
  final double nearestKm;

  const TripStayFit({
    required this.id,
    this.priorityRank = 0,
    this.fits,
    this.quotePerNight,
    this.quoteTotal,
    this.quoteLines = const [],
    required this.nearestKm,
  });

  double get avgKm => nearestKm;
}

// Stay ranking on dates (07 D12): fits the party, then paid rank, then the average km to the anchor, then id.
class TripStayRank {
  /// Above this many stay x point pairs the ranking runs off the UI thread.
  static const int isolatePairs = 20000;

  /// A stay farther than this from every anchor point is left out (R5).
  static const double cutKm = 50;

  static TripStayFit? evaluate(Map<String, dynamic> json, TripStayAnchor anchor) {
    final id = json['id'];
    final lat = (json['latitude'] as num?)?.toDouble();
    final lng = (json['longitude'] as num?)?.toDouble();
    if (id is! String || lat == null || lng == null) return null;
    final at = (lat: lat, lng: lng);
    final m = TripGeo.valid(at) ? anchor.measure(at) : (avg: double.infinity, nearest: double.infinity);
    final lines = json['quoteLines'];
    return TripStayFit(
      id: id,
      priorityRank: (json['priorityRank'] as num?)?.toInt() ?? 0,
      fits: json['fits'] is bool ? json['fits'] as bool : null,
      quotePerNight: (json['quotePerNight'] as num?)?.toInt(),
      quoteTotal: (json['quoteTotal'] as num?)?.toInt(),
      quoteLines: lines is List ? [for (final l in lines.whereType<Map<String, dynamic>>()) TripStayQuoteLine.fromJson(l)] : const [],
      nearestKm: m.avg,
    );
  }

  static int _fitOrder(bool? f) => f == true ? 0 : (f == null ? 1 : 2);

  static int compare(TripStayFit a, TripStayFit b) {
    var c = _fitOrder(a.fits).compareTo(_fitOrder(b.fits));
    if (c != 0) return c;
    c = b.priorityRank.compareTo(a.priorityRank);
    if (c != 0) return c;
    c = a.avgKm.compareTo(b.avgKm);
    return c != 0 ? c : a.id.compareTo(b.id);
  }

  /// Deduped by id (first wins); with an anchor, stays farther than [cutKm] from every point are cut; ranked by [compare].
  static List<TripStayFit> rank(Iterable<Map<String, dynamic>> rows, TripStayAnchor anchor) {
    final seen = <String>{};
    final out = <TripStayFit>[];
    for (final r in rows) {
      final f = evaluate(r, anchor);
      if (f == null || !seen.add(f.id)) continue;
      if (!anchor.isEmpty && _beyondCut(r, anchor)) continue;
      out.add(f);
    }
    out.sort(compare);
    return out;
  }

  static bool _beyondCut(Map<String, dynamic> r, TripStayAnchor anchor) {
    final lat = (r['latitude'] as num?)?.toDouble();
    final lng = (r['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) return true;
    final p = (lat: lat, lng: lng);
    return TripGeo.valid(p) && anchor.measure(p).nearest > cutKm;
  }

  static bool needsIsolate(int stays, int points) => stays * (points < 1 ? 1 : points) > isolatePairs;

  /// Same as [rank]; runs in an isolate when the list is large (5,000 stays x 60 places on a low-end phone).
  static Future<List<TripStayFit>> rankAsync(List<Map<String, dynamic>> rows, TripStayAnchor anchor) {
    if (!needsIsolate(rows.length, anchor.points.length)) return SynchronousFuture(rank(rows, anchor));
    final pts = [for (final p in anchor.points) [p.lat, p.lng]];
    return compute(_rankInIsolate, (rows: rows, points: pts));
  }

  static int? priceOf(TripStayFit? f, int? listed) => f?.quotePerNight ?? listed;
}

List<TripStayFit> _rankInIsolate(({List<Map<String, dynamic>> rows, List<List<double>> points}) a) =>
    TripStayRank.rank(a.rows, TripStayAnchor([for (final p in a.points) (lat: p[0], lng: p[1])]));
