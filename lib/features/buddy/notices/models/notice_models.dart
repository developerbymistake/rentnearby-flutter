import '../../shared/buddy_json.dart';

abstract final class NoticeKinds {
  static const String friendRequest = 'FriendRequest';
  static const String friendAccepted = 'FriendAccepted';
  static const String planInvite = 'PlanInvite';
  static const String planJoined = 'PlanJoined';
  static const String memberRemoved = 'MemberRemoved';
  static const String planUpdated = 'PlanUpdated';
  static const String planDeleted = 'PlanDeleted';
  static const String planHidden = 'PlanHidden';
  static const String linkJoined = 'LinkJoined';
  static const String friendJoined = 'FriendJoined';
  static const String paymentSaidPaid = 'PaymentSaidPaid';
  static const String settleReminder = 'SettleReminder';
  static const String paymentNotReceived = 'PaymentNotReceived';
  static const String expensesChanged = 'ExpensesChanged';
  static const String expenseAdded = 'ExpenseAdded';
  static const String shareChanged = 'ShareChanged';
  static const String expenseRequests = 'ExpenseRequests';
  static const String joinRequest = 'JoinRequest';
  static const String joinAccepted = 'JoinAccepted';
  static const String joinDeclined = 'JoinDeclined';
  static const String nearbyPosted = 'NearbyPosted';
  static const String planLimitsChanged = 'PlanLimitsChanged';
  static const String plansStarting = 'PlansStarting';
  static const String profileViewsDaily = 'ProfileViewsDaily';
  static const String friendReqWaiting = 'FriendReqWaiting';
  static const String joinSeatsFull = 'JoinSeatsFull';
  static const String friendPosted = 'FriendPosted';

  static const List<String> nudges = [profileViewsDaily, friendReqWaiting, joinSeatsFull];

  static const List<String> social = [joinRequest, joinAccepted, joinDeclined, nearbyPosted, planHidden, linkJoined, friendJoined, friendPosted];

  static const List<String> money = [paymentSaidPaid, settleReminder, paymentNotReceived, expensesChanged, expenseAdded, shareChanged, expenseRequests];

  static const List<String> all = [
    friendRequest,
    friendAccepted,
    planInvite,
    planJoined,
    memberRemoved,
    planUpdated,
    planDeleted,
    ...money,
    ...social,
  ];

  static bool known(String kind) => all.contains(kind) || nudges.contains(kind);
}

class Notice {
  const Notice({
    required this.id,
    required this.kind,
    this.tripId,
    this.tripTitle,
    this.tripCity,
    this.actorUserId,
    this.actorName,
    this.refId,
    this.amount,
    this.refTitle,
    this.travellers,
    required this.count,
    this.createdAt,
    this.updatedAt,
    required this.isRead,
    this.route,
    this.args = const {},
    this.actorPhotoUrl,
    this.actorUsername,
    this.preview,
  });

  final String id;
  final String kind;
  final String? tripId;
  final String? tripTitle;
  final String? tripCity;
  final String? actorUserId;
  final String? actorName;
  final String? refId;
  final int? amount;
  final String? refTitle;
  final int? travellers;
  final int count;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool isRead;
  final String? route;
  final Map<String, dynamic> args;
  final String? actorPhotoUrl;
  final String? actorUsername;
  final String? preview;

  bool get isKnown => NoticeKinds.known(kind);

  Notice markedRead() => Notice(
        id: id,
        kind: kind,
        tripId: tripId,
        tripTitle: tripTitle,
        tripCity: tripCity,
        actorUserId: actorUserId,
        actorName: actorName,
        refId: refId,
        amount: amount,
        refTitle: refTitle,
        travellers: travellers,
        count: count,
        createdAt: createdAt,
        updatedAt: updatedAt,
        isRead: true,
        route: route,
        args: args,
        actorPhotoUrl: actorPhotoUrl,
        actorUsername: actorUsername,
        preview: preview,
      );

  factory Notice.fromJson(Map<String, dynamic> j) => Notice(
        id: BuddyJson.str(j['id']),
        kind: BuddyJson.str(j['kind']),
        tripId: BuddyJson.strOrNull(j['tripId']),
        tripTitle: BuddyJson.strOrNull(j['tripTitle']),
        tripCity: BuddyJson.strOrNull(j['tripCity']),
        actorUserId: BuddyJson.strOrNull(j['actorUserId']),
        actorName: BuddyJson.strOrNull(j['actorName']),
        refId: BuddyJson.strOrNull(j['refId']),
        amount: BuddyJson.intOrNull(j['amount']),
        refTitle: BuddyJson.strOrNull(j['refTitle']),
        travellers: BuddyJson.intOrNull(j['travellers']),
        count: BuddyJson.integer(j['count'], 1),
        createdAt: BuddyJson.time(j['createdAt']),
        updatedAt: BuddyJson.time(j['updatedAt']),
        isRead: BuddyJson.boolean(j['isRead']),
        route: BuddyJson.strOrNull(j['route']),
        args: BuddyJson.map(j['args']),
        actorPhotoUrl: BuddyJson.photo(j['actorPhotoUrl']),
        actorUsername: BuddyJson.strOrNull(j['actorUsername']),
        preview: BuddyJson.strOrNull(j['preview']),
      );
}

class NoticePage {
  const NoticePage({required this.items, this.nextCursor, required this.unread});

  final List<Notice> items;
  final String? nextCursor;
  final int unread;

  factory NoticePage.fromJson(Map<String, dynamic> j) => NoticePage(
        items: BuddyJson.list(j['items'], Notice.fromJson),
        nextCursor: BuddyJson.strOrNull(j['nextCursor']),
        unread: BuddyJson.integer(j['unread']),
      );
}

class UnreadCount {
  const UnreadCount({required this.count, required this.notices, required this.total});

  final int count;
  final int notices;
  final int total;

  factory UnreadCount.fromJson(Map<String, dynamic> j) {
    final count = BuddyJson.integer(j['count']);
    final notices = BuddyJson.integer(j['notices']);
    return UnreadCount(count: count, notices: notices, total: BuddyJson.intOrNull(j['total']) ?? count + notices);
  }
}
