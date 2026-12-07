import '../../rides/page/ride_page_rules.dart';
import '../data/outing_errors.dart';
import '../data/outing_repository.dart';
import '../models/outing_models.dart';
import '../models/outing_places.dart';
import '../outing_rules.dart';

/// What the taxi and stay flows read from an outing (07 D1): kind, city, exact dates, people, places. Built from the
/// page (cached, ETag) and the places list; the flows never read the old planner.
class OutingTravel {
  const OutingTravel({required this.page, this.places = OutingPlaces.empty});

  final OutingPage page;
  final OutingPlaces places;

  Outing get card => page.card;
  String get tripId => page.tripId;
  OutingKind get kind => card.kind;
  bool get isEvent => card.isEvent;
  bool get isRide => card.isRide;
  OutingCity get city => card.city;
  GeoPoint? get point => page.point;
  int get version => page.version;
  bool get isOwner => page.isOwner;

  OutingExact? get exact => card.when is OutingExact ? card.when as OutingExact : null;
  OutingRough? get rough => card.when is OutingRough ? card.when as OutingRough : null;
  // A ride's stay is one fixed night from the ride day.
  DateTime? get start => exact?.start ?? RidePageRules.day(card);
  DateTime? get end => exact?.end ?? RidePageRules.checkOut(card);
  bool get hasDates => exact != null || RidePageRules.day(card) != null;
  int get nights => exact?.nights ?? (RidePageRules.day(card) == null ? 0 : RidePageRules.stayNights);

  DateTime? get eventAt => card.when is OutingAt ? (card.when as OutingAt).eventAt : null;
  String? get eventPlace => page.place?.name ?? card.placeName;

  /// Stored party, else the going count as adults (07 D15), clamped to the party rule.
  bool get hasPeople => page.member?.adults != null;
  int get adults => (page.member?.adults ?? goingDefault).clamp(OutingRules.adultsMin, OutingRules.partyMax).toInt();
  int get children => (page.member?.children ?? 0).clamp(0, OutingRules.partyMax - adults).toInt();
  int get people => adults + children;
  int get goingDefault => card.goingCount.clamp(OutingRules.adultsMin, OutingRules.partyMax).toInt();

  /// Locked, hidden, completed or read-only outings take no new taxi or stay ask (server `OutingSql.Writable`).
  bool get writable => isOwner && !card.isLocked && !card.isReadOnly && !card.isCompleted && page.member?.hidden != true;

  List<OutingPlace> get placeItems => places.items;
  bool get hasPlaces => places.items.isNotEmpty;

  OutingTravel withPage(OutingPage p) => OutingTravel(page: p, places: places);

  /// Page plus places (places only when the plan has some); one failure answers for both.
  static Future<OutingResult<OutingTravel>> load(String tripId, {bool force = false, OutingRepository? repo}) async {
    final r = repo ?? OutingRepository.instance;
    final page = await r.page(tripId, force: force);
    switch (page) {
      case OutingErr<OutingPage>(:final failure):
        return OutingErr(failure);
      case OutingOk<OutingPage>(:final value):
        if (value.card.isEvent || (value.member?.placesCount ?? 0) == 0) return OutingOk(OutingTravel(page: value));
        final places = await r.places(tripId, force: force);
        return OutingOk(OutingTravel(page: value, places: places.valueOrNull ?? OutingPlaces.empty));
    }
  }
}
