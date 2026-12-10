abstract final class NoticeStrings {
  static const String tagExpenses = 'EXPENSES';

  static const String someone = 'Someone';
  static const String yourTrip = 'your trip';

  static String saidPaidTitle(String actor) => '$actor says paid';
  static String saidPaidOne(String amount, String trip) => '$amount for $trip. Mark it received when it is in your account.';
  static String saidPaidNoAmount(String trip) => 'A payment is waiting on $trip.';
  static String saidPaidMany(int count, String trip) => '$count payments are waiting on $trip.';

  static const String settleTitle = 'Time to settle up';
  static String settleBody(String actor, String amount) => 'You owe $actor $amount.';

  static const String notReceivedTitle = 'Payment not received';
  static String notReceivedBody(String actor, String amount) => '$actor has not got your $amount yet. Please check.';

  static String moneyNoAmount(String trip) => 'You have money to settle on $trip.';

  static const String expensesTitle = 'Expenses updated';
  static String expensesOne(String actor, String trip) => '$actor updated the expenses of $trip.';
  static String expensesMany(int count, String trip) => '$count updates on $trip.';

  static const String expenseAddedTitle = 'New expense';
  static String expenseAddedShare(String? item, String share) => '${item == null ? '' : '$item. '}Your share $share.';
  static String expenseAddedNoAmount(String trip) => 'A new expense was added to $trip.';

  static const String shareChangedTitle = 'Your share changed';
  static String shareChangedNow(String? item, String share) => '${item == null ? '' : '$item. '}Now $share.';
  static String shareChangedNoAmount(String trip) => 'Your share changed on $trip.';

  // Plans, events and friends (COPY_FOR_OWNER section 11, notice rows; frames N1-N1c).
  static const String chipAll = 'All';
  static const String chipRequests = 'Requests';
  static const String chipPlans = 'Plans & Events';
  static const String tagFriends = 'FRIENDS';
  static const String tagPlan = 'PLAN';
  static String aPlan(bool event) => event ? 'an event' : 'a plan';
  static String aKind(String? wire) => switch (wire) {
        'event' => 'an event',
        'ride' => 'a bike ride',
        _ => 'a plan',
      };
  static String friendRequestRow(String first) => '$first sent you a friend request';
  static const String friendRequestLine = 'Tap to accept or decline';
  static String friendAcceptedRow(String first) => '$first accepted your friend request';
  static const String friendAcceptedLine = 'You are now friends';
  static String joinRequestRow(String first, String title) => '$first asked to join $title';
  static const String joinRequestLine = 'New request';
  static String joinAcceptedRow(String title) => 'You are in $title';
  static const String joinAcceptedLine = 'Say hello in the group chat';
  static const String joinDeclinedRow = 'Request not accepted';
  static String joinDeclinedLine(String title) => 'Your request for $title was not accepted this time';
  static String planInviteRow(String first, String title) => '$first invited you to $title';
  static const String planInviteLine = 'Accept or decline';
  static String joinedRow(String first, String title) => '$first joined $title';
  static String linkJoinedRow(String first, String title) => '$first joined $title with your link';
  static const String goingNowLine = 'Open it to see who is going';
  static String removedRow(String title) => 'You are no longer in $title';
  static const String removedLine = 'The owner removed you from this plan';
  static String updatedRow(String title) => '$title was updated';
  static const String updatedLine = 'Open it to see what is new';
  static String cancelledRow(String title) => '$title was cancelled';
  static const String cancelledLine = 'The owner cancelled this plan';
  static const String hiddenRow = 'A plan is no longer available';
  static const String hiddenLine = 'It was removed after a review';
  static String nearbyRow(String first) => '$first posted a plan near you';
  static const String nearbyLine = 'Open it to have a look';
  static String friendTripRow(String first) => 'New trip from $first';
  static String friendTripLine(String first, String? place) => place == null ? '$first is planning a trip.' : '$first is planning a trip to $place.';
  static String friendEventRow(String first) => 'New event from $first';
  static String friendEventLine(String first, String? title) => title == null ? '$first created an event.' : '$first created an event: $title.';
  static String friendRideRow(String first) => 'New ride from $first';
  static String friendRideLine(String first, String? place) =>
      place == null ? '$first is planning a new bike ride.' : '$first is planning a bike ride to $place.';
  static const String lockedRow = 'Some plans are locked';
  static const String lockedLine = 'Subscribe again to unlock them, or delete some';
  static const String startsRow = 'Your plan starts soon';
  static const String startsLine = 'Check who is going and say hello';
  static String requestsTitle(String? actor, int count) {
    final what = count == 1 ? 'an expense' : '$count expenses';
    if (actor != null) return '$actor sent $what to check';
    return count == 1 ? '1 expense to check' : '$count expenses to check';
  }

  static String requestsBody(String trip) => '$trip. Accept or reject them.';

  static const String expensesRow = 'Trip expenses changed';
  static const String expensesLine = 'Open expenses to see the update';

  static const String profileViewsTitle = 'Your profile is getting noticed';
  static String profileViewsBody(int n) => n == 1 ? '1 traveller viewed your profile yesterday.' : '$n travellers viewed your profile yesterday.';
  static const String friendsWaitingTitle = 'Friend requests are waiting';
  static String friendsWaitingBody(int n) => n == 1 ? '1 person is waiting for your reply.' : '$n people are waiting for your reply.';
  static const String seatsFullTitle = 'Seats are full';
  static String seatsFullBody(String title) => '$title has no seats left. Your join request has been closed.';
  static const String aPlanStart = 'A plan';
  static const String anEventStart = 'An event';
  static const String aRideStart = 'A bike ride';

  static const String friendRequestKind = 'Friend request';
  static String wantsToJoin(String title) => 'Wants to join $title';
  static String invitedYouTo(String title) => 'Invited you to $title';
  static const String friendAccepted = 'You are now friends';
}
