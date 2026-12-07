import '../buddy/shared/buddy_json.dart';
import '../owner_core/plan/plan_card_state.dart';

enum ItemKind {
  plan('plan'),
  event('event'),
  ride('ride');

  const ItemKind(this.wire);

  final String wire;

  static ItemKind parse(Object? raw) => switch (raw) {
        'event' => ItemKind.event,
        'ride' => ItemKind.ride,
        _ => ItemKind.plan,
      };

  /// Event or ride: one start instant (`eventAt`).
  bool get isTimed => this != ItemKind.plan;

  /// Plan or ride: an Atlas destination (+ spot), places, stay and expenses.
  bool get hasDestination => this != ItemKind.event;
}

enum ItemLockReason {
  plan('plan'),
  overLimit('overLimit');

  const ItemLockReason(this.wire);

  final String wire;

  static ItemLockReason? parse(Object? raw) => switch (raw) {
        'plan' => ItemLockReason.plan,
        'overLimit' => ItemLockReason.overLimit,
        _ => null,
      };
}

/// One kind's numbers from `/social/me.limits.plans` / `.events` / `.rides`; refusal rule `used >= limit` (used = open items).
class KindLimit {
  const KindLimit({required this.limit, required this.used, this.locked = 0, this.freeLimit = 0, this.paidLimit = 0});

  final int limit;
  final int used;
  final int locked;
  final int freeLimit;
  final int paidLimit;

  bool get reached => used >= limit;
  int get left => used >= limit ? 0 : limit - used;

  static const KindLimit zero = KindLimit(limit: 0, used: 0);

  factory KindLimit.fromJson(Map<String, dynamic>? j) => j == null
      ? zero
      : KindLimit(
          limit: BuddyJson.integer(j['limit']),
          used: BuddyJson.integer(j['used']),
          locked: BuddyJson.integer(j['locked']),
          freeLimit: BuddyJson.integer(j['freeLimit']),
          paidLimit: BuddyJson.integer(j['paidLimit']),
        );

  Map<String, dynamic> toJson() => {'limit': limit, 'used': used, 'locked': locked, 'freeLimit': freeLimit, 'paidLimit': paidLimit};
}

/// `/social/me.limits` (the one source of numbers and planState for the app; the gate never calls another route).
class SeekerItemLimits {
  const SeekerItemLimits({
    required this.plans,
    required this.events,
    required this.joinRequests,
    required this.planStateWire,
    this.rides = KindLimit.zero,
    this.genderOnlyTrips = false,
    this.womenOnlyOpen = false,
    this.nearMe = false,
    this.travelMode = false,
    this.profileViews = false,
    this.groupChat = false,
    this.peopleSearch = false,
    this.canUpgrade = false,
  });

  final KindLimit plans;
  final KindLimit events;
  final KindLimit rides;
  final KindLimit joinRequests;
  final String planStateWire;
  final bool genderOnlyTrips;
  final bool womenOnlyOpen;
  final bool nearMe;
  final bool travelMode;
  final bool profileViews;
  final bool groupChat;
  final bool peopleSearch;
  final bool canUpgrade;

  PlanCardState get planState => PlanCardStates.parse(planStateWire);

  KindLimit of(ItemKind kind) => switch (kind) {
        ItemKind.plan => plans,
        ItemKind.event => events,
        ItemKind.ride => rides,
      };

  bool reached(ItemKind kind) => of(kind).reached;

  int get lockedTotal => plans.locked + events.locked + rides.locked;

  static const SeekerItemLimits unknown = SeekerItemLimits(plans: KindLimit.zero, events: KindLimit.zero, joinRequests: KindLimit.zero, planStateWire: '');

  bool get isUnknown => identical(this, unknown);

  factory SeekerItemLimits.fromJson(Map<String, dynamic>? j) {
    if (j == null) return unknown;
    return SeekerItemLimits(
      plans: KindLimit.fromJson(BuddyJson.mapOrNull(j['plans'])),
      events: KindLimit.fromJson(BuddyJson.mapOrNull(j['events'])),
      rides: KindLimit.fromJson(BuddyJson.mapOrNull(j['rides'])),
      joinRequests: KindLimit.fromJson(BuddyJson.mapOrNull(j['joinRequests'])),
      planStateWire: BuddyJson.str(j['planState']),
      genderOnlyTrips: BuddyJson.boolean(j['genderOnlyTrips']),
      womenOnlyOpen: BuddyJson.boolean(j['womenOnlyOpen']),
      nearMe: BuddyJson.boolean(j['nearMe']),
      travelMode: BuddyJson.boolean(j['travelMode']),
      profileViews: BuddyJson.boolean(j['profileViews']),
      groupChat: BuddyJson.boolean(j['groupChat']),
      peopleSearch: BuddyJson.boolean(j['peopleSearch']),
      canUpgrade: BuddyJson.boolean(j['canUpgrade']),
    );
  }
}

/// Data of `PlanLimitReached` / `EventLimitReached` / `RideLimitReached`.
class LimitData {
  const LimitData({
    required this.kind,
    required this.limit,
    required this.used,
    this.locked = 0,
    this.freeLimit = 0,
    this.paidLimit = 0,
    this.canUpgrade = false,
    this.planStateWire = '',
    this.endsAt,
  });

  final ItemKind kind;
  final int limit;
  final int used;
  final int locked;
  final int freeLimit;
  final int paidLimit;
  final bool canUpgrade;
  final String planStateWire;
  final DateTime? endsAt;

