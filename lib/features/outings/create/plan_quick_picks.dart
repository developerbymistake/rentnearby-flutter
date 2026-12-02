import 'package:flutter/material.dart' show DateTimeRange;

/// Quick picks of frame 3 (exact dates): This weekend and Next week, both inside the 5-night cap.
abstract final class PlanQuickPicks {
  static const String weekendId = 'weekend';
  static const String nextWeekId = 'nextWeek';

  static DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

  /// The coming Saturday to Sunday (one night); on a Sunday the next weekend, so a stay never gets 0 nights.
  /// The one rule of frames 3, 14f and 14k (`TravelQuickPicks` reads it).
  static DateTimeRange thisWeekend(DateTime now) {
    final today = _d(now);
    final wd = today.weekday;
    final sat = today.add(Duration(days: wd == DateTime.sunday ? 6 : DateTime.saturday - wd));
    return DateTimeRange(start: sat, end: sat.add(const Duration(days: 1)));
  }

  /// Monday to Friday of the next week (4 nights).
  static DateTimeRange nextWeek(DateTime now) {
    final today = _d(now);
    final mon = today.add(Duration(days: 8 - today.weekday));
    return DateTimeRange(start: mon, end: mon.add(const Duration(days: 4)));
  }

  static DateTimeRange of(String id, DateTime now) => id == weekendId ? thisWeekend(now) : nextWeek(now);

  /// Which pick (if any) the current range equals, so the chip shows selected.
  static String? matching(DateTime? start, DateTime? end, DateTime now) {
    if (start == null || end == null) return null;
    for (final id in const [weekendId, nextWeekId]) {
      final r = of(id, now);
      if (_d(start) == r.start && _d(end) == r.end) return id;
    }
    return null;
  }
}
