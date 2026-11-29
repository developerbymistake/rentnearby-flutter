abstract final class ConnectionsStrings {
  static const String search = 'Search';
  static const String searchFollowing = 'Search who you follow';
  static const String noFollowingMatch = 'No one found';
  static const String remove = 'Remove';
  static const String removeFollowerAsk = 'Remove this follower?';
  static const String removeFollowerBody = 'They are not told. They can follow you again.';

  static const String closeFriends = 'Close friends';
  static const String noCloseFriends = 'No close friends yet';
  static const String noCloseFriendsLine = 'Add people who follow you.';
  static const String removeCloseFriendAsk = 'Remove from close friends?';
  static const String removeCloseFriendBody = 'They are not told.';
  static const String closeFriendRemoved = 'Removed from close friends';
  static const String closeFriendsNote =
      'Only you see your close friends. Inviting one to a private trip still needs them to accept the trip invite.';

  static const String followRequests = 'Follow requests';
  static const String received = 'Received';
  static const String sent = 'Sent';
  static const String cancel = 'Cancel';
  static const String requestCancelled = 'Request cancelled';
  static const String cancelNote = 'Cancel a request and it is not counted against your follow limit.';
  static const String noSent = 'No sent requests';
  static const String noSentLine = 'Requests you send to private profiles show here.';
  static const String requestedLine = 'Request sent';

  static String people(int n) => n == 1 ? '1 person' : '$n people';

  static String sentCount(int n) => '$n sent';
}
