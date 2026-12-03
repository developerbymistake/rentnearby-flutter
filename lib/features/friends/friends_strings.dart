// Copy of the friends frames P4-P7 (COPY_FOR_OWNER.md section 8, empty states section 10). Numbers come from the server.
abstract final class FriendsStrings {
  static const String friends = 'Friends';
  static const String travelConnections = 'Travel connections';
  static const String tabRequests = 'Requests';
  static const String tabFriends = 'Friends';
  static const String tabSent = 'Sent';
  static const String tabExplore = 'Explore';
  static const String noReceivedLine = 'When someone sends you a request, it shows here.';
  static const String noFriendsLine = 'Find fellow travellers in Explore.';
  static const String exploreTravellers = 'Explore travellers';
  static const String searchFriends = 'Search friends';
  static const String message = 'Message';
  static const String removeFriend = 'Remove friend';
  static String removeFriendAsk(String first) => 'Remove $first from your friends?';
  static const String cancel = 'Cancel';
  static const String remove = 'Remove';
  static const String removed = 'Removed';
  static String friendsCount(int n) => n == 1 ? '1 FRIEND' : '$n FRIENDS';
  static const String noFriends = 'No friends yet.';
  static const String noMatch = 'No friends match your search.';
  static const String noReceived = 'No friend requests yet.';
  static const String noSent = 'No sent requests.';

  static const String accept = 'Accept';
  static const String decline = 'Decline';
  static String nowFriends(String first) => 'You are now friends with $first';
  static const String requestDeclined = 'Request declined';

  static const String sentRequests = 'Sent requests';
  static const String withdraw = 'Withdraw';
  static const String requestWithdrawn = 'Request withdrawn';
  static String sentAgo(String ago) => 'Sent $ago';

  static const String addFriend = 'Add friend';
  static const String requestPending = 'Request pending';
  static const String requestSent = 'Friend request sent successfully';
  static const String withdrawAsk = 'Withdraw your request?';
  static const String withdrawBody = 'They are not told.';

  static String cooldownLine(String first) => 'You can send $first a request again later.';
  static String receiverCap(String first) => '$first cannot take new requests right now.';
  static const String friendCap = 'You have reached the most friends you can have.';
  static const String alreadyFriends = 'You are already friends.';
  static const String onHold = 'You cannot send friend requests right now.';
  static const String personGone = 'This traveller is not available.';

  static const String limitTitle = 'Request limit reached';
  static String limitBody(int max) => 'You can send $max requests a day.';
  static const String nextIn = 'Next one in ';
  static const String trySooner = 'Want to connect sooner? Try Bakhli Plus.';
  static String rowRequests(int free) => 'More friend requests a day (free: $free)';
  static String rowRequestsPaid(int paid, int free) => '$paid friend requests a day (free: $free)';
  static String rowPlans(int plans, int events) => '$plans plans and $events events';
  static const String rowViews = 'See who viewed your profile';
  static const String getPlus = 'Get Plus';
  static const String notNow = 'Not now';
  static const String ok = 'OK';
  static const String waitingTitle = 'Too many requests waiting';
  static String waitingBody(int n) => 'You have $n requests waiting for an answer. Withdraw one, or wait for answers.';

  static const String findByUsername = 'Find by username';
  static const String scanQr = 'Scan a QR';
  static const String qrSubtitle = 'Show it to a friend. They scan it on Bakhli to add you.';

  static String countdown(Duration d) {
    final s = d.isNegative ? Duration.zero : d;
    final h = s.inHours;
    final m = s.inMinutes.remainder(60);
    if (h > 0) return '${h}h ${m}m';
    if (m > 0) return '${m}m';
    return '1m';
  }

  static String ago(Duration d) {
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return d.inMinutes == 1 ? '1 min ago' : '${d.inMinutes} mins ago';
    if (d.inHours < 24) return d.inHours == 1 ? '1 hour ago' : '${d.inHours} hours ago';
    final days = d.inDays;
    if (days < 30) return days == 1 ? '1 day ago' : '$days days ago';
    final months = days ~/ 30;
    return months <= 1 ? '1 month ago' : '$months months ago';
  }

}
