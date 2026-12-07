import '../../models/outing_models.dart';
import '../outing_draft.dart';

class SimilarQuery {
  const SimilarQuery({required this.kind, required this.cityKey, required this.cityName, required this.from, required this.to});

  final OutingKind kind;
  final int cityKey;
  final String cityName;
  final DateTime from;
  final DateTime to;

  String get key => '${kind.wire}:$cityKey:${_day(from)}:${_day(to)}';

  static String _day(DateTime d) => '${d.year}-${d.month}-${d.day}';
}

abstract final class SimilarRules {
  static const int limit = 20;

  /// Plan exact = its range; plan rough = today to today + N months; event and ride = its day. Null while the step is not filled.
  static SimilarQuery? queryOf(OutingDraft d, DateTime nowLocal) {
    final city = d.city;
    if (city == null || city.key <= 0) return null;
    final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    DateTime? from;
    DateTime? to;
    if (d.kind.isTimed) {
      final day = d.eventDate;
      if (day != null) from = to = DateTime(day.year, day.month, day.day);
    } else if (d.dateMode == OutingDateMode.exact) {
      final s = d.start;
      final e = d.end;
      if (s != null && e != null) {
        from = DateTime(s.year, s.month, s.day);
        to = DateTime(e.year, e.month, e.day);
      }
    } else {
      from = today;
      to = DateTime(today.year, today.month + d.months, today.day);
    }
    if (from == null || to == null || to.isBefore(from)) return null;
    if (from.isBefore(today)) from = today;
    if (to.isBefore(from)) return null;
    return SimilarQuery(kind: d.kind, cityKey: city.key, cityName: city.name, from: from, to: to);
  }

  static List<Outing> joinable(Iterable<Outing> items, OutingKind kind) {
    final seen = <String>{};
    return [
      for (final o in items)
        if (o.kind == kind &&
            o.myState == OutingMyState.none &&
            (o.visibility == OutingVisibility.public || o.visibility == OutingVisibility.friends) &&
            o.seatsLeft > 0 &&
            !o.isLocked &&
            !o.isReadOnly &&
            !o.isCompleted &&
            o.tripId.isNotEmpty &&
            seen.add(o.tripId))
          o,
    ];
  }
}
