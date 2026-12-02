import '../models/trip_enquiry_model.dart';
import '../trip_constants.dart';
import '../trip_strings.dart';
import '../trip_strings_algo_aa.dart';
import '../widgets/trip_status.dart';
import 'trip_clock.dart';

class TripEnquiryRules {
  static const int istOffsetMinutes = 330;
  static const int maxTextLen = 80;
  static const int maxSpotsInText = 8;
  static const List<String> _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  static DateTime istMidnightUtc(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).subtract(const Duration(minutes: istOffsetMinutes));

  static DateTime todayIst(DateTime nowUtc) {
    final ist = nowUtc.toUtc().add(const Duration(minutes: istOffsetMinutes));
    return DateTime(ist.year, ist.month, ist.day);
  }

  static DateTime nightDate(DateTime start, int day) => DateTime(start.year, start.month, start.day + day - 1);

  static bool isUrgent(DateTime start, DateTime nowUtc) =>
      istMidnightUtc(start).difference(nowUtc.toUtc()) < const Duration(hours: TripConstants.urgentHours);

  static ({DateTime expiresAt, bool veryShortNotice}) enquiryExpiry(DateTime start, DateTime checkIn, DateTime nowUtc) {
    final now = nowUtc.toUtc();
    final ref = todayIst(now).isBefore(DateTime(start.year, start.month, start.day))
        ? istMidnightUtc(start)
        : istMidnightUtc(checkIn);
    final normal = now.add(const Duration(hours: TripConstants.enquiryHours));
    final limit = ref.subtract(const Duration(hours: TripConstants.replyBeforeHours));
    var expires = normal.isBefore(limit) ? normal : limit;
    final floor = now.add(const Duration(hours: TripConstants.floorHours));
    final applied = expires.isBefore(floor);
    if (applied) expires = floor;
    return (expiresAt: expires, veryShortNotice: applied);
  }

  static bool hostRefused(TripEnquiryModel e) {
    if (e.isOpen) return false;
    final s = e.display;
    final reason = e.failReason;
    return s == TripDisplayStatus.notAvailable ||
        (reason != null && reason.isNotEmpty) ||
        (s == TripDisplayStatus.cancelled && e.cancelledBy == 'owner');
  }

  static bool nightsOverlap(DateTime aIn, DateTime aOut, DateTime bIn, DateTime bOut) =>
      aIn.isBefore(bOut) && bIn.isBefore(aOut);

  static int nightsFor(int dayCount, int day, bool allNights) {
    if (!allNights) return 1;
    final n = dayCount - day + 1;
    return n < 1 ? 1 : n;
  }

  static int daysUntil(DateTime start, DateTime nowUtc) {
    final today = todayIst(nowUtc);
    final d = DateTime.utc(start.year, start.month, start.day).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
    return d < 0 ? 0 : d;
  }

  // One 'Tonight / Tomorrow / In N days' rule on this stay's own check-in, IST; null for no date or a past check-in.
  static String? checkInLabel(DateTime? checkIn, DateTime nowUtc) {
    if (checkIn == null) return null;
    final r = TripClock.checkInRelative(checkIn, nowUtc);
    return switch (r.when) {
      TripCheckInWhen.past => null,
      TripCheckInWhen.tonight => TripStrings.tonight,
      TripCheckInWhen.tomorrow => TripStringsAlgoAa.tomorrow,
      TripCheckInWhen.later => TripStringsAlgoAa.inDays(r.days),
    };
  }

  static String clean(String? s, [int max = maxTextLen]) {
    if (s == null) return '';
    var t = s.replaceAll(RegExp(r'[\u0000-\u001F\u007F-\u009F]'), ' ');
    t = t.replaceAll(RegExp(r'https?://\S+', caseSensitive: false), '').replaceAll(RegExp(r'www\.\S+', caseSensitive: false), '');
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.length > max ? t.substring(0, max).trimRight() : t;
  }

  static String shortDay(DateTime d) => '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]}';

  /// "Dec 6" (the stay text's date form, invariant months).
  static String monthDay(DateTime d) => '${_months[d.month - 1]} ${d.day}';

  /// The stay ask text the host reads (07 D13), word for word with the server `TripEnquiryText.BuildStay`; pinned by
  /// `test/contract_samples/stay_enquiry_text.json`.
  static String stayPreview({
    required String city,
    required DateTime checkIn,
    required DateTime checkOut,
    required int adults,
    int children = 0,
    List<String> places = const [],
  }) {
    final nights = DateTime.utc(checkOut.year, checkOut.month, checkOut.day).difference(DateTime.utc(checkIn.year, checkIn.month, checkIn.day)).inDays;
    final a = adults == 1 ? '1 adult' : '$adults adults';
    final people = children > 0 ? '$a and ${children == 1 ? '1 child' : '$children children'}' : a;
    final b = StringBuffer('We are $people. Check-in ${monthDay(checkIn)}, check-out ${monthDay(checkOut)} '
        '(${nights == 1 ? '1 night' : '$nights nights'}) in ${clean(city)}.');
    final names = [for (final p in places) clean(p)].where((p) => p.isNotEmpty).toList();
    if (names.isNotEmpty) {
      final shown = names.take(maxSpotsInText).join(', ');
      final extra = names.length > maxSpotsInText ? ' +${names.length - maxSpotsInText} more' : '';
      b.write(' Places we plan to visit: $shown$extra.');
    }
    return b.toString();
  }

  static String closesInLabel(DateTime expiresAt, DateTime now) {
    final diff = expiresAt.difference(now);
    if (diff.inMinutes <= 0) return TripStrings.expired;
    if (diff.inHours >= 48) return '${diff.inDays} d';
    if (diff.inHours >= 1) return '${diff.inHours} h';
    return '${diff.inMinutes} min';
  }

  static List<DateTime> datesOf(TripEnquiryModel e) {
    if (e.isTaxi && e.days.isNotEmpty) return e.taxiDates;
    final a = e.checkIn;
    if (a == null || (e.isTaxi && e.checkOut == null)) return const [];
    final n = e.nights;
    return [for (var k = 0; k < (n < 1 ? 1 : n); k++) DateTime(a.year, a.month, a.day + k)];
  }

  static int? dayOf(DateTime start, DateTime date, int dayCount) {
    final n = DateTime.utc(date.year, date.month, date.day).difference(DateTime.utc(start.year, start.month, start.day)).inDays + 1;
    return n >= 1 && n <= dayCount ? n : null;
  }

  /// An open stay row whose nights left the plan's dates (the dates changed after the ask).
  static bool isOutsideTrip(TripEnquiryModel e, DateTime? start, DateTime? end) {
    if (e.isSegment || start == null || end == null) return false;
    final a = DateTime(start.year, start.month, start.day), b = DateTime(end.year, end.month, end.day);
    return datesOf(e).any((d) => d.isBefore(a) || !d.isBefore(b));
  }

  /// The host saw other places than the plan has now (07 3.8: "send updated plan" shows only then).
  static bool contextStale(TripEnquiryModel e, List<String> planPlaces) {
    if (e.isTaxi || !e.isOpen) return false;
    final then = [for (final p in e.context.places) p.trim()];
    final now = [for (final p in planPlaces) p.trim()];
    if (now.length != then.length) return true;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != then[i]) return true;
    }
    return false;
  }
}

class TripDatesRules {
  static bool isStale(DateTime? start, DateTime today, bool anyOpen) =>
      start != null && start.isBefore(today) && !anyOpen;
}
