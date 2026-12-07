// Copy of the own and other profile frames P1-P4d and the Edit profile rows P3 (COPY_FOR_OWNER.md section 8).
abstract final class ProfileStrings {
  static const String trips = 'Trips';
  static const String eventsStat = 'Events';
  static const String ridesStat = 'Rides';
  static const String friends = 'Friends';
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

  static const String more = 'MORE';
  static const String myTrips = 'My Trips';
  static const String myEvents = 'My Events';
  static const String myRides = 'My Rides';
  static String plans(int n) => n == 1 ? '1 plan' : '$n plans';
  static String events(int n) => n == 1 ? '1 event' : '$n events';
  static String rides(int n) => n == 1 ? '1 ride' : '$n rides';
  static const String myReports = 'My Reports';
  static const String jobs = 'Jobs';
  static const String travelLevels = 'Travel levels';

  static const String privateTitle = 'This profile is private';
  static String privateLine(String first) => 'Only friends can see more. Add $first as a friend to see their About, interests and skills.';
  static const String about = 'About';
  static const String interests = 'Interests';
  static const String skills = 'Skills';
  static const String noAbout = 'Nothing written yet.';
  static const String noInterests = 'No interests added yet.';
  static const String noSkills = 'No skills added yet.';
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
  static const String add = 'Add';
  static String plusPct(int p) => '+$p%';
  static const String suggested = 'Complete profiles are suggested more often.';
  static const String done = 'Done';
  static const String lockedNote = 'Gender and birth date cannot be changed.';
}
