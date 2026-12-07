import '../../rides/ride_strings.dart';
import '../models/outing_models.dart';

// Page words that are drawn in the mock but not in OutingStrings (frames 10b, E11, X1, D1, D2, F1, T1, P12).
abstract final class OutingPageStrings {
  static const String optional = 'optional';
  static String addToYour(OutingKind k) => switch (k) {
        OutingKind.plan => 'Add to your trip',
        OutingKind.event => 'Add to your event',
        OutingKind.ride => RideStrings.addToYourRide,
      };
  static const String stay = 'Stay';
  static const String taxi = 'Taxi';
  static const String requests = 'Join requests';
  static const String noRequestsYet = 'No requests yet';
  static const String moreOptions = 'More options';
  static const String openMap = 'Open in maps';
  static String placeRow(int n, String name, String category) => category.isEmpty ? '$n. $name' : '$n. $name, $category';
  static const String dragHandle = 'Drag to reorder';
  static const String locked = 'Locked';
  static const String otherCityEvents = 'Events in other districts';
  static const String changeCity = 'Change city';
  static const String myTrips = 'My trips';
  static const String addPlaces = 'Add places';
  static const String addShort = 'Add';
  static const String place = 'Place';
  static const String noExpenses = 'No expenses yet.';
  static const String travelModeSub = 'Browse events in any district with Plus';
  static const String callDriver = 'Call a driver yourself';
  static const String view = 'View';
  static const String viewExpenses = 'View expenses';
  static const String settleUp = 'Settle up';
  static const String summary = 'Summary';
  static const String allSettled = 'All settled.';
  static const String waitingConfirm = 'Waiting for them to confirm your payment.';
  static const String confirmPayments = 'Confirm payments you got';
  static String youOwe(String? name, String amount) => name == null ? 'You owe $amount' : 'You owe $name $amount';
  static String owesYou(String? name, int people, String amount) {
    if (name != null) return '$name owes you $amount';
    return people == 1 ? '1 person owes you $amount' : '$people people owe you $amount';
  }
}
