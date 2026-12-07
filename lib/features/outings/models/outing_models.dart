import '../../buddy/shared/buddy_json.dart';
import '../../explore/models/explore_models.dart' show DistrictRef;
import '../../plan_limits/item_limit_models.dart';

export '../../plan_limits/item_limit_models.dart' show ItemKind, ItemLockReason;

typedef OutingKind = ItemKind;

enum OutingVisibility {
  public('public'),
  friends('friends'),
  private('private');

  const OutingVisibility(this.wire);

  final String wire;

  static OutingVisibility parse(Object? raw) => switch (raw) {
        'friends' => OutingVisibility.friends,
        'private' => OutingVisibility.private,
        _ => OutingVisibility.public,
      };
}

enum JoinGender {
  anyone('A'),
  men('M'),
  women('F');

  const JoinGender(this.wire);

  final String wire;

  static JoinGender parse(Object? raw) => switch (raw) {
        'M' => JoinGender.men,
        'F' => JoinGender.women,
        _ => JoinGender.anyone,
      };
}

enum OutingMyState {
  none('none'),
  owner('owner'),
  member('member'),
  invited('invited'),
  requested('requested'),
  notOpen('notOpen');

  const OutingMyState(this.wire);

  final String wire;

  static OutingMyState parse(Object? raw) => OutingMyState.values.firstWhere((v) => v.wire == raw, orElse: () => OutingMyState.none);
}

enum OutingStatus {
  upcoming('upcoming'),
  live('live'),
  completed('completed');

  const OutingStatus(this.wire);

  final String wire;

  static OutingStatus parse(Object? raw) => OutingStatus.values.firstWhere((v) => v.wire == raw, orElse: () => OutingStatus.upcoming);
}

enum OutingViewerRole {
  owner('owner'),
  member('member'),
  invitee('invitee'),
  visitor('visitor');

  const OutingViewerRole(this.wire);

  final String wire;

  static OutingViewerRole parse(Object? raw) => OutingViewerRole.values.firstWhere((v) => v.wire == raw, orElse: () => OutingViewerRole.visitor);
}

enum NotOpenReason {
  full('full'),
  gender('gender'),
  requestsFull('requestsFull'),
  closed('closed'),
  askAgainLater('askAgainLater'),
  cannotRejoin('cannotRejoin');

  const NotOpenReason(this.wire);

  final String wire;

  static NotOpenReason? parse(Object? raw) {
    for (final v in NotOpenReason.values) {
      if (v.wire == raw) return v;
    }
    return null;
  }
}

class OutingCity {
  const OutingCity({required this.key, required this.name, this.state = ''});

  final int key;
  final String name;
  final String state;

  factory OutingCity.fromJson(Map<String, dynamic> j) =>
      OutingCity(key: BuddyJson.integer(j['key'] ?? j['cityKey']), name: BuddyJson.str(j['name']), state: BuddyJson.str(j['state']));

  Map<String, dynamic> toJson() => {'key': key, 'name': name, 'state': state};
}

class GeoPoint {
  const GeoPoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  static GeoPoint? fromJson(Object? raw) {
    final j = BuddyJson.mapOrNull(raw);
    if (j == null) return null;
    final lat = BuddyJson.doubleOrNull(j['latitude']);
    final lng = BuddyJson.doubleOrNull(j['longitude']);
    return lat == null || lng == null ? null : GeoPoint(latitude: lat, longitude: lng);
  }

  Map<String, dynamic> toJson() => {'latitude': latitude, 'longitude': longitude};
}

/// `when`: exact dates, a rough window of months, or an event time.
sealed class OutingWhen {
  const OutingWhen();

  static OutingWhen fromJson(Map<String, dynamic> j) => switch (j['mode']) {
        'at' => OutingAt(BuddyJson.time(j['eventAt']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true)),
        'rough' => OutingRough(months: BuddyJson.integer(j['months'], 1), windowUntil: BuddyJson.date(j['windowUntil'])),
        _ => OutingExact(start: BuddyJson.date(j['startDate']) ?? DateTime(1970), end: BuddyJson.date(j['endDate']) ?? DateTime(1970)),
      };

