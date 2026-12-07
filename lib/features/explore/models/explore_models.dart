import '../../buddy/shared/buddy_json.dart';
import '../../outings/models/outing_models.dart';
import '../../trip/models/trip_city_model.dart';

/// `PersonCardDto`: a `PersonLiteDto` plus the portrait photo of people lists; age is on the wire but never drawn on a card.
class PersonCard extends PersonLite {
  const PersonCard({
    required super.userId,
    required super.name,
    super.photoUrl,
    required super.initial,
    super.age,
    super.homeCity,
    super.level,
    super.plus,
    super.activeLine,
    super.username,
    this.cardPhotoUrl,
  });

  final String? cardPhotoUrl;

  String? get photo => cardPhotoUrl ?? photoUrl;

  PersonCard.of(PersonLite p, {this.cardPhotoUrl})
      : super(
          userId: p.userId,
          name: p.name,
          photoUrl: p.photoUrl,
          initial: p.initial,
          age: p.age,
          homeCity: p.homeCity,
          level: p.level,
          plus: p.plus,
          activeLine: p.activeLine,
          username: p.username,
        );

  factory PersonCard.fromJson(Map<String, dynamic> j) => PersonCard.of(PersonLite.fromJson(j), cardPhotoUrl: BuddyJson.photo(j['cardPhotoUrl']));
}

/// `PersonGoingDto`: the card plus the dates of the person's earliest matching plan; never a trip id.
class PersonGoing extends PersonCard {
  PersonGoing.of(super.p, {super.cardPhotoUrl, required this.when}) : super.of();

  final OutingWhen when;

  factory PersonGoing.fromJson(Map<String, dynamic> j) {
    final c = PersonCard.fromJson(j);
    return PersonGoing.of(c, cardPhotoUrl: c.cardPhotoUrl, when: OutingWhen.fromJson(BuddyJson.map(j['when'])));
  }
}

/// `DestinationDto`: a live catalog city with at least one public plan the viewer can open.
class Destination {
  const Destination({required this.cityKey, required this.name, this.state, this.imageUrl, this.coverUrl, required this.activePlans});

  final int cityKey;
  final String name;
  final String? state;
  final String? imageUrl;
  final String? coverUrl;
  final int activePlans;

  factory Destination.fromJson(Map<String, dynamic> j) => Destination(
        cityKey: BuddyJson.integer(j['cityKey']),
        name: BuddyJson.str(j['name']),
        state: BuddyJson.strOrNull(j['state']),
        imageUrl: BuddyJson.photo(j['imageUrl']),
        coverUrl: BuddyJson.photo(j['coverUrl']),
        activePlans: BuddyJson.integer(j['activePlans']),
      );

  /// `DestinationsDto.items`.
  static List<Destination> listOf(Map<String, dynamic> j) => BuddyJson.list(j['items'], Destination.fromJson);

  /// `DestinationsDto` as one page of the see-all list.
  static OutingPageOf<Destination> pageOf(Map<String, dynamic> j) => OutingPageOf.fromJson(j, Destination.fromJson);

  /// The tile model of `TripCityTile` (display only: name, state, cover; the tile never reads coordinates).
  TripCityModel toTileCity() =>
      TripCityModel(cityKey: cityKey, name: name, stateName: state ?? '', latitude: 0, longitude: 0, imageUrl: imageUrl, coverUrl: coverUrl, isPopularDestination: true);
}

class DistrictRef {
  const DistrictRef({required this.id, required this.name});

  final String id;
  final String name;

  static DistrictRef? fromJson(Object? raw) {
    final j = BuddyJson.mapOrNull(raw);
    if (j == null) return null;
    final id = BuddyJson.str(j['id']);
    return id.isEmpty ? null : DistrictRef(id: id, name: BuddyJson.str(j['name']));
  }
}

/// `GET /trips/explore`: an empty list keeps its heading with one line under it.
class ExploreHome {
  const ExploreHome({this.travellers = const [], this.trending = const [], this.upcoming = const [], this.destinations = const [], this.latestEvents = const [], this.rideSquads = const []});

