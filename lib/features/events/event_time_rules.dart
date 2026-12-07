import '../outings/outing_rules.dart';

/// Date and time rules of E4 on the IST clock (the server clock of record): 15 minutes lead, 180 days ahead, today off
/// after 21:45; a new day keeps the chosen time when it is still valid, else 18:00, else the next full hour + 1.
abstract final class EventTimeRules {
  static const Duration ist = Duration(hours: 5, minutes: 30);
  static const int todayCutoffMinutes = 21 * 60 + 45;
  static const int defaultMinutes = 18 * 60;

  /// IST wall clock of [now], as a plain DateTime whose fields are the IST fields.
  static DateTime wall(DateTime now) {
    final u = now.toUtc().add(ist);
    return DateTime(u.year, u.month, u.day, u.hour, u.minute);
  }

  static DateTime todayOf(DateTime now) {
    final w = wall(now);
    return DateTime(w.year, w.month, w.day);
  }

  static int _minutesOf(DateTime w) => w.hour * 60 + w.minute;

  static bool todayOpen(DateTime now) => _minutesOf(wall(now)) < todayCutoffMinutes;

  static DateTime firstDay(DateTime now) {
    final t = todayOf(now);
    return todayOpen(now) ? t : t.add(const Duration(days: 1));
  }

  static DateTime lastDay(DateTime now) => todayOf(now).add(const Duration(days: OutingRules.eventAheadDays));

  /// The instant of an IST date and minutes of the day.
  static DateTime eventAt(DateTime day, int minutes) =>
      DateTime.utc(day.year, day.month, day.day).add(Duration(minutes: minutes)).subtract(ist);

  static bool isValid(DateTime day, int minutes, DateTime now) => OutingRules.isValidEventAt(eventAt(day, minutes), now.toUtc());

  /// A time for [day]: the chosen one when valid, else 18:00, else the next full hour + 1 (null when the day has none).
  static int? timeFor(DateTime day, DateTime now, {int? chosen}) {
    if (chosen != null && isValid(day, chosen, now)) return chosen;
    if (isValid(day, defaultMinutes, now)) return defaultMinutes;
    final w = wall(now);
    final next = (w.hour + 2) * 60;
    if (next < 24 * 60 && isValid(day, next, now)) return next;
    return null;
  }

  static bool dayAllowed(DateTime day, DateTime now) {
    final d = DateTime(day.year, day.month, day.day);
    return !d.isBefore(firstDay(now)) && !d.isAfter(lastDay(now));
  }
}
