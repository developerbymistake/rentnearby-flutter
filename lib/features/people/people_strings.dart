// People copy of Explore and What's Happening (A3-people.md 5.7, mocks E-B1, S9, S10, H1, H1b, G1). English, short, heading first.
abstract final class PeopleStrings {
  static const String recommendedTitle = 'Travellers You May Know';
  static const String nearTitle = 'People Near You';
  static const String nearLockedLine = 'Find people around you with Bakhli Plus.';
  static const String noneNear = 'No travellers near you yet.';
  static const String noneFound = 'No travellers found.';
  static String goingTo(String city) => 'People going to $city';

  static const String activeToday = 'Active today';
  static const String activeThisWeek = 'Active this week';

  /// The card pill from `PersonLiteDto.activeLine`; any other value draws no pill.
  static String? activeLabel(String? wire) => switch (wire?.trim().toLowerCase()) {
        'active today' => activeToday,
        'active this week' => activeThisWeek,
        _ => null,
      };

  static const String lockedCardLabel = 'Plus member card, locked';

  // S10 Refine Search (people).
  static const String refineSearch = 'Refine Search';
  static const String location = 'Location';
  static const String date = 'Date';
  static const String advancedFilters = 'Advanced Filters';
  static const String unlockFilters = 'Unlock Advanced Filters';
  static const String unlockFiltersLine = 'Find the right people faster with smart filters';
  static const String sortBy = 'Sort by';
  static const String nearestFirst = 'Nearest first';
  static const String lastActive = 'Last active';
  static const String today = 'Today';
  static const String last7Days = 'Last 7 days';
  static const String thisMonth = 'This month';
  static const String gender = 'Gender';
  static const String all = 'All';
  static const String male = 'Male';
  static const String female = 'Female';
  static const String age = 'Age';
  static const String agePlus = '60+';
  static const String applyFilters = 'Apply Filters';
  static const String reset = 'Reset';
}