  final List<PersonCard> travellers;
  final List<Outing> trending;
  final List<Outing> upcoming;
  final List<Destination> destinations;

  /// The newest created events from anywhere, newest first (at most 5).
  final List<Outing> latestEvents;

  /// Upcoming public bike rides near the viewer, soonest first.
  final List<Outing> rideSquads;

  bool get isEmpty => travellers.isEmpty && trending.isEmpty && upcoming.isEmpty && destinations.isEmpty && latestEvents.isEmpty && rideSquads.isEmpty;

  factory ExploreHome.fromJson(Map<String, dynamic> j) => ExploreHome(
        travellers: BuddyJson.list(j['travellers'], PersonCard.fromJson),
        trending: BuddyJson.list(j['trending'], Outing.parse),
        upcoming: BuddyJson.list(j['upcoming'], Outing.parse),
        destinations: BuddyJson.list(j['destinations'], Destination.fromJson),
        latestEvents: BuddyJson.list(j['latestEvents'], Outing.parse),
        rideSquads: BuddyJson.list(j['rideSquads'], Outing.parse),
      );
}

/// `GET /trips/people`: one bounded page; a locked person is only counted.
class PeopleGoing {
  const PeopleGoing({this.items = const [], this.lockedCount = 0, this.nextCursor});

  final List<PersonGoing> items;
  final int lockedCount;
  final String? nextCursor;

  factory PeopleGoing.fromJson(Map<String, dynamic> j) => PeopleGoing(
        items: BuddyJson.list(j['items'], PersonGoing.fromJson),
        lockedCount: BuddyJson.integer(j['lockedCount']),
        nextCursor: BuddyJson.strOrNull(j['nextCursor']),
      );
}

enum NearState {
  open('open'),
  locked('locked');

  const NearState(this.wire);

  final String wire;

  static NearState parse(Object? raw) => raw == 'open' ? NearState.open : NearState.locked;
}

/// `NearPeopleDto` of the Happening home.
class NearPeople {
  const NearPeople({this.state = NearState.locked, this.items = const [], this.lockedCount = 0, this.more = false});

  final NearState state;
  final List<PersonCard> items;
  final int lockedCount;
  final bool more;

  bool get isOpen => state == NearState.open;

  factory NearPeople.fromJson(Map<String, dynamic> j) => NearPeople(
        state: NearState.parse(j['state']),
        items: BuddyJson.list(j['items'], PersonCard.fromJson),
        lockedCount: BuddyJson.integer(j['lockedCount']),
        more: BuddyJson.boolean(j['more']),
      );
}

/// `GET /trips/happening`: `district` null = the city lies in no active district.
class HappeningHome {
  const HappeningHome({this.district, this.own = true, this.people = const NearPeople(), this.events = const OutingPageOf<Outing>()});

  final DistrictRef? district;
  final bool own;
  final NearPeople people;
  final OutingPageOf<Outing> events;

  factory HappeningHome.fromJson(Map<String, dynamic> j) => HappeningHome(
        district: DistrictRef.fromJson(j['district']),
        own: BuddyJson.boolean(j['own'], true),
        people: NearPeople.fromJson(BuddyJson.map(j['people'])),
        events: OutingPageOf.fromJson(BuddyJson.map(j['events']), Outing.parse),
      );
}

/// Query values of `GET /trips/feed` and `GET /trips/people` (EXPLORE_ARCH 4.2, 4.5).
enum FeedSort {
  newest('new'),
  start('start'),
  popular('popular');

  const FeedSort(this.wire);

  final String wire;
}

enum PeopleSort {
  active('active'),
  distance('distance');

  const PeopleSort(this.wire);

  final String wire;
}

enum PeopleActive {
  today('today'),
  week('week'),
  month('month');

  const PeopleActive(this.wire);

  final String wire;
}

enum PeopleGender {
  male('M'),
  female('F');

  const PeopleGender(this.wire);

  final String wire;
}
