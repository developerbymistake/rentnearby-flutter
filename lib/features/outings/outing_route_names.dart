// Frozen route names of the feature (screens are reached only through these; each owner lane registers its GetPage).
abstract final class OutingRouteNames {
  static const String create = '/outing-create';
  static const String page = '/outing';
  static const String myOutings = '/my-outings';
  static const String places = '/outing-places';
  static const String days = '/outing-days';
  static const String edit = '/outing-edit';
  static const String feed = '/outing-feed';
  static const String calendar = '/outing-calendar';
  static const String travelDetails = '/outing-dates';
  static const String inviteFriends = '/outing-invite-friends';
  static const String inviteLink = '/outing-invite-link';
  static const String invitePreview = '/outing-invite-preview';
  static const String friends = '/friends';
  static const String friendRequests = '/friend-requests';
  static const String profileViews = '/profile-views';
  static const String plansHub = '/outing-plans-hub';
  static const String eventsHub = '/outing-events-hub';
  static const String ridesHub = '/outing-rides-hub';

  static const List<String> all = [
    create, page, myOutings, places, days, edit, feed, calendar, travelDetails, inviteFriends, inviteLink, invitePreview, friends, friendRequests,
    profileViews, plansHub, eventsHub, ridesHub,
  ];

  /// Seeker-only pages (`AppRoutes.travellerOnly` and the push route guard).
  static const Set<String> travellerOnly = {
    create, page, myOutings, places, days, edit, feed, calendar, travelDetails, inviteFriends, inviteLink, invitePreview, friends, friendRequests,
    profileViews, plansHub, eventsHub, ridesHub,
  };

  /// Full-screen map pages (`MapPauseObserver._pauseRoutes`).
  static const Set<String> pausesMaps = {create, places, days};
}

/// Argument keys of the routes above (a `Map<String, dynamic>` in `Get.arguments`).
abstract final class OutingRouteArgs {
  static const String kind = 'kind';
  static const String tripId = 'tripId';
  static const String openRequests = 'openRequests';
  static const String memberId = 'memberId';
  static const String tab = 'tab';
  static const String chip = 'chip';
  static const String code = 'code';
  static const String purpose = 'purpose';

  // Server push args carry "true" as a string, in-app navigation a bool.
  static bool opensRequests(Map<dynamic, dynamic>? args) => args?[openRequests] == true || args?[openRequests] == 'true';
}
