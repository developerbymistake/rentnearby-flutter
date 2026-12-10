import '../../buddy/shared/buddy_json.dart';
import '../../outings/models/outing_models.dart';

enum NextUpPhase {
  upcoming('upcoming'),
  running('running'),
  ended('ended');

  const NextUpPhase(this.wire);

  final String wire;

  static NextUpPhase? parse(Object? raw) {
    for (final p in values) {
      if (p.wire == raw) return p;
    }
    return null;
  }
}

enum NextUpPartState {
  none,
  asked,
  offered,
  booked;

  static NextUpPartState parse(Object? raw) => values.firstWhere((s) => s.name == raw, orElse: () => NextUpPartState.none);
}

class NextUpPart {
  const NextUpPart({this.state = NextUpPartState.none, this.source, this.enquiryId, this.requestId, this.name});

  final NextUpPartState state;
  final String? source;
  final String? enquiryId;
  final String? requestId;
  final String? name;

  bool get booked => state == NextUpPartState.booked;

  static NextUpPart? fromJson(Object? raw) {
    final j = BuddyJson.mapOrNull(raw);
    if (j == null) return null;
    return NextUpPart(
      state: NextUpPartState.parse(j['state']),
      source: BuddyJson.strOrNull(j['source']),
      enquiryId: BuddyJson.strOrNull(j['enquiryId']),
      requestId: BuddyJson.strOrNull(j['requestId']),
      name: BuddyJson.strOrNull(j['name']),
    );
  }

  String get signature => '${state.name}|$source|$enquiryId|$requestId|$name';
}

enum NextUpMoneyState {
  owe,
  confirm,
  owed,
  settled,
  none;

  static NextUpMoneyState parse(Object? raw) => values.firstWhere((s) => s.name == raw, orElse: () => NextUpMoneyState.none);

  bool get open => this == owe || this == confirm || this == owed;
}

class NextUpMoney {
  const NextUpMoney({required this.state, this.amount = 0, this.people = 0, this.name, this.frozen = false});

  final NextUpMoneyState state;
  final int amount;
  final int people;

  final String? name;
  final bool frozen;

  static NextUpMoney? fromJson(Object? raw) {
    final j = BuddyJson.mapOrNull(raw);
    if (j == null) return null;
    return NextUpMoney(
      state: NextUpMoneyState.parse(j['state']),
      amount: BuddyJson.integer(j['amount']),
      people: BuddyJson.integer(j['people']),
      name: BuddyJson.strOrNull(j['name']),
      frozen: BuddyJson.boolean(j['frozen']),
    );
  }

  String get signature => '${state.name}|$amount|$people|$name|$frozen';
}

class NextUpItem {
  const NextUpItem({
    required this.tripId,
    required this.kind,
    required this.isOwner,
    required this.phase,
    required this.title,
    this.cityName = '',
    this.latitude,
    this.longitude,
    this.startDate,
    this.endDate,
    this.eventAt,
    this.daysLeft,
    this.dayNumber,
    this.totalDays,
    this.goingCount = 0,
    this.joinRequests = 0,
    this.canRequestTaxi = false,
    this.stay,
    this.taxi,
    this.money,
    this.visibility,
    this.going = const [],
    this.former = false,
  });

  final String tripId;
  final OutingKind kind;
  final bool isOwner;
  final NextUpPhase phase;
  final String title;
  final String cityName;
  final double? latitude;
  final double? longitude;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? eventAt;
  final int? daysLeft;
  final int? dayNumber;
  final int? totalDays;
  final int goingCount;
  final int joinRequests;
  final bool canRequestTaxi;
  final NextUpPart? stay;
  final NextUpPart? taxi;
  final NextUpMoney? money;
  final OutingVisibility? visibility;
  final List<({String initial, String seed, String? photoUrl})> going;

  final bool former;

  bool get isEvent => kind == OutingKind.event;
  bool get isRide => kind == OutingKind.ride;

