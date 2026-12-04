import '../home/explore_strings.dart';

// Search journey copy (mock explore_tab_mock.html section 4, S2 to S11). English, short, heading first.
abstract final class SearchStrings {
  static const String title = 'Where are you planning to travel?';
  static const String sub = 'Discover plans and people going there';
  static const String enterLocation = 'Enter location';
  static const String when = 'When';
  static const String anyTime = 'Any time';
  static const String clearDates = 'Clear dates';
  static const String popularDestinations = ExploreStrings.destinationsTitle;
  static const String search = 'Search';
  static const String selectLocation = 'Please select a location';
  static const String noPlans = 'No plans found here yet.';
  static const String noPeople = 'No people found for this search yet.';
  static const String startEnd = 'Start Date – End Date';
  static String startOnly(String start) => '$start – End Date';
  static const String searchPlaces = 'Search for places...';
  static const String nothingFoundTitle = 'Nothing found';
  static const String nothingFoundLine = 'Check the spelling and try again.';
  static const String clearSearch = 'Clear search';

  // Place search groups and the "Near <City>" section.
  static const String cities = 'Cities';
  static const String places = 'Places';
  static const String placesFailed = "Couldn't load places.";
  static String nearCity(String city) => 'Near $city';
  static String placeNearCity(String place, String city) => '$place · near $city';
  static String noPlansNear(String city) => 'No plans near $city yet.';

  static String cityPlans(String city) => '$city Plans';
  static String plansFor(String city) => 'Plans for $city';

  static const String plans = 'Plans';
  static const String people = 'People';
  static const String filters = 'Refine search';


  static const String genderPreference = 'Gender Preference';
  static const String everyone = 'Everyone';
  static const String menOnly = 'Men only';
  static const String womenOnly = 'Women only';
}
