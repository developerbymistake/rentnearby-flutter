
abstract final class SocialStringsA {
  static const String back = 'Back';
  static const String obTitle = 'Complete your profile';
  static const String obMenu = 'More options';
  static const String obYouSub = 'Gender, birth month and year';
  static const String obProfileTitle = 'Your profile';
  static const String obProfileSub = 'Home city and a line about you';
  static const String skip = 'Skip';
  static const String changePhoto = 'Change photo';
  static const String addPhoto = 'Add a photo';
  static const String addPhotoWhy = 'Optional. Faces help people trust your plan.';
  static const String fullName = 'Full name';
  static const String fullNameHint = 'Your full name';
  static const String gender = 'Gender';
  static const String male = 'Male';
  static const String female = 'Female';
  static const String other = 'Other';
  static const List<String> genders = [male, female, other];
  static const String birth = 'Birth month and year';
  static const String month = 'Month';
  static const String year = 'Year';
  static const String birthHelp = 'Only to check your age.';
  static const String verified = 'Verified';
  static const String next = 'Next';
  static const String finish = 'Finish';
  static const String interestsLabel = 'Interests · pick 2 to 3';
  static const String skillsLabel = 'Skills · pick 2 to 3';
  static const String placesLabel = 'Places you have been · 1 to 3';
  static const String addPlaceHint = 'Add a city or state';
  static const String aboutYou = 'About you';
  static const String aboutHint = 'A line about how you travel';
  static const String needed = 'Needed';
  static const String howOthersSee = 'How others see you';
  static const String writeAbout = 'Write a line about you';
  static const String nameTooLong = 'Name cannot exceed 100 characters';
  static const String skipForNow = 'Skip for now';

  static String stepOf(int step, int total) => 'Step $step of $total';

  static String removeTag(String text) => 'Remove $text';

  static String ofThree(int n) => '$n of 3';

  static String picked(int n) => '$n of 3';

  static String placesAdded(int n) => n == 0 ? 'Add 1' : '$n of 3';

  static String step1Missing({required bool name, required bool gender, required bool birth}) {
    final parts = <String>[if (name) 'your name', if (gender) 'gender', if (birth) 'birth month and year'];
    if (parts.isEmpty) return '';
    final verb = name ? 'Add' : 'Pick your';
    final list = parts.length == 1 ? parts.first : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
    return '$verb $list';
  }

  static String step2Missing({required int interests, required int skills, required int places}) {
    final parts = <String>[
      if (interests > 0) '$interests more ${interests == 1 ? 'interest' : 'interests'}',
      if (skills > 0) '$skills ${skills == 1 ? 'skill' : 'skills'}',
      if (places > 0) '$places ${places == 1 ? 'place' : 'places'}',
    ];
    if (parts.isEmpty) return '';
    final list = parts.length == 1 ? parts.first : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
    return 'Pick $list';
  }

  static const String profileTitle = 'Profile';
  static const String profileSub = 'Your traveller profile';
  static const String editProfileBtn = 'Edit Profile';
  static const String settingsLabel = 'Settings';
  static const String trips = 'Trips';
  static const String about = 'About';
  static const String interests = 'Interests';
  static const String placesVisited = 'Places visited';
  static const String skills = 'Skills';
  static const String traveller = 'Traveller';

  static const String profileLoadFailed = 'Could not load your profile.';
  static const String travellerGone = 'This traveller is not available.';
  static const String privateTitle = 'This profile is private';

  static const String editTitle = 'Edit profile';
  static const String editSub = 'Others see everything except your birth date';
  static const String nameRule = 'You can change your name once every 14 days';
  static String nameAgainOn(String day) => 'You can change it again on $day';
  static const String nameTooSoon = 'You changed your name recently.';
  static const String genderAndBirth = 'Gender and birth date';
  static const String lockedNote = 'These cannot be changed. Contact support if they are wrong.';
  static const String placesCard = 'Places you have been';
  static const String addPlace = 'Add place';
  static const String homeCity = 'Home city';
  static const String homeCityHint = 'shown on your profile';
  static const String homeCityFound = 'Found from your location. Tap to change.';
  static const String homeCityNote = 'Never shown on your public plan cards.';
  static const String change = 'Change';
  static const String save = 'Save';
  static const String changeToSave = 'Change something to save';
  static const String saved = 'Profile updated';
  static const String pickTwoToThree = 'pick 2 to 3';
  static const String addHomeCity = 'Add your home city';

  static String changes(int n) => n == 1 ? '1 change' : '$n changes';

  static String placesCount(int n) => '$n of 3';

  static String interestsHint(int n) => '${ofThree(n)} · $pickTwoToThree';

  static String skillsHint(int n) => '${ofThree(n)} · $pickTwoToThree';

  static const String pickPlaceTitle = 'Add a place';
  static const String pickHomeTitle = 'Your home city';
  static const String searchPlace = 'Search a city or state';
  static const String stateLine = 'State';
  static const String noPlaceFound = 'No place found';

  static const String accountLabel = 'ACCOUNT';
  static const String privacyLabel = 'PRIVACY';
  static const String notificationsLabel = 'NOTIFICATIONS';
  static const String activityLabel = 'ACTIVITY';
  static const String supportLabel = 'SUPPORT';
  static const String legalLabel = 'LEGAL';
  static const String notVerified = 'Not verified';
  static const String plus = 'Bakhli Plus';
  static const String plusOn = 'Plus';
  static const String free = 'Free';
  static const String privateProfile = 'Private profile';
  static const String whoCanMessage = 'Who can message me';
  static const String whoCanMessageLine = 'People outside your choice cannot send you a message request.';
  static const String everyone = 'Everyone';
  static const String everyoneLine = 'New people land in Requests first';
  static const String blockedPeople = 'Blocked people';
  static String blockedCount(int n) => '$n blocked';
  static const String notifyMessages = 'Messages';
  static const String notifyNearbyTrips = 'Trips near me';
  static const String myTrips = 'My Trips';
  static const String jobs = 'Jobs';
  static const String myJourneys = 'My Journeys';
  static const String myReports = 'My Reports';
  static const String contactSupport = 'Contact Support';
  static const String rateApp = 'Rate App';
  static const String shareApp = 'Share App';
  static const String privacyPolicy = 'Privacy Policy';
  static const String terms = 'Terms of Service';
  static const String logout = 'Logout';
  static const String deleteAccount = 'Delete Account';

  static const String myQr = 'My QR';
  static const String scanQr = 'Scan QR';
  static const String findByUsername = 'Find by username';
  static const String findByUsernameLine = 'Ask your friend for their username';
  static const String usernameHint = 'Bakhli#12345678';
  static const String usernameBad = 'A username looks like Bakhli#12345678';
  static const String find = 'Find';
  static const String noTravellerFound = 'No traveller found with this username';
  static const String typeUsername = 'Type a username';
  static const String searchUsername = 'Search';
  static const String ownUsername = 'This is your own username.';
  static const String scanTryLater = 'Too many tries. Try again in a few minutes.';

  static const String getPlus = 'Get Plus';

  static const String requests = 'Requests';
  static const String accept = 'Accept';
  static const String decline = 'Decline';
  static const String noRequests = 'No requests';

  static String waiting(int n) => '$n waiting';

}
