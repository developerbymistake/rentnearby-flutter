// Copy of the own and other profile frames P1-P4d and the Edit profile rows P3 (COPY_FOR_OWNER.md section 8).
abstract final class ProfileStrings {
  static const String trips = 'Trips';
  static const String friends = 'Friends';
  static const String requests = 'Requests';
  static const String editProfile = 'Edit profile';
  static String level(int n) => 'Level $n';
  static String nameAge(String name, int? age) => age == null || age <= 0 ? name : '$name, $age';
  static String percent(int p) => '$p%';
  static String completeLabel(int p) => 'Profile $p% complete';

  static const String plusTitle = 'Upgrade to Bakhli Plus';
  static const String plusLine = 'Unlock all features and connect without limits';
  static const String plusName = 'Bakhli Plus';
  static const String plusActive = 'Active';
  static const String plusManage = 'Manage';
  static const String getPlus = 'Get Plus';

  static const String limitTitle = 'Request limit reached';
  static String availableAgain(String when) => 'Available again at $when';

  static const String activity = 'ACTIVITY';
  static const String more = 'MORE';
  static const String myTrips = 'My Trips';
  static String tripsLine(int plans, int events) =>
      '${plans == 1 ? '1 plan' : '$plans plans'}, ${events == 1 ? '1 event' : '$events events'}';
  static const String sentRequests = 'Sent requests';
  static String waiting(int n) => '$n waiting';
  static const String myJourneys = 'My Journeys';
  static const String myJourneysLine = 'Saved taxi journeys';
  static const String myReports = 'My Reports';
  static const String jobs = 'Jobs';
  static const String travelLevels = 'Travel levels';
  static const String chats = 'Chats';
  static const String chatsLine = 'Messages and groups';

  static const String privateTitle = 'This profile is private';
  static String privateLine(String first) => 'Only friends can see more. Add $first as a friend to see their About, interests and skills.';
  static const String about = 'About';
  static const String interests = 'Interests';
  static const String skills = 'Skills';
  static String from(String city) => 'From $city';

  static const String save = 'Save';
  static const String saved = 'Saved';
  static const String changePhoto = 'Change photo';
  static const String name = 'Name';
  static const String genderBirth = 'Gender and birth date';
  static const String homeCity = 'Home city';
  static const String addHomeCity = 'Add your home city';
  static const String homeCityNote = 'Never shown on your public plan cards.';
  static const String aboutYou = 'About you';
  static const String aboutHint = 'Write a line about you';
  static const String interestsRow = 'Interests (pick 2 to 3)';
  static const String skillsRow = 'Skills (pick 2 to 3)';
  static const String addSkills = 'Add your skills';
  static const String addInterests = 'Add your interests';
  static const String placesRow = 'Places (pick 1 to 3)';
  static const String addPlaces = 'Add places you visited';
  static const String add = 'Add';
  static String plusPct(int p) => '+$p%';
  static const String suggested = 'Complete profiles are suggested more often.';
  static const String done = 'Done';
  static const String lockedNote = 'Gender and birth date cannot be changed.';
}
