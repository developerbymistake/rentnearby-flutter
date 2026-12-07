// Ride wording of record: Buddy_resume/rideout/SPEC.md section 6 (exact mock words; shared kind words live in OutingStrings).
abstract final class RideStrings {
  static const String word = 'Bike Ride';
  static const String words = 'Bike Rides';

  static const String hubTitle = 'Rides';
  static const String bannerTitle = 'Create a Bike Ride';
  static const String bannerLine = 'Pick a route and ride together.';
  static const String start = 'Start';
  static const String yourRides = 'Your Bike Rides';
  static const String tabMine = 'My Rides';
  static const String tabJoined = 'Joined';
  static const String tabPast = 'Past';
  static const String datesSet = 'Dates set';

  static const String createHeader = 'Create Bike Ride';
  static const String meetTitle = 'Starting meeting point';
  static const String meetSub = 'Tap the map to move the pin';
  static const String landmark = 'Landmark';
  static const String next = 'Continue';
  static const String destinationTitle = 'Ride destination';
  static const String destinationSub = 'Pick a city or a place.';
  static const String searchDestination = 'Search destination';
  static const String popularDestinations = 'Popular destinations';

  static const String whenTitle = 'When and how many?';
  static const String whenSub = 'Date, start time and riders';
  static const String date = 'Date';
  static const String time = 'Time';
  static const String riders = 'Riders';

  static const String nameSub = 'Choose a name your riders will recognise';

  static const String whoSub = 'Choose who this Bike Ride is for';
  static const String anyoneSub = 'All riders are welcome';
  static const String menSub = 'Only male riders';
  static const String womenSub = 'Only female riders';

  static const String visibilitySub = 'Control who can find and join your Bike Ride';
  static const String publicTitle = 'Public Bike Ride';
  static const String friendsTitle = 'Friends';
  static const String privateTitle = 'Private Bike Ride';

  static const String aboutTitle = 'Tell riders about it';
  static const List<String> writeChips = ['Where you meet and your pace', 'What to bring'];
  static const String tapToAdd = 'Tap a line to add it to your Bike Ride.';

  static const String created = 'Bike Ride created!';
  static const String createdLine = 'Now invite your friends and ride together.';
  static const String inviteFriends = 'Invite friends';
  static const String openMine = 'Open my Bike Ride';

  static const String pill = 'Bike Ride';
  static const String chip = 'Bike Rides';
  static const String feedSubtitle = 'Trips, events & bike rides';

  static const String homeRail = 'Ride Squads Near You';

  static String meetAt(String name) => 'Meet at $name';
  static String rideTo(String destination) => 'Ride to $destination';
  static String dayTime(String day, String time) => '$day · $time';
  static String seatsLeftWho(int n, String who) => '$n seats left | $who';

  static const String addToYourRide = 'Add to your ride';
  static const String optional = 'optional';
  static const String stay = 'Stay';
  static String staysIn(String city) => 'Stays in $city';
  static const String find = 'Find';

  static const String profileRides = 'Rides';
  static const String myRides = 'My Rides';
  static String ridesCount(int n) => n == 1 ? '1 ride' : '$n rides';
}
