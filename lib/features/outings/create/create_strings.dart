import '../models/outing_models.dart';
import '../outing_strings.dart';

// Create-flow lines that OutingStrings does not hold yet (request to APP-0: move them into OutingStrings, section 2).
abstract final class CreateStrings {
  static const String quickPicks = 'Quick picks';
  static const String selectRange = 'Select range';
  static const String timeTooSoon = 'Pick a time at least 15 minutes from now.';
  static String stepOf(int n, int of) => 'Step $n of $of';
  static const String womenPaused = 'Your subscription is paused. Resume it in Google Play to choose Women.';

  // Bike Ride (frame 8 template with the one date and start time; meet step lines the mock does not draw).
  static String aboutRide(String city, String day, String time, int seats, JoinGender g) =>
      "Going to $city, $day, $time. $seats seats for friends. ${OutingStrings.whoLine(g)}. Let's share the ride and the costs.";
  static const String meetSearchHint = 'Search the meeting place';
  static const String meetPickFirst = 'Tap the map or search the meeting place';
  static const String meetOutsideIndia = 'Pick a meeting point in India.';
  static const String meetNoAddress = 'Could not get this address. Search the place instead.';
  static const String landmarkHint = 'Gate, shop or sign riders can spot';
  static const String searchTitle = 'Search location';
  static const String searchField = 'Search area, locality, landmark...';
  static String districtLine(String district) => '$district district';

  // Date and people, name and About.
  static const String whenSub = 'Date and people';
  static String nameLabel(OutingKind k) => k == OutingKind.event ? OutingStrings.nameTitle(k) : OutingStrings.nameRow(k);
  static String aboutLabel(OutingKind k) => switch (k) {
        OutingKind.plan => 'About your trip',
        OutingKind.event => 'About your event',
        OutingKind.ride => 'About your ride',
      };

  // Pin steps.
  static const String eventPinned = 'Pinned — tap inside your district to adjust';
  static const String eventPinHint = 'Tap inside your district to pin your event';
  static const String pinVerifyFailed = 'Could not verify the district for this location. Please try again.';
  static String pinInside(String? district) =>
      district == null ? 'You can only pin within your current district' : 'You can only pin within $district district';
  static String pinRefused(String? district) => district == null ? 'Pin inside your district' : 'Pin inside $district district';
  static const String howtoEvent = 'Tap the map where your event is';
  static const String howtoRide = 'Tap the map where riders should meet';
  static const String howtoStay = 'Tap the map where your stay is';
  static const String howtoTaxi = 'Tap the map where your taxi is based';
}
