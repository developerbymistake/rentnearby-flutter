import '../../buddy/shared/buddy_json.dart';
import '../../outings/models/outing_models.dart';

enum FriendStateKind {
  none('none'),
  requested('requested'),
  received('received'),
  friends('friends'),
  cooldown('cooldown'),
  self('self');

  const FriendStateKind(this.wire);

  final String wire;

  static FriendStateKind parse(Object? raw) => FriendStateKind.values.firstWhere((v) => v.wire == raw, orElse: () => FriendStateKind.none);
}

/// `FriendStateDto`.
class FriendState {
  const FriendState({required this.state, this.requestId, this.availableAt});

  final FriendStateKind state;
  final String? requestId;
  final DateTime? availableAt;

  static const FriendState none = FriendState(state: FriendStateKind.none);

  bool get isFriend => state == FriendStateKind.friends;

  FriendState copyWith({FriendStateKind? state, String? requestId, DateTime? availableAt}) =>
      FriendState(state: state ?? this.state, requestId: requestId ?? this.requestId, availableAt: availableAt ?? this.availableAt);

  factory FriendState.fromJson(Map<String, dynamic> j) => FriendState(
        state: FriendStateKind.parse(j['state']),
        requestId: BuddyJson.strOrNull(j['requestId']),
        availableAt: BuddyJson.time(j['availableAt']),
      );

  @override
  bool operator ==(Object other) => other is FriendState && other.state == state && other.requestId == requestId && other.availableAt == availableAt;

  @override
  int get hashCode => Object.hash(state, requestId, availableAt);
}

/// `FriendQuotaDto` (`GET /friends/quota`); `max` = the key SeekerFriendRequestsPerDay.
class FriendQuota {
  const FriendQuota({
    required this.used,
    required this.max,
    this.availableAt,
    this.waiting = 0,
    this.waitingMax = 0,
    this.waitingFreesAt,
    this.canUpgrade = false,
    this.heldUntil,
    this.serverNow,
  });

  final int used;
  final int max;
  final DateTime? availableAt;
  final int waiting;
  final int waitingMax;
  final DateTime? waitingFreesAt;
  final bool canUpgrade;
  final DateTime? heldUntil;
  final DateTime? serverNow;

  bool get dailyReached => used >= max;
  bool get waitingReached => waitingMax > 0 && waiting >= waitingMax;

  /// Server time minus device time, so countdowns run on the server clock.
  Duration skewFrom(DateTime deviceNow) => serverNow == null ? Duration.zero : serverNow!.difference(deviceNow.toUtc());

  factory FriendQuota.fromJson(Map<String, dynamic> j) => FriendQuota(
        used: BuddyJson.integer(j['used']),
        max: BuddyJson.integer(j['max']),
        availableAt: BuddyJson.time(j['availableAt']),
        waiting: BuddyJson.integer(j['waiting']),
        waitingMax: BuddyJson.integer(j['waitingMax']),
        waitingFreesAt: BuddyJson.time(j['waitingFreesAt']),
        canUpgrade: BuddyJson.boolean(j['canUpgrade']),
        heldUntil: BuddyJson.time(j['heldUntil']),
        serverNow: BuddyJson.time(j['serverNow']),
      );
}

class FriendItem {
  const FriendItem({required this.person, this.since});

  final PersonLite person;
  final DateTime? since;

  factory FriendItem.fromJson(Map<String, dynamic> j) => FriendItem(person: PersonLite.fromJson(BuddyJson.map(j['person'])), since: BuddyJson.time(j['since']));
}

class ReceivedFriendRequest {
  const ReceivedFriendRequest({required this.requestId, required this.person, this.createdAt});

  final String requestId;
  final PersonLite person;
  final DateTime? createdAt;

  factory ReceivedFriendRequest.fromJson(Map<String, dynamic> j) => ReceivedFriendRequest(
        requestId: BuddyJson.str(j['requestId']),
        person: PersonLite.fromJson(BuddyJson.map(j['person'])),
        createdAt: BuddyJson.time(j['createdAt']),
      );
}

class SentFriendRequest {
  const SentFriendRequest({required this.requestId, required this.person, required this.state, this.createdAt, this.expiresAt, this.canCancel = false});

  final String requestId;
  final PersonLite person;
  final String state;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final bool canCancel;

  factory SentFriendRequest.fromJson(Map<String, dynamic> j) => SentFriendRequest(
        requestId: BuddyJson.str(j['requestId']),
        person: PersonLite.fromJson(BuddyJson.map(j['person'])),
        state: BuddyJson.str(j['state']),
        createdAt: BuddyJson.time(j['createdAt']),
        expiresAt: BuddyJson.time(j['expiresAt']),
        canCancel: BuddyJson.boolean(j['canCancel']),
      );
}

class FriendRequestCreated {
  const FriendRequestCreated({required this.requestId, required this.state, this.expiresAt});

  final String requestId;
  final String state;
  final DateTime? expiresAt;

  factory FriendRequestCreated.fromJson(Map<String, dynamic> j) =>
      FriendRequestCreated(requestId: BuddyJson.str(j['requestId']), state: BuddyJson.str(j['state']), expiresAt: BuddyJson.time(j['expiresAt']));
}

/// `FriendRequestAcceptedDto` / `FriendAcceptDto`: the new friend.
class FriendAccepted {
  const FriendAccepted({required this.friend});

  final PersonLite friend;

  factory FriendAccepted.fromJson(Map<String, dynamic> j) => FriendAccepted(friend: PersonLite.fromJson(BuddyJson.map(j['friend'])));
}

/// `POST /friends/find` (username or QR).
class FoundPerson {
  const FoundPerson({required this.person, required this.friend});

  final PersonLite person;
  final FriendState friend;

  static FoundPerson? fromResponse(Map<String, dynamic> j) {
    if (!BuddyJson.boolean(j['found'], j['person'] != null)) return null;
    final p = BuddyJson.mapOrNull(j['person']);
    if (p == null) return null;
    return FoundPerson(person: PersonLite.fromJson(BuddyJson.map(p['person'])), friend: FriendState.fromJson(BuddyJson.map(p['friend'])));
  }
}

enum FriendRequestSource {
  search('search'),
  qr('qr'),
  profile('profile'),
  plan('plan');

  const FriendRequestSource(this.wire);

  final String wire;
}

enum FriendRequestBox {
  received('received'),
  sent('sent');

  const FriendRequestBox(this.wire);

  final String wire;
}

/// Data of `FriendDailyLimit` / `FriendWaitingLimit` / `FriendResendCooldown` / `FriendLimit`.
class FriendLimitData {
  const FriendLimitData({this.used = 0, this.max = 0, this.waiting = 0, this.availableAt, this.serverNow, this.canUpgrade = false});

  final int used;
  final int max;
  final int waiting;
  final DateTime? availableAt;
  final DateTime? serverNow;
  final bool canUpgrade;

  factory FriendLimitData.fromJson(Map<String, dynamic> j) => FriendLimitData(
        used: BuddyJson.integer(j['used']),
        max: BuddyJson.integer(j['max']),
        waiting: BuddyJson.integer(j['waiting']),
        availableAt: BuddyJson.time(j['availableAt']),
        serverNow: BuddyJson.time(j['serverNow']),
        canUpgrade: BuddyJson.boolean(j['canUpgrade']),
      );
}
