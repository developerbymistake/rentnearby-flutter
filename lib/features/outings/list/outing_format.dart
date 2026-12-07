import '../../trip/utils/trip_clock.dart';
import '../models/outing_models.dart';
import '../outing_strings.dart';

/// Text of a plan or event as the mock prints it ("Dec 6 – Dec 8", "Dec 7 · 6:00 PM", "Within 2 months").
abstract final class OutingFormat {
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  static DateTime Function() today = TripClock.today;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static String day(DateTime d) => '${_months[d.month - 1]} ${d.day}';

  static String weekday(DateTime d) => _weekdays[d.weekday - 1];

  static String dayLong(DateTime d) => '${d.day} ${_months[d.month - 1]}';

  static String time(DateTime t) {
    final l = t.toLocal();
    final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
    return '$h:${l.minute.toString().padLeft(2, '0')} ${l.hour < 12 ? 'AM' : 'PM'}';
  }

  static String range(DateTime a, DateTime b) => _sameDay(a, b) ? day(a) : '${day(a)} – ${day(b)}';

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  static DateTime _date(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Facts row and card "when": range, rough window or event date and time.
  static String when(OutingWhen w) => switch (w) {
        OutingExact(:final start, :final end) => range(start, end),
        OutingRough(:final months) => OutingStrings.withinMonths(months),
        OutingAt(:final eventAt) => '${day(eventAt.toLocal())} · ${time(eventAt)}',
      };

  /// Ride facts row: "Sat, Dec 12 · 6:00 AM" (mock 10.png); every other kind as [when].
  static String factWhen(Outing o) => switch (o.when) {
        OutingAt(:final eventAt) when o.isRide => '${weekday(eventAt.toLocal())}, ${when(o.when)}',
        _ => when(o.when),
      };

  static DateTime? startOf(OutingWhen w) => switch (w) {
        OutingExact(:final start) => start,
        OutingAt(:final eventAt) => eventAt.toLocal(),
        OutingRough() => null,
      };

  static DateTime? endOf(OutingWhen w) => switch (w) {
        OutingExact(:final end) => end,
        OutingAt(:final eventAt) => eventAt.toLocal(),
        OutingRough() => null,
      };

  /// Days from today to the start; null when there is no date or it already started.
  static int? daysTo(OutingWhen w) {
    final s = startOf(w);
    if (s == null) return null;
    final n = _date(s).difference(_date(today())).inDays;
    return n > 0 ? n : null;
  }

  /// Card sub-line: "In 4 days · Dec 6 – Dec 8", "Dec 7 · 6:00 PM · Tallital", "Within 2 months · Private".
  static String cardLine(Outing o) {
    if (o.isCompleted) return '${OutingStrings.tagEnded} · ${_endedRange(o.when)}';
    final w = o.when;
    switch (w) {
      case OutingRough():
        return '${when(w)} · ${OutingStrings.visibilityTag(o.visibility)}';
      case OutingAt():
        final place = (o.placeName ?? '').trim();
        return place.isEmpty ? when(w) : '${when(w)} · $place';
      case OutingExact():
        final n = daysTo(w);
        return n == null ? when(w) : '${OutingStrings.inDays(n)} · ${when(w)}';
    }
  }

  static String _endedRange(OutingWhen w) => switch (w) {
        OutingExact(:final start, :final end) => range(start, end),
        OutingAt(:final eventAt) => day(eventAt.toLocal()),
        OutingRough(:final windowUntil) => windowUntil == null ? '' : day(windowUntil),
      };

  /// "3 going · 4 seats left" (the owner is counted; seatsLeft is the server number).
  static String goingLine(Outing o) => OutingStrings.goingLeft(o.kind, o.goingCount, o.seatsLeft < 0 ? 0 : o.seatsLeft);

  /// End date for the X5 note ("ended on 8 Dec").
  static String endedOn(OutingWhen w) {
    final e = endOf(w);
    return e == null ? '' : dayLong(e);
  }
}
