// Copy of the travel details screen (14f, 14k, R2, D1 dates) that OutingStrings does not carry yet.
abstract final class TravelStrings {
  static const List<String> _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  static String day(DateTime d) => '${_months[d.month - 1]} ${d.day}';

  /// "Dec 6 – Dec 8"
  static String range(DateTime? a, DateTime? b) {
    if (a == null) return '';
    if (b == null) return '${day(a)} –';
    return '${day(a)} – ${day(b)}';
  }

  static const String quickPicks = 'Quick picks';
  static const String requestTaxi = 'Request taxi';
  static const String findStay = 'Find stay';
  static const String editDates = 'Dates and people';
  static const String editSub = 'Change the days and who is going';
  static const String selectRange = 'Select range';
  static String nights(int n) => n == 1 ? '1 night' : '$n nights';
  static String adults(int n) => n == 1 ? '1 adult' : '$n adults';
  static String children(int n) => n == 1 ? '1 child' : '$n children';
  static String people(int a, int c) => c > 0 ? '${adults(a)}, ${children(c)}' : adults(a);

  static const String planLocked = 'Dates and people are locked while a taxi or stay is booked.';
  static const String changedElsewhere = 'This plan just changed. Check the dates and try again.';
  static const String pastStart = 'Pick today or a later day.';
  static const String saveFailed = 'Could not save. Try again.';
  static const String offline = 'No internet connection. Please try again.';
}
