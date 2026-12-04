// Every endpoint path of the feature (relative to AppConstants.baseUrl = .../api/v1). Ids are path segments, never query values.
abstract final class OutingPaths {
  static const String trips = '/trips';
  static const String mine = '/trips/mine';
  static const String feed = '/trips/feed';
  static const String locked = '/trips/locked';
  static const String placesIndex = '/trips/places/index';
  static const String nearestCity = '/trips/cities/nearest';
  static const String districtCities = '/trips/cities/district';
  static const String explore = '/trips/explore';
  static const String destinations = '/trips/destinations';
  static const String happening = '/trips/happening';
  static const String people = '/trips/people';
  static const String peopleNear = '/trips/people/near';
  static String trip(String id) => '/trips/$id';
  static String complete(String id) => '/trips/$id/complete';
  static String places(String id) => '/trips/$id/places';
  static String travel(String id) => '/trips/$id/travel';

  static String joinRequests(String id) => '/trips/$id/join-requests';
  static String myJoinRequest(String id) => '/trips/$id/join-requests/mine';
  static String acceptJoin(String requestId) => '/trips/join-requests/$requestId/accept';
  static String declineJoin(String requestId) => '/trips/join-requests/$requestId/decline';

  static String inviteCandidates(String id) => '/trips/$id/invite-candidates';
  static String invites(String id) => '/trips/$id/invites';
  static String cancelInvite(String id, String userId) => '/trips/$id/invites/$userId';
  static String invite(String memberId) => '/trips/invites/$memberId';
  static String acceptInvite(String memberId) => '/trips/invites/$memberId/accept';
  static String declineInvite(String memberId) => '/trips/invites/$memberId/decline';
  static String inviteLink(String id) => '/trips/$id/invite-link';
  static String rotateInviteLink(String id) => '/trips/$id/invite-link/rotate';
  static const String previewInviteLink = '/trips/invite-links/preview';
  static const String redeemInviteLink = '/trips/invite-links/redeem';

  static String members(String id) => '/trips/$id/members';
  static String member(String id, String userId) => '/trips/$id/members/$userId';
  static String banned(String id) => '/trips/$id/banned';
  static String unban(String id, String userId) => '/trips/$id/banned/$userId';
  static String leave(String id) => '/trips/$id/leave';

  static const String friends = '/friends';
  static String friend(String userId) => '/friends/$userId';
  static const String friendRequests = '/friends/requests';
  static String acceptFriend(String requestId) => '/friends/requests/$requestId/accept';
  static String declineFriend(String requestId) => '/friends/requests/$requestId/decline';
  static String cancelFriend(String requestId) => '/friends/requests/$requestId';
  static const String friendQuota = '/friends/quota';
  static const String findFriend = '/friends/find';
  static const String friendsExplore = '/friends/explore';

  static const String inbox = '/requests/inbox';
  static const String notices = '/notifications/notices';
  static const String socialMe = '/social/me';
  static const String eventCity = '/social/me/event-city';
  static const String plusBadge = '/social/me/plus-badge';
  static const String privacy = '/social/me/privacy';
  static const String profileViews = '/social/profile-views';
  static const String feedback = '/social/feedback';
  static String chatMute(String roomId) => '/social/chat/rooms/$roomId/mute';
}

abstract final class OutingMineTab {
  static const String mine = 'mine';
  static const String joined = 'joined';
  static const String past = 'past';
  static const String requested = 'requested';
}
