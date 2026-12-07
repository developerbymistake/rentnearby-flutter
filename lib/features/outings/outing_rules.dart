// Mirror of the server OutingLimits; pinned to test/contract_samples/outings/outing_rules.json by outing_rules_contract_test.dart.
abstract final class OutingRules {
  static const int seatsMin = 1;
  static const int seatsMax = 11;
  static const int titleMin = 3;
  static const int titleMax = 60;
  static const int aboutMax = 500;
  static const int noteMax = 200;
  static const int maxNights = 5;
  static const int windowMonthsMin = 1;
  static const int windowMonthsMax = 6;
  static const int windowMonthsDefault = 2;
  static const int exactStartAheadDays = 365;
  static const int eventMinLeadMinutes = 15;
  static const int eventAheadDays = 180;
  static const int maxPlaces = 60;
  static const int partyMax = 12;
  static const int adultsMin = 1;
  static const int pendingRequestsMax = 50;
  static const int createsPerDay = 6;
  static const int inviteLinkDays = 7;
  static const int invitesPerDay = 30;
  static const int chatAfterEndHours = 48;
  static const int eventCityChangeHours = 6;
  static const int profileViewKeepDays = 30;
  static const int plansNearKm = 150;
  static const int eventsNearKm = 50;
  static const int goingPreviewMax = 5;
  static const int pageMax = 50;
  static const int feedbackMin = 10;
  static const int feedbackMax = 2000;
  static const int feedbackEveryDays = 7;
  static const int maxFriends = 500;
  static const int maxWaitingSent = 20;
  static const int maxPendingReceived = 100;
  static const int meetNameMin = 2;
  static const int meetNameMax = 120;
  static const int meetLandmarkMin = 3;
  static const int meetLandmarkMax = 120;
  static const int maxDays = maxNights + 1;

  static const List<String> kinds = ['plan', 'event', 'ride'];
  static const List<String> visibilities = ['public', 'friends', 'private'];
  static const List<String> joinGenders = ['A', 'M', 'F'];
  static const List<String> dateModes = ['exact', 'rough'];
  static const List<String> messagePolicies = ['Everyone', 'Friends'];
  static const List<String> liveScopes = ['requests', 'members', 'page', 'places', 'limits', 'friends', 'friendRequests'];
  static const List<String> plusFeatures = ['womenOnly', 'nearMe', 'travelMode', 'profileViews', 'groupChat', 'peopleSearch'];

  static bool isValidSeats(int n) => n >= seatsMin && n <= seatsMax;

  static bool isValidTitle(String t) {
    final n = t.trim().length;
    return n >= titleMin && n <= titleMax;
  }

  static bool isValidWindowMonths(int n) => n >= windowMonthsMin && n <= windowMonthsMax;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Plan dates: start not before today and at most [exactStartAheadDays] ahead; at most [maxNights] nights.
  static bool isValidExactRange(DateTime start, DateTime end, DateTime now) {
    final s = _day(start), e = _day(end), today = _day(now);
    if (s.isBefore(today) || e.isBefore(s)) return false;
    if (s.difference(today).inDays > exactStartAheadDays) return false;
    return nightsBetween(s, e) <= maxNights;
  }

  static int nightsBetween(DateTime start, DateTime end) => _day(end).difference(_day(start)).inDays;

  /// Last allowed end date for a start (the R3 calendar note).
  static DateTime lastEndFor(DateTime start) => _day(start).add(const Duration(days: maxNights));

  /// Event time: at least [eventMinLeadMinutes] from now, at most [eventAheadDays] days ahead.
  static bool isValidEventAt(DateTime at, DateTime now) {
    if (at.isBefore(now.add(const Duration(minutes: eventMinLeadMinutes)))) return false;
    return !at.isAfter(now.add(const Duration(days: eventAheadDays)));
  }

  static bool isValidParty(int adults, int children) => adults >= adultsMin && children >= 0 && adults + children <= partyMax;

  /// Gender rule of record (`gender_rule_table.json`): a man cannot pick Women, a woman cannot pick Men, other / missing gets only Anyone;
  /// Women also needs Plus (`PlusRequired`, checked after the gender rule).
  static GenderRuleResult genderRule({required String creatorGender, required String joinGender, required bool hasPlus}) {
    if (joinGender == 'A') return GenderRuleResult.allowed;
    final g = creatorGender.toLowerCase();
    if (g == 'male') return joinGender == 'M' ? GenderRuleResult.allowed : GenderRuleResult.refusedMen;
    if (g == 'female') {
      if (joinGender == 'M') return GenderRuleResult.refusedWomen;
      return hasPlus ? GenderRuleResult.allowed : GenderRuleResult.plusRequired;
    }
    return GenderRuleResult.refusedOther;
  }

  /// Join side of the same table: Anyone is open to all; a gender outing needs the matching gender and no review hold.
  static bool canJoinByGender({required String joinGender, required String viewerGender, required bool underReview}) {
    if (joinGender == 'A') return true;
    if (underReview) return false;
    final g = viewerGender.toLowerCase();
    return (joinGender == 'M' && g == 'male') || (joinGender == 'F' && g == 'female');
  }
}

enum GenderRuleResult {
  allowed(null, null),
  refusedMen('GenderRuleRefused', 'men'),
  refusedWomen('GenderRuleRefused', 'women'),
  refusedOther('GenderRuleRefused', 'other'),
  plusRequired('PlusRequired', null);

  const GenderRuleResult(this.errorType, this.reason);

  final String? errorType;
  final String? reason;

  bool get isAllowed => this == GenderRuleResult.allowed;
}
