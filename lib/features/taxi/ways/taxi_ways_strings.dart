import '../../../models/browse_item.dart';
import '../../trip/utils/trip_format.dart';
import '../taxi_option_sets.dart';

class TaxiWaysStrings {
  static const String title = 'Taxi ways';
  static const String arrangeMyself = 'I will arrange it myself';
  static const String skipThis = 'Skip this';
  static String subtitle(String from, String to) => '$from to $to';
  static const String directHeader = 'Taxis for this ride';
  static const String estimateShort = 'estimate';
  static const String onTheWayHeader = 'On the way';
  static const String onTheWayBody = 'Estimated. Driver confirms the fare.';
  static String going(String from, String to) => 'Going $from to $to, passes through your stretch';
  static String dateChip(DateTime d) => TripFormat.shortDate(d);
  static String peopleChip(int n) => '$n people';
  static String people(int n) => n == 1 ? '1 person' : '$n people';
  static const String today = 'Today';
  static const String tomorrow = 'Tomorrow';
  static const String fromMyLocation = 'my location';
  static const String fromLabel = 'FROM';
  static const String toLabel = 'TO';
  static const String fromMyLocationLabel = 'FROM · MY LOCATION';

  static const String sortLabel = 'Sort';
  static const String fewestCars = 'Fewest cars';
  static const String lowestPrice = 'Lowest price';

  static const String bestWay = 'BEST WAY';
  static const String bestDriverReason = '1 car, all the way';
  static const String bestBasedHereReason = '1 car, based here';
  static String orPlaces(List<String> places) => places.join(' or ');
  static String bestPlanReason(int changes, int total) =>
      '$changes ${changes == 1 ? 'change' : 'changes'}, about ${BrowseItem.inr(total)}';
  static const String noDirect2 = 'No driver goes all the way. The best way is 2 cars.';
  static const String noDirect3 = 'No driver goes all the way, and no 2-car plan exists. This needs 3 cars.';
  static String orInCars(int n) => 'Or in $n cars';
  static String cheaperOneChange(String place) => 'cheaper, one change at $place';
  static String planName(int index) => 'Plan ${String.fromCharCode(65 + index.clamp(0, 25))}';
  static String carsAbout(int n, int total) => '$n cars · about ${BrowseItem.inr(total)}';
  static String carsChangesAbout(int n, int changes, int total) =>
      '$n cars · $changes ${changes == 1 ? 'change' : 'changes'} · about ${BrowseItem.inr(total)}';
  static const String oneCar = '1 car';
  static String carsCount(int n) => n <= 1 ? oneCar : '$n cars';
  static String oneCarTotal(int total) => '$oneCar · ${BrowseItem.inr(total)}';
  static const String changeCar = 'change car';
  static const String openJourney = 'Open journey';
  static String moreDrivers(int n) => '+$n more';
  static String otherDrivers(int n) => n == 1 ? '1 other driver' : '$n other drivers';
  static const String basedHere = 'based here';
  static const String repliesInApp = 'replies in app';

  static const String yourJourney = 'Your journey';
  static const String youStart = 'You start';
  static const String youArrive = 'You arrive';
  static const String changeCarHere = 'Change car here';
  static const String meetNext = 'Meet the next driver here';
  static const String viewOnRoad = 'View on road';
  static const String onTheRoad = 'On the road';
  static const String listedFares = 'Listed fares. Each driver confirms his own.';
  static String carOf(int i, int n) => 'Car $i of $n';
  static String comesFrom(String place) => 'Comes from $place with another driver';

  static const String payLine = 'Pay each driver directly. Bakhli does not take or hold payment.';
  static const String call = 'Call';
  static String callName(String name) => 'Call $name';
  static String whatsAppName(String name) => 'WhatsApp $name';
  static String toPlace(String to) => to.isEmpty ? '' : 'to $to';
  static const String faresNote = 'Fares are listed by drivers. Nobody is booked from this screen.';
  static const String whatsApp = 'WhatsApp';

  static const String changeDriver = 'Change driver';
  static String driversOn(String from, String to, int n) => '$from to $to · $n drivers';
  static const String seats6 = '6+ seats';
  static const String suv = 'SUV';
  static String bestFitFirst(int people, int shown, int total) =>
      'Best fit for $people people first. Showing $shown of $total';
  static const String current = 'current';
  static const String lowestTag = 'lowest price';
  static String showMore(int n) => 'Show $n more';
  static String showingCount(int shown, int total) => 'Showing $shown of $total';
  static String seatsCount(int n) => '${TaxiOptionSets.seatsLabel(n)} seats';
  static const String noDriversMatch = 'No driver matches';
  static const String noDriversMatchBody = 'Try removing a filter';

  static String atPlace(String city) => 'At $city';
  static String localTaxis(int n) => 'Local taxis · $n';
  static const localTaxisTitle = 'Local taxis';
  static String noLocalTaxis(String city) => 'No local taxis listed in $city yet';
  static String noStays(String city) => 'No stays listed in $city yet';
  static const String localTag = 'Local';
  static String perDay(int x) => '${BrowseItem.inr(x)} / day';
  static const String viewAndCall = 'View & call';
  static String stayIn(String city) => 'Stay in $city';
  static String staysCount(int n, DateTime date) => '$n stays · ${TripFormat.shortDate(date)}';
  static String perNight(int x) => '${BrowseItem.inr(x)} / night';
  static String reachBy(String place) => 'Reach $place by train or bus';
  static const String reachBody = 'Drivers start from there';
  static const String waysAbove = '↑ the ways to go are above';

  static const String entryTitle = 'Every way to go';
  static String entryBody(String to) => 'In 1, 2 or 3 cars, local taxis and stays at $to';
  static const String entryEmptyTitle = 'No driver goes all the way';
  static const String entryEmptyBody = 'See 2 or 3-car plans';

  static const String offlineTitle = "You're offline";
  static const String offlineBody = 'Check your connection and try again';
  static const String loadFailed = "Couldn't load ways to go";
  static const String retry = 'Retry';
  static const String noWays = 'No way found yet';
  static String noWaysBody(String to) => 'No driver reaches $to from here yet';

  static const String taxisOff = 'Taxis are not available right now';
}
