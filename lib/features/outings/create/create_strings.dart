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
}