  static NextUpItem? tryParse(Map<String, dynamic> j) {
    final id = BuddyJson.str(j['tripId']);
    final phase = NextUpPhase.parse(j['phase']);
    if (id.isEmpty || phase == null) return null;
    final money = NextUpMoney.fromJson(j['money']);
    if (phase == NextUpPhase.ended && !(money?.state.open ?? false)) return null;
    return NextUpItem(
      tripId: id,
      kind: OutingKind.parse(j['kind']),
      isOwner: j['role'] == 'owner',
      phase: phase,
      title: BuddyJson.str(j['title']),
      cityName: BuddyJson.str(j['cityName']),
      latitude: BuddyJson.doubleOrNull(j['latitude']),
      longitude: BuddyJson.doubleOrNull(j['longitude']),
      startDate: BuddyJson.date(j['startDate']),
      endDate: BuddyJson.date(j['endDate']),
      eventAt: BuddyJson.time(j['eventAt']),
      daysLeft: BuddyJson.intOrNull(j['daysLeft']),
      dayNumber: BuddyJson.intOrNull(j['dayNumber']),
      totalDays: BuddyJson.intOrNull(j['totalDays']),
      goingCount: BuddyJson.integer(j['goingCount']),
      joinRequests: BuddyJson.integer(j['joinRequests']),
      canRequestTaxi: BuddyJson.boolean(j['canRequestTaxi']),
      stay: NextUpPart.fromJson(j['stay']),
      taxi: NextUpPart.fromJson(j['taxi']),
      money: money,
      visibility: j['visibility'] == null ? null : OutingVisibility.parse(j['visibility']),
      going: BuddyJson.list(j['going'], (p) => (initial: BuddyJson.str(p['initial']), seed: BuddyJson.str(p['userId']), photoUrl: BuddyJson.strOrNull(p['photoUrl']))),
      former: BuddyJson.boolean(j['former']),
    );
  }

  NextUpItem? on(DateTime today) {
    int days(DateTime a, DateTime b) => DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(b.year, b.month, b.day)).inDays;
    final start = startDate, end = endDate;
    if (phase == NextUpPhase.upcoming && start != null) {
      final left = days(start, today);
      return left <= 0 ? null : _dated(left, dayNumber);
    }
    if (phase == NextUpPhase.running) {
      if (end != null && days(end, today) < 0) return null;
      if (start != null && dayNumber != null) return _dated(daysLeft, days(today, start) + 1);
    }
    return this;
  }

  NextUpItem _dated(int? left, int? day) => NextUpItem(
        tripId: tripId,
        kind: kind,
        isOwner: isOwner,
        phase: phase,
        title: title,
        cityName: cityName,
        latitude: latitude,
        longitude: longitude,
        startDate: startDate,
        endDate: endDate,
        eventAt: eventAt,
        daysLeft: left,
        dayNumber: day,
        totalDays: totalDays,
        goingCount: goingCount,
        joinRequests: joinRequests,
        canRequestTaxi: canRequestTaxi,
        stay: stay,
        taxi: taxi,
        money: money,
        visibility: visibility,
        going: going,
        former: former,
      );

  String get signature => [
        tripId, kind.wire, isOwner, phase.wire, title, cityName, latitude, longitude, startDate, endDate, eventAt, daysLeft, dayNumber, totalDays,
        goingCount, joinRequests, canRequestTaxi, stay?.signature, taxi?.signature, money?.signature, visibility?.wire, former,
        for (final p in going) '${p.seed}:${p.initial}:${p.photoUrl}',
      ].join('|');
}

class NextUpFeed {
  const NextUpFeed({this.asOf, this.items = const [], this.raw});

  final DateTime? asOf;

  final List<NextUpItem> items;

  final Map<String, dynamic>? raw;

  static const int maxItems = 2;

  factory NextUpFeed.fromJson(Map<String, dynamic> j) => NextUpFeed(
        asOf: BuddyJson.date(j['asOf']),
        items: BuddyJson.list(j['items'], NextUpItem.tryParse).nonNulls.take(maxItems).toList(),
        raw: j,
      );

  NextUpFeed on(DateTime today) => NextUpFeed(asOf: today, items: [for (final i in items) ?i.on(today)]);

  String get signature => '$asOf;${items.map((i) => i.signature).join(';')}';
}
