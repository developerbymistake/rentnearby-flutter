import '../../shared/buddy_json.dart';
import '../../shared/models/person_models.dart';

class TravellerDot {
  const TravellerDot({required this.userId, required this.initial, required this.name, this.photoUrl});

  final String userId;
  final String initial;
  final String name;
  final String? photoUrl;

  factory TravellerDot.fromJson(Map<String, dynamic> j) => TravellerDot(
        userId: BuddyJson.str(j['userId']),
        initial: BuddyJson.str(j['initial']),
        name: BuddyJson.str(j['name']),
        photoUrl: BuddyJson.photo(j['photoUrl']),
      );

  Map<String, dynamic> toJson() => {'userId': userId, 'initial': initial, 'name': name, 'photoUrl': photoUrl};
}

class TripExpenseCard {
  const TripExpenseCard({this.hasExpenses = false, this.spent = 0, this.myShare = 0, this.dayToday, this.openPayments = 0, this.settled = true});

  final bool hasExpenses;
  final int spent;
  final int myShare;
  final int? dayToday;
  final int openPayments;
  final bool settled;

  static const TripExpenseCard none = TripExpenseCard();

  factory TripExpenseCard.fromJson(Map<String, dynamic> j) => TripExpenseCard(
        hasExpenses: BuddyJson.boolean(j['hasExpenses']),
        spent: BuddyJson.integer(j['spent']),
        myShare: BuddyJson.integer(j['myShare']),
        dayToday: BuddyJson.intOrNull(j['dayToday']),
        openPayments: BuddyJson.integer(j['openPayments']),
        settled: BuddyJson.boolean(j['settled'], true),
      );

  Map<String, dynamic> toJson() => {
        'hasExpenses': hasExpenses,
        'spent': spent,
        'myShare': myShare,
        'dayToday': dayToday,
        'openPayments': openPayments,
        'settled': settled,
      };
}

class TripSharingBlock {
  const TripSharingBlock({
    required this.travellerCount,
    required this.viewerCount,
    required this.pendingInvites,
    required this.firstTravellers,
    required this.expenses,
  });

  final int travellerCount;
  final int viewerCount;
  final int pendingInvites;
  final List<TravellerDot> firstTravellers;
  final TripExpenseCard expenses;

  bool get isShared => viewerCount > 0;

  // Safe default for a trip the user owns while the server block is unknown (D-02).
  factory TripSharingBlock.ownerAlone({required String userId, required String ownerName}) {
    final name = ownerName.trim();
    return TripSharingBlock(
      travellerCount: 1,
      viewerCount: 0,
      pendingInvites: 0,
      firstTravellers: [TravellerDot(userId: userId, initial: name.isEmpty ? '' : name.substring(0, 1).toUpperCase(), name: name)],
      expenses: TripExpenseCard.none,
    );
  }

  factory TripSharingBlock.fromJson(Map<String, dynamic> j) => TripSharingBlock(
        travellerCount: BuddyJson.integer(j['travellerCount'], 1),
        viewerCount: BuddyJson.integer(j['viewerCount']),
        pendingInvites: BuddyJson.integer(j['pendingInvites']),
        firstTravellers: BuddyJson.list(j['firstTravellers'], TravellerDot.fromJson),
        expenses: TripExpenseCard.fromJson(BuddyJson.map(j['expenses'])),
      );

  Map<String, dynamic> toJson() => {
        'travellerCount': travellerCount,
        'viewerCount': viewerCount,
        'pendingInvites': pendingInvites,
        'firstTravellers': [for (final t in firstTravellers) t.toJson()],
        'expenses': expenses.toJson(),
      };
}

class OpenPaymentLine {
  const OpenPaymentLine({required this.from, required this.to, required this.amount, required this.state});

  final MoneyPerson from;
  final MoneyPerson to;
  final int amount;
  final String state;

  factory OpenPaymentLine.fromJson(Map<String, dynamic> j) => OpenPaymentLine(
        from: MoneyPerson.fromJson(BuddyJson.map(j['from'])),
        to: MoneyPerson.fromJson(BuddyJson.map(j['to'])),
        amount: BuddyJson.integer(j['amount']),
        state: BuddyJson.str(j['state'], 'Open'),
      );

  static List<OpenPaymentLine> fromRefusal(Map<String, dynamic> data) => BuddyJson.list(data['openPayments'], OpenPaymentLine.fromJson);
}
