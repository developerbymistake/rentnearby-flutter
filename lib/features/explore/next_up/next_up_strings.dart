import '../../../utils/money_format.dart';

abstract final class NextUpStrings {
  static const String stay = 'Stay';
  static const String taxi = 'Taxi';
  static const String joinRequests = 'Join requests';
  static const String groupChat = 'Group chat';
  static const String expenses = 'Expenses';

  static const String find = 'Find';
  static const String request = 'Request';
  static const String view = 'View';
  static const String booked = 'Booked';
  static const String review = 'Review';
  static const String open = 'Open';
  static const String add = 'Add';
  static const String settleUp = 'Settle up';

  static const String ready = 'ready';
  static const String needsYou = 'needs you';
  static const String nextStep = 'Next step';
  static const String localTaxi = 'Local taxi';
  static const String fold = 'Fold';
  static const String unfold = 'Unfold';

  static const String notPicked = 'Not picked yet';
  static const String waitingReply = 'Waiting for reply';
  static const String replyReceived = 'Reply received';
  static const String ownRoom = 'Your own room';
  static const String ownRide = 'Your own ride';
  static const String addSpend = 'Add what you spend';
  static const String seeShare = 'See your share';
  static const String confirmPayments = 'Confirm payments you got';

  static const String today = 'Today';
  static const String tomorrow = 'Tomorrow';
  static const String youJoined = 'You joined';
  static const String ended = 'ended';
  static const String stayAndTaxiBooked = 'Stay and taxi booked';
  static const String taxiBooked = 'Taxi booked';
  static const String stayBooked = 'Stay booked';

  static String inDays(int n) => n == 1 ? tomorrow : 'In $n days';
  static String dayOf(int day, int total) => 'Day $day of $total';
  static String bookedBy(String? name) => name == null || name.trim().isEmpty ? booked : '${name.trim()} · booked';
  static String stayIn(String city) => city.trim().isEmpty ? stay : 'Stay in ${city.trim()}';
  static String nextUp(String title) => 'Next: $title';
  static String stepsDone(int total) => total == 1 ? 'step done' : 'steps done';
  static String stepsCount(int done, int total) => '$done of $total';
  static String waiting(int n) => '$n waiting';
  static String going(int n) => '$n going';

  static String youOwe(String? name, int amount) => name == null ? 'You owe ${Money.exact(amount)}' : 'You owe $name ${Money.exact(amount)}';

  static String owesYou(String? name, int people, int amount) {
    if (name != null) return '$name owes you ${Money.exact(amount)}';
    return people == 1 ? '1 person owes you ${Money.exact(amount)}' : '$people people owe you ${Money.exact(amount)}';
  }
}
