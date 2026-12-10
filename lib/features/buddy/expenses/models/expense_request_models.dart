import '../../shared/buddy_json.dart';
import 'expense_models.dart';

abstract final class ExpenseRequestStatus {
  static const String waiting = 'Waiting';
  static const String accepted = 'Accepted';
  static const String rejected = 'Rejected';
  static const String withdrawn = 'Withdrawn';
}

class ExpenseMatch {
  const ExpenseMatch({required this.title, required this.amount, required this.dayNumber, this.paidByUserId});

  final String title;
  final int amount;
  final int dayNumber;
  final String? paidByUserId;

  factory ExpenseMatch.fromJson(Map<String, dynamic> j) => ExpenseMatch(
        title: BuddyJson.str(j['title']),
        amount: BuddyJson.integer(j['amount']),
        dayNumber: BuddyJson.integer(j['dayNumber'], 1),
        paidByUserId: BuddyJson.strOrNull(j['paidByUserId']),
      );
}

class ExpenseRequest {
  const ExpenseRequest({
    required this.id,
    required this.requesterId,
    required this.requesterName,
    required this.title,
    required this.category,
    required this.amount,
    required this.dayNumber,
    required this.sharedBy,
    required this.status,
    this.reason,
    this.possibleDuplicate = false,
    this.duplicate,
    this.createdAt,
  });

  final String id;
  final String requesterId;
  final String requesterName;
  final String title;
  final String category;
  final int amount;
  final int dayNumber;
  final int sharedBy;
  final String status;
  final String? reason;
  final bool possibleDuplicate;
  final ExpenseMatch? duplicate;
  final DateTime? createdAt;

  bool get isRejected => status == ExpenseRequestStatus.rejected;

  factory ExpenseRequest.fromJson(Map<String, dynamic> j) {
    final match = BuddyJson.mapOrNull(j['duplicate']);
    return ExpenseRequest(
      id: BuddyJson.str(j['id']),
      requesterId: BuddyJson.str(j['requesterId']),
      requesterName: BuddyJson.str(j['requesterName']),
      title: BuddyJson.str(j['title']),
      category: ExpenseCategory.of(j['category']),
      amount: BuddyJson.integer(j['amount']),
      dayNumber: BuddyJson.integer(j['dayNumber'], 1),
      sharedBy: BuddyJson.integer(j['sharedBy']),
      status: BuddyJson.str(j['status'], ExpenseRequestStatus.waiting),
      reason: BuddyJson.strOrNull(j['reason']),
      possibleDuplicate: BuddyJson.boolean(j['possibleDuplicate']),
      duplicate: match == null ? null : ExpenseMatch.fromJson(match),
      createdAt: BuddyJson.time(j['createdAt']),
    );
  }
}

class ExpenseRequestList {
  const ExpenseRequestList({required this.tripId, required this.tripTitle, required this.ownerName, required this.isOwner, required this.items});

  final String tripId;
  final String tripTitle;
  final String ownerName;
  final bool isOwner;
  final List<ExpenseRequest> items;

  factory ExpenseRequestList.fromJson(Map<String, dynamic> j) => ExpenseRequestList(
        tripId: BuddyJson.str(j['tripId']),
        tripTitle: BuddyJson.str(j['tripTitle']),
        ownerName: BuddyJson.str(j['ownerName']),
        isOwner: BuddyJson.boolean(j['isOwner']),
        items: BuddyJson.list(j['items'], ExpenseRequest.fromJson),
      );
}

class ExpenseRequestWrite {
  const ExpenseRequestWrite({
    required this.opId,
    required this.amount,
    required this.title,
    required this.category,
    required this.dayNumber,
    required this.splitMode,
    this.sharers = const [],
    this.shares = const [],
    this.note,
    this.allowDuplicate = false,
  });

  final String opId;
  final int amount;
  final String title;
  final String category;
  final int dayNumber;
  final String splitMode;
  final List<String> sharers;
  final List<ExpenseShare> shares;
  final String? note;
  final bool allowDuplicate;

  Map<String, dynamic> toJson() => {
        'opId': opId,
        'amount': amount,
        'title': title,
        'category': category,
        'dayNumber': dayNumber,
        'splitMode': splitMode,
        'sharers': sharers,
        'shares': [for (final s in shares) s.toJson()],
        'note': note,
        'allowDuplicate': allowDuplicate,
      };
}
