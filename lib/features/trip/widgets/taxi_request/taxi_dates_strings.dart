// Taxi request copy on dates (frames 14a-14e, E12, E13); the questions live in OutingStrings section 7.
abstract final class TaxiDatesStrings {
  static const List<String> _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const List<String> _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  static String month(DateTime d) => _months[d.month - 1];
  static String weekday(DateTime d) => _weekdays[d.weekday - 1];

  /// "Dec 6"
  static String day(DateTime d) => '${month(d)} ${d.day}';

  /// "6:00 PM" in the phone's local time.
  static String time(DateTime t) {
    final l = t.toLocal();
    final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
    return '$h:${l.minute.toString().padLeft(2, '0')} ${l.hour < 12 ? 'AM' : 'PM'}';
  }

  static const String pickupYesSub = 'A driver meets you at a hub';
  static const String pickupNoSub = 'You reach the first stop yourself';
  static const String eventPickupNoSub = 'You reach the pickup yourself';
  static String hubLine(int drivers) => 'Pickup hub, $drivers ${drivers == 1 ? 'driver' : 'drivers'}';
  static const String taxiStays = 'Taxi stays with you';
  static const String dayPassed = 'This day has passed';
  static String seatsUpTo(int n) => 'Up to $n people';

  static const String rowPlaces = 'Places';
  static const String rowWhen = 'When';
  static String placesShared(int n) => '$n shared with driver';
  static String atDate(String name, DateTime d) => '$name, ${day(d)}';
  static String sameAsPickupOn(DateTime d) => 'Same as pickup, ${day(d)}';
  static String datesList(List<DateTime> dates) => dates.map(day).join(', ');
  static String eventPlace(String place) => '$place (event)';
  static String eventWhen(DateTime at) => '${day(at.toLocal())}, ${time(at)}';

  static const String sharePlacesLabel = 'Share my places with the driver';
  static const String pickDays = 'Pick at least one day, or turn off sightseeing';
  static const String maxDays = 'Up to 6 sightseeing days';
}
