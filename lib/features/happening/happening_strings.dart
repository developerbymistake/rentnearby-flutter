// New copy of the What's Happening tab only (A5 section 6.1); every other text reuses an existing string.
abstract final class HappeningStrings {
  static const String title = 'Around You';
  static String inPlace(String name) => 'in $name';
  static const String teleportTitle = 'Teleport Anywhere';
  static const String teleportLine = 'Explore travellers & events in any district';
  static const String backToMyCity = 'Back to my city';
  static const String travelModePlus = 'See travellers and events in any district with Plus';
  static const String travelModeTitle = 'Travellers and events in any district';
  static const String travelModePick = 'Pick a city to see its travellers and events';
  static String travelModeInfo(String city) => 'You are in $city. Travel mode shows travellers and events elsewhere, only for you.';
  static const String events = 'Events Near You';
  static const String noEvents = 'No events near you yet.';
  static const String taxis = 'Taxi Near You';
  static const String noTaxis = 'No taxis near you yet.';
  static const String taxisFailed = 'Could not load taxis. Pull down to try again.';
  static const String stays = 'Stay Near You';
  static const String noStays = 'No stays near you yet.';
  static const String staysFailed = 'Could not load stays. Pull down to try again.';
  static const String kmPerDay = 'km/day';
  static const String perDay = '/day';
  static const String peopleTitle = 'People Near You';
  static const String locPeople = 'Enable location to see nearby travellers.';
  static const String locTitle = 'Enable location access';
  static const String locLine = 'We need your location to show events happening around you.';
  static const String noAreaYet = "We can't find your area yet. Pull down to try again.";
  static const String offlineSaved = 'You are offline. Showing what was saved.';
}