  PlanCardState get planState => PlanCardStates.parse(planStateWire);

  bool get reached => used >= limit;

  factory LimitData.fromJson(Map<String, dynamic> j) => LimitData(
        kind: ItemKind.parse(j['kind']),
        limit: BuddyJson.integer(j['limit']),
        used: BuddyJson.integer(j['used']),
        locked: BuddyJson.integer(j['locked']),
        freeLimit: BuddyJson.integer(j['freeLimit']),
        paidLimit: BuddyJson.integer(j['paidLimit']),
        canUpgrade: BuddyJson.boolean(j['canUpgrade']),
        planStateWire: BuddyJson.str(j['planState']),
        endsAt: BuddyJson.time(j['endsAt']),
      );

  /// The same sheet data built from `/social/me.limits` when the gate refuses before any call.
  factory LimitData.fromLimits(ItemKind kind, SeekerItemLimits limits) {
    final k = limits.of(kind);
    return LimitData(
      kind: kind,
      limit: k.limit,
      used: k.used,
      locked: k.locked,
      freeLimit: k.freeLimit,
      paidLimit: k.paidLimit,
      canUpgrade: limits.canUpgrade,
      planStateWire: limits.planStateWire,
    );
  }
}

/// Data of `ItemLockedByPlan` (owner only).
class ItemLockedData {
  const ItemLockedData({required this.kind, this.canUpgrade = false, this.planStateWire = '', this.lockReason});

  final ItemKind kind;
  final bool canUpgrade;
  final String planStateWire;
  final ItemLockReason? lockReason;

  PlanCardState get planState => PlanCardStates.parse(planStateWire);

  factory ItemLockedData.fromJson(Map<String, dynamic> j) => ItemLockedData(
        kind: ItemKind.parse(j['kind']),
        canUpgrade: BuddyJson.boolean(j['canUpgrade']),
        planStateWire: BuddyJson.str(j['planState']),
        lockReason: ItemLockReason.parse(j['lockReason']),
      );
}

/// Data of `PlusRequired`.
class PlusRequiredData {
  const PlusRequiredData({required this.feature, this.canUpgrade = false, this.planStateWire = ''});

  final String feature;
  final bool canUpgrade;
  final String planStateWire;

  PlanCardState get planState => PlanCardStates.parse(planStateWire);

  factory PlusRequiredData.fromJson(Map<String, dynamic> j) =>
      PlusRequiredData(feature: BuddyJson.str(j['feature']), canUpgrade: BuddyJson.boolean(j['canUpgrade']), planStateWire: BuddyJson.str(j['planState']));
}

/// Data of `JoinRequestLimit`.
class JoinLimitData {
  const JoinLimitData({required this.open, required this.max, this.canUpgrade = false});

  final int open;
  final int max;
  final bool canUpgrade;

  factory JoinLimitData.fromJson(Map<String, dynamic> j) =>
      JoinLimitData(open: BuddyJson.integer(j['open']), max: BuddyJson.integer(j['max']), canUpgrade: BuddyJson.boolean(j['canUpgrade']));
}

/// Data of `NewChatLimit` (rolling 24 h).
class NewChatLimitData {
  const NewChatLimitData({required this.limit, required this.used, this.canUpgrade = false, this.availableAt, this.serverNow});

  final int limit;
  final int used;
  final bool canUpgrade;
  final DateTime? availableAt;
  final DateTime? serverNow;

  factory NewChatLimitData.fromJson(Map<String, dynamic> j) => NewChatLimitData(
        limit: BuddyJson.integer(j['limit']),
        used: BuddyJson.integer(j['used']),
        canUpgrade: BuddyJson.boolean(j['canUpgrade']),
        availableAt: BuddyJson.time(j['availableAt']),
        serverNow: BuddyJson.time(j['serverNow']),
      );
}

/// One row of `GET /trips/locked` (cap 50).
class LockedItem {
  const LockedItem({required this.tripId, required this.kind, required this.title, required this.when, required this.goingCount, this.lockedAt, this.lockReason});

  final String tripId;
  final ItemKind kind;
  final String title;
  final Map<String, dynamic> when;
  final int goingCount;
  final DateTime? lockedAt;
  final ItemLockReason? lockReason;

  factory LockedItem.fromJson(Map<String, dynamic> j) => LockedItem(
        tripId: BuddyJson.str(j['tripId']),
        kind: ItemKind.parse(j['kind']),
        title: BuddyJson.str(j['title']),
        when: BuddyJson.map(j['when']),
        goingCount: BuddyJson.integer(j['goingCount']),
        lockedAt: BuddyJson.time(j['lockedAt']),
        lockReason: ItemLockReason.parse(j['lockReason']),
      );
}

class LockedItems {
  const LockedItems({this.items = const [], this.freePlans = 0, this.freeEvents = 0, this.freeRides = 0});

  final List<LockedItem> items;
  final int freePlans;
  final int freeEvents;
  final int freeRides;

  int count(ItemKind kind) => items.where((i) => i.kind == kind).length;

  factory LockedItems.fromJson(Map<String, dynamic> j) => LockedItems(
        items: BuddyJson.list(j['items'], LockedItem.fromJson),
        freePlans: BuddyJson.integer(j['freePlans']),
        freeEvents: BuddyJson.integer(j['freeEvents']),
        freeRides: BuddyJson.integer(j['freeRides']),
      );
}
