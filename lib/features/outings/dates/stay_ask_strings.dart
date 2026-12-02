import 'travel_strings.dart';

// Copy of the stay frames on dates (14g-14k) as the approved mock draws it.
abstract final class StayAskStrings {
  static String staysIn(String city) => 'Stays in $city';

  /// "2 nights · Dec 6 – Dec 8 · 2 adults, 1 child"
  static String subtitle(int nights, DateTime checkIn, DateTime checkOut, int adults, int children) =>
      '${TravelStrings.nights(nights)} · ${TravelStrings.range(checkIn, checkOut)} · ${TravelStrings.people(adults, children)}';

  static const String askTitle = 'Ask for a quote';
  static const String checkIn = 'Check-in';
  static const String checkOut = 'Check-out';
  static const String people = 'People';
  static const String nights = 'Nights';
  static const String sentToOwners = 'SENT TO OWNERS';
  static const String footnote = 'No payment in the app. Your phone number is shared. A reply is expected in 24 h.';
  static String send(int n) => 'Send to stays ($n)';
  static const String replies = 'Your asks';
  static const String noNightsTitle = 'No nights left on this trip';
  static const String noNightsLine = 'The trip dates have passed.';
}