  /// Request body form (plan create / travel); an event time has no body form here.
  Map<String, dynamic> toJson();

  bool get hasDates => this is OutingExact;
}

class OutingExact extends OutingWhen {
  const OutingExact({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  int get nights => DateTime(end.year, end.month, end.day).difference(DateTime(start.year, start.month, start.day)).inDays;

  @override
  Map<String, dynamic> toJson() => {'mode': 'exact', 'startDate': BuddyJson.dateText(start), 'endDate': BuddyJson.dateText(end)};
}

class OutingRough extends OutingWhen {
  const OutingRough({required this.months, this.windowUntil});

  final int months;
  final DateTime? windowUntil;

  @override
  Map<String, dynamic> toJson() => {'mode': 'rough', 'months': months};
}

class OutingAt extends OutingWhen {
  const OutingAt(this.eventAt);

  final DateTime eventAt;

  @override
  Map<String, dynamic> toJson() => {'mode': 'at', 'eventAt': BuddyJson.timeText(eventAt)};
}

/// `PersonLiteDto`: never phone, email, birth date or coordinates; `username` only for friends.
class PersonLite {
  const PersonLite({
    required this.userId,
    required this.name,
    this.photoUrl,
    required this.initial,
    this.age,
    this.homeCity,
    this.level = 0,
    this.plus = false,
    this.activeLine,
    this.username,
  });

  final String userId;
  final String name;
  final String? photoUrl;
  final String initial;
  final int? age;
  final String? homeCity;
  final int level;
  final bool plus;
  final String? activeLine;
  final String? username;

  String get firstName {
    final t = name.trim();
    final i = t.indexOf(' ');
    return i < 0 ? t : t.substring(0, i);
  }

  factory PersonLite.fromJson(Map<String, dynamic> j) {
    final name = BuddyJson.str(j['name']);
    final initial = BuddyJson.str(j['initial']);
    return PersonLite(
      userId: BuddyJson.str(j['userId']),
      name: name,
      photoUrl: BuddyJson.photo(j['photoUrl']),
      initial: initial.isNotEmpty ? initial : (name.trim().isEmpty ? '' : name.trim().substring(0, 1).toUpperCase()),
      age: BuddyJson.intOrNull(j['age']),
      homeCity: BuddyJson.strOrNull(j['homeCity']),
      level: BuddyJson.integer(j['level']),
      plus: BuddyJson.boolean(j['plus']),
      activeLine: BuddyJson.strOrNull(j['activeLine']),
      username: BuddyJson.strOrNull(j['username']),
    );
  }
}

class OutingSpot {
  const OutingSpot({required this.spotId, required this.name});

  final String spotId;
  final String name;

  static OutingSpot? fromJson(Object? raw) {
    final j = BuddyJson.mapOrNull(raw);
    if (j == null) return null;
    final id = BuddyJson.str(j['spotId']);
    final name = BuddyJson.str(j['name']).trim();
    return id.isEmpty || name.isEmpty ? null : OutingSpot(spotId: id, name: name);
  }
}

/// `OutingCardDto`: one plan, event or bike ride in a list (feed, My Trips, invites).
class Outing {
  const Outing({
    required this.tripId,
    required this.kind,
    required this.title,
    required this.city,
    required this.when,
    this.placeName,
    required this.seats,
    required this.seatsLeft,
    required this.goingCount,
    required this.joinGender,
    required this.visibility,
    required this.owner,
    required this.myState,
    required this.status,
    this.locked,
    this.lockReason,
    this.readOnly,
    this.createdAt,
    this.coverUrl,
    this.spot,
    this.waitingRequests,
    this.meetName,
  });

  final String tripId;
  final OutingKind kind;
  final String title;
  final OutingCity city;
  final OutingWhen when;
  final String? placeName;
  final int seats;
  final int seatsLeft;
  final int goingCount;
  final JoinGender joinGender;
  final OutingVisibility visibility;
  final PersonLite owner;
  final OutingMyState myState;
  final OutingStatus status;

  /// Present only for the owner.
  final bool? locked;
  final ItemLockReason? lockReason;

  /// Present for everyone else: locked, hidden or completed.
  final bool? readOnly;
  final DateTime? createdAt;

  /// One cover photo of the card (feed answers only); null = the app's own art.
  final String? coverUrl;
  final OutingSpot? spot;

  final int? waitingRequests;

  /// Rides only: where the riders meet.
  final String? meetName;

  String get cityLine => spot == null ? city.name : '${spot!.name}, ${city.name}';

  // Only a spot plan takes the server cover; a city plan keeps the city photo of the phone.
  String? get spotPhotoUrl => spot == null ? null : coverUrl;

  bool get isEvent => kind == OutingKind.event;
  bool get isRide => kind == OutingKind.ride;
  bool get isTimed => kind.isTimed;
  bool get isOwner => myState == OutingMyState.owner;
  bool get isLocked => locked == true;
  bool get isReadOnly => readOnly == true;
  bool get isCompleted => status == OutingStatus.completed;

  static Outing parse(Map<String, dynamic> j) => Outing(
        tripId: BuddyJson.str(j['tripId']),
        kind: ItemKind.parse(j['kind']),
        title: BuddyJson.str(j['title']),
        city: OutingCity.fromJson(BuddyJson.map(j['city'])),
        when: OutingWhen.fromJson(BuddyJson.map(j['when'])),
        placeName: BuddyJson.strOrNull(j['placeName']),
        seats: BuddyJson.integer(j['seats']),
        seatsLeft: BuddyJson.integer(j['seatsLeft']),
        goingCount: BuddyJson.integer(j['goingCount'], 1),
        joinGender: JoinGender.parse(j['joinGender']),
        visibility: OutingVisibility.parse(j['visibility']),
        owner: PersonLite.fromJson(BuddyJson.map(j['owner'])),
        myState: OutingMyState.parse(j['myState']),
        status: OutingStatus.parse(j['status']),
        locked: j['locked'] is bool ? j['locked'] as bool : null,
        lockReason: ItemLockReason.parse(j['lockReason']),
        readOnly: j['readOnly'] is bool ? j['readOnly'] as bool : null,
        createdAt: BuddyJson.time(j['createdAt']),
        coverUrl: BuddyJson.photo(j['coverUrl']),
        spot: ItemKind.parse(j['kind']).hasDestination ? OutingSpot.fromJson(j['spot']) : null,
        waitingRequests: BuddyJson.intOrNull(j['waitingRequests']),
        meetName: BuddyJson.strOrNull(j['meetName']),
      );
}

class OutingViewer {
  const OutingViewer({
    required this.role,
    this.canRequest = false,
    this.canJoin = false,
    this.canCancelRequest = false,
    this.notOpenReason,
    this.availableAt,
    this.requestId,
    this.inviteMemberId,
  });

  final OutingViewerRole role;
  final bool canRequest;

  /// True only for a friend of the owner on an open `friends` outing with a seat and the gender rule passed: one tap joins.
  final bool canJoin;
  final bool canCancelRequest;
  final NotOpenReason? notOpenReason;
  final DateTime? availableAt;
  final String? requestId;
  final String? inviteMemberId;

  factory OutingViewer.fromJson(Map<String, dynamic> j) => OutingViewer(
        role: OutingViewerRole.parse(j['role']),
        canRequest: BuddyJson.boolean(j['canRequest']),
        canJoin: BuddyJson.boolean(j['canJoin']),
        canCancelRequest: BuddyJson.boolean(j['canCancelRequest']),
        notOpenReason: NotOpenReason.parse(j['notOpenReason']),
        availableAt: BuddyJson.time(j['availableAt']),
        requestId: BuddyJson.strOrNull(j['requestId']),
        inviteMemberId: BuddyJson.strOrNull(j['inviteMemberId']),
      );
}

class GoingPreview {
  const GoingPreview({this.photoUrl, required this.initial});

  final String? photoUrl;
  final String initial;

  factory GoingPreview.fromJson(Map<String, dynamic> j) => GoingPreview(photoUrl: BuddyJson.photo(j['photoUrl']), initial: BuddyJson.str(j['initial']));
}

class OutingArrange {
  const OutingArrange({required this.show, this.canRequestTaxi});

  final bool show;
  final bool? canRequestTaxi;

  static OutingArrange? fromJson(Object? raw) {
    final j = BuddyJson.mapOrNull(raw);
    if (j == null) return null;
    final can = j['canRequestTaxi'];
    return OutingArrange(show: BuddyJson.boolean(j['show']), canRequestTaxi: can is bool ? can : null);
  }
}

enum OutingMoneyState {
  owe,
  confirm,
  owed,
  waiting,
  settled,
  none;

  static OutingMoneyState? parse(Object? raw) {
    for (final s in values) {
      if (s.name == raw) return s;
    }
    return null;
  }
}

class OutingMoney {
  const OutingMoney({required this.state, this.amount = 0, this.people = 0, this.name, this.frozen = false, this.canAdd = false});

  final OutingMoneyState state;
  final int amount;
  final int people;

  final String? name;
  final bool frozen;
  final bool canAdd;

  static OutingMoney? fromJson(Object? raw) {
    final j = BuddyJson.mapOrNull(raw);
    final state = j == null ? null : OutingMoneyState.parse(j['state']);
    if (j == null || state == null) return null;
    return OutingMoney(
      state: state,
      amount: BuddyJson.integer(j['amount']),
      people: BuddyJson.integer(j['people']),
      name: BuddyJson.strOrNull(j['name']),
      frozen: BuddyJson.boolean(j['frozen']),
      canAdd: BuddyJson.boolean(j['canAdd']),
    );
  }
}

/// `member` block of the page: absent for a visitor and an invitee.
class OutingMemberBlock {
  const OutingMemberBlock({
    required this.chatRoomId,
    this.chatOpenUntil,
    this.waitingRequests,
    this.placesCount = 0,
    this.placesVersion = 0,
    this.expenseCount,
    this.adults,
    this.children,
    this.hidden = false,
    this.arrange,
    this.money,
  });

  final String chatRoomId;
  final DateTime? chatOpenUntil;

  /// Owner only.
  final int? waitingRequests;
  final int placesCount;
  final int placesVersion;

  /// Expenses on this outing (frame 16 "No expenses yet." when 0); null when the server did not send it.
  final int? expenseCount;
  final int? adults;
  final int? children;
  final bool hidden;

  /// Null from an older server or a saved copy: the owner sees Stay / Taxi as before, a member sees none.
  final OutingArrange? arrange;
  final OutingMoney? money;

  factory OutingMemberBlock.fromJson(Map<String, dynamic> j) => OutingMemberBlock(
        chatRoomId: BuddyJson.str(j['chatRoomId']),
        chatOpenUntil: BuddyJson.time(j['chatOpenUntil']),
        waitingRequests: BuddyJson.intOrNull(j['waitingRequests']),
        placesCount: BuddyJson.integer(j['placesCount']),
        placesVersion: BuddyJson.integer(j['placesVersion']),
        expenseCount: BuddyJson.intOrNull(j['expenseCount']),
        adults: BuddyJson.intOrNull(j['adults']),
        children: BuddyJson.intOrNull(j['children']),
        hidden: BuddyJson.boolean(j['hidden']),
        arrange: OutingArrange.fromJson(j['arrange']),
        money: OutingMoney.fromJson(j['money']),
      );
}

class OutingPlaceLine {
  const OutingPlaceLine({required this.name, this.detail = ''});

  final String name;
  final String detail;

  static OutingPlaceLine? fromJson(Object? raw) {
    final j = BuddyJson.mapOrNull(raw);
    return j == null ? null : OutingPlaceLine(name: BuddyJson.str(j['name']), detail: BuddyJson.str(j['detail']));
  }
}

/// `meet` of a ride page: where all riders meet.
class OutingMeet {
  const OutingMeet({required this.name, this.detail, required this.landmark, required this.point});

  final String name;
  final String? detail;
  final String landmark;
  final GeoPoint point;

  static OutingMeet? fromJson(Object? raw) {
    final j = BuddyJson.mapOrNull(raw);
    final point = GeoPoint.fromJson(j);
    if (j == null || point == null) return null;
    return OutingMeet(name: BuddyJson.str(j['name']), detail: BuddyJson.strOrNull(j['detail']), landmark: BuddyJson.str(j['landmark']), point: point);
  }
}

/// `OutingPageDto` = card + page fields.
class OutingPage {
  const OutingPage({
    required this.card,
    this.about = '',
    this.point,
    this.place,
    required this.viewer,
    this.goingPreview = const [],
    this.shareUrl,
    required this.version,
    this.member,
    this.meet,
  });

  final Outing card;
  final String about;
  final GeoPoint? point;
  final OutingPlaceLine? place;
  final OutingViewer viewer;
  final List<GoingPreview> goingPreview;

  /// Public and friends only; never composed by the app.
  final String? shareUrl;
  final int version;
  final OutingMemberBlock? member;

  /// Rides only.
  final OutingMeet? meet;

  String get tripId => card.tripId;
  bool get isOwner => viewer.role == OutingViewerRole.owner;
  int get waitingRequests => member?.waitingRequests ?? 0;

  factory OutingPage.fromJson(Map<String, dynamic> j) {
    final m = BuddyJson.mapOrNull(j['member']);
    return OutingPage(
      card: Outing.parse(j),
      about: BuddyJson.str(j['about']),
      point: GeoPoint.fromJson(j['point']),
      place: OutingPlaceLine.fromJson(j['place']),
      viewer: OutingViewer.fromJson(BuddyJson.map(j['viewer'])),
      goingPreview: BuddyJson.list(j['goingPreview'], GoingPreview.fromJson),
      shareUrl: BuddyJson.strOrNull(j['shareUrl']),
      version: BuddyJson.integer(j['version']),
      member: m == null ? null : OutingMemberBlock.fromJson(m),
      meet: OutingMeet.fromJson(j['meet']),
    );
  }
}

/// `PageDto<T>` / `CountedPageDto<T>`.
class OutingPageOf<T> {
  const OutingPageOf({this.items = const [], this.nextCursor, this.count, this.district});

  final List<T> items;
  final String? nextCursor;
  final int? count;

  final DistrictRef? district;

  bool get hasMore => nextCursor != null;

  factory OutingPageOf.fromJson(Map<String, dynamic> j, T Function(Map<String, dynamic>) parse) =>
      OutingPageOf(
          items: BuddyJson.list(j['items'], parse),
          nextCursor: BuddyJson.strOrNull(j['nextCursor']),
          count: BuddyJson.intOrNull(j['count']),
          district: DistrictRef.fromJson(j['district']));
}

/// Hub event `PlanChanged {tripId, scope}` (ids only).
class PlanChanged {
  const PlanChanged({this.tripId, required this.scope});

  final String? tripId;
  final String scope;

  static PlanChanged? fromJson(Object? raw) {
    final j = BuddyJson.mapOrNull(raw);
    if (j == null) return null;
    final scope = BuddyJson.strOrNull(j['scope']);
    if (scope == null) return null;
    final id = BuddyJson.strOrNull(j['tripId']);
    return PlanChanged(tripId: id == null || id.isEmpty ? null : id, scope: scope);
  }
}
