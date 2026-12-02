import '../create/plan_quick_picks.dart';
import '../outing_strings.dart';

/// Quick picks of the dates field (frames 3, 14f, 14k): the coming weekend (Sat to Sun) and next week (Mon to Fri,
/// 4 nights, inside the 5-night rule). Pure date maths on the IST day the caller passes.
abstract final class TravelQuickPicks {
  static const String weekendId = 'weekend';
  static const String nextWeekId = 'next_week';

  static DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

  static ({DateTime start, DateTime end}) weekend(DateTime today) {
    final r = PlanQuickPicks.thisWeekend(today);
    return (start: r.start, end: r.end);
  }

  static ({DateTime start, DateTime end}) nextWeek(DateTime today) {
    final r = PlanQuickPicks.nextWeek(today);
    return (start: r.start, end: r.end);
  }

  static ({DateTime start, DateTime end})? of(String id, DateTime today) => switch (id) {
        weekendId => weekend(today),
        nextWeekId => nextWeek(today),
        _ => null,
      };

  static String label(String id) => id == weekendId ? OutingStrings.thisWeekend : OutingStrings.nextWeek;

  static const List<String> ids = [weekendId, nextWeekId];

  /// The id whose range equals [start]-[end], so the chip shows selected.
  static String? matching(DateTime? start, DateTime? end, DateTime today) {
    if (start == null || end == null) return null;
    for (final id in ids) {
      final r = of(id, today)!;
      if (_d(start) == r.start && _d(end) == r.end) return id;
    }
    return null;
  }
}
