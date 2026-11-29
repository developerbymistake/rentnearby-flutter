class TripStringsTaxiRequest {
  static const String title = 'Request taxi';
  static const String send = 'Request taxi';

  static const String pickupSub = 'Where drivers meet you';
  static const String choosePickupLabel = 'Choose pickup';
  static const String dropSub = 'Where the trip ends';
  static const String chooseDropLabel = 'Choose drop';
  static const String sameAsPickup = 'Same as pickup';
  static const String carTitle = 'Your car';
  static const String pickupStep = 'Pickup';
  static const String sightseeingStep = 'Sightseeing';
  static const String dropStep = 'Drop';
  static const String pickupQuestion = 'Do you need a pickup from a hub?';
  static const String pickupYes = 'Yes, pick me up';
  static const String pickupNo = 'No, I will reach';
  static const String pickupDay = 'Day 1 pickup';
  static const String sightseeingQuestion = 'Which days do you need a taxi for sightseeing?';
  static const String sightseeingHelp = 'Taxi stays with you for the day. Pick the days.';
  static const String noSightseeing = 'No sightseeing taxi';
  static const String dropQuestion = 'Where should the taxi drop you at the end?';
  static const String dropYes = 'Yes, drop me';
  static const String dropNo = 'No, I will go';
  static const String chooseAnother = 'Choose another place';
  static const String chooseAnotherSub = 'Pick a different drop hub';
  static const String carQuestion = 'Choose your car';
  static const String yourRequest = 'Your request';
  static const String rowCar = 'Car';
  static const String notNeeded = 'Not needed';
  static const String back = 'Back';
  static const String next = 'Next';
  static const String seats4 = '4 seater';
  static const String seats6 = '6 seater';
  static const String seats7 = '7 seater';
  static const String seats12 = '12 seater';

  static const String noDriversTitle = 'No taxi drivers registered near here yet';
  static const String skipTaxi = 'Skip taxi';
  static const String tryAnotherCity = 'Try another city';
  static const String moreOptions = 'More options';

  static const String summaryNoSection = 'Turn on at least one section';
  static const String summaryChoosePickup = 'Choose a pickup';
  static const String summaryChooseDrop = 'Choose a drop';
  static const String summaryNoPickup = 'No pickup available here';
  static const String summaryNoDrop = 'No drop available here';
  static const String summaryDropSame = 'drop same as pickup';

  static const String legacyTitle = 'Taxi already asked';
  static const String legacyBody = 'This trip has a taxi ask from an older app version. Cancel it to send a new request.';
  static const String legacyKeep = 'Keep it';
  static const String legacyCancel = 'Cancel old ask';

  static const String noDropTitle = 'No drop places available near here yet';
  static const String paused = 'Requests are paused right now';
  static const String loadFailed = 'Could not load pickup places.';
  static const String retry = 'Try again';
  static const String offline = 'No internet connection. Please try again.';
  static const String sendFailed = 'Could not send your request. Please try again.';
  static const String noReadyDriver = 'No driver is ready for this route right now. Please try again in a little while.';
  static const String allDriversBusy = 'All drivers are busy right now. Please try again in a little while.';
  static const String pickupGone = 'That pickup is no longer available. Please choose again.';
  static const String dropGone = 'That drop is no longer available. Please choose again.';
  static const String dayPassed = 'This day has passed';
  static const String pickupPassed = 'Day 1 has passed';
  static const String dropPassed = 'The last day has passed';
  static const String dayInPast = 'Pickup or drop is on a day that has passed. Turn it off and send again.';
  static const String groupTooBig = 'For groups above 12, please send separate requests.';
  static const String seatsTooFew = 'Choose a taxi with a seat for everyone.';
  static const String anotherTrip = 'another trip';
  static const String pastDaysPicked = 'A picked day has passed. Choose today or a later day.';

  static String stepOf(int step, int total, String name) => 'Step $step of $total · $name';
  static String groupDays(int n) => '$n ${n == 1 ? 'day' : 'days'}';
  static String dayTitle(int day, String city) => 'Day $day · $city';
  static String setFromTravellers(int n) => 'Set from $n ${n == 1 ? 'traveller' : 'travellers'}';
  static String drivers(int n) => '$n ${n == 1 ? 'driver' : 'drivers'}';
  static String pickupNotAvailableFor(String city) => 'Pickup is not available for $city right now.';
  static String summaryPickupAt(String city) => 'Pickup at $city';
  static String summaryDropAt(String city) => 'drop at $city';
  static String summaryDays(int n) => '$n sightseeing ${n == 1 ? 'day' : 'days'}';
  static String seatsLabel(int seats) => switch (seats) { 4 => seats4, 6 => seats6, 12 => seats12, _ => seats7 };
  static String overlapIn(String tripName) => 'You already have a taxi request for these dates in $tripName.';
}
