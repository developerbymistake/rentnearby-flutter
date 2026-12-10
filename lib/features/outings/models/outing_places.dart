import '../../buddy/shared/buddy_json.dart';
import '../../explore/models/explore_models.dart';
import '../../trip/models/trip_city_model.dart';
import 'outing_models.dart';

class OutingPlace {
  const OutingPlace({required this.spotId, required this.name, this.category = '', this.latitude, this.longitude, this.imageUrl, this.day});

  final String spotId;
  final String name;
  final String category;
  final double? latitude;
  final double? longitude;
  final String? imageUrl;
  final int? day;

  OutingPlace withDay(int? d) =>
      OutingPlace(spotId: spotId, name: name, category: category, latitude: latitude, longitude: longitude, imageUrl: imageUrl, day: d);

  factory OutingPlace.fromJson(Map<String, dynamic> j) => OutingPlace(
        spotId: BuddyJson.str(j['spotId']),
        name: BuddyJson.str(j['name']),
        category: BuddyJson.str(j['category']),
        latitude: BuddyJson.doubleOrNull(j['latitude']),
        longitude: BuddyJson.doubleOrNull(j['longitude']),
        imageUrl: BuddyJson.photo(j['imageUrl']),
        day: BuddyJson.intOrNull(j['day']),
      );
}

/// `OutingPlacesDto`.
class OutingPlaces {
  const OutingPlaces({required this.version, this.items = const []});

  final int version;
  final List<OutingPlace> items;

  bool get hasDays => items.any((p) => p.day != null);

  static const OutingPlaces empty = OutingPlaces(version: 0);

  factory OutingPlaces.fromJson(Map<String, dynamic> j) =>
      OutingPlaces(version: BuddyJson.integer(j['version']), items: BuddyJson.list(j['items'], OutingPlace.fromJson));
}

/// `DistrictCitiesDto` from `POST /trips/cities/district`: the live catalog cities inside the district of the device
/// point; no district = no cities.
class DistrictCities {
  const DistrictCities({this.district, this.districtId, this.items = const []});

  final String? district;

  /// Absent when [district] is.
  final String? districtId;
  final List<TripCityModel> items;

  bool get found => district != null && items.isNotEmpty;

  factory DistrictCities.fromJson(Map<String, dynamic> j) =>
      DistrictCities(
          district: BuddyJson.strOrNull(j['district']),
          districtId: BuddyJson.strOrNull(j['districtId']),
          items: BuddyJson.list(j['items'], TripCityModel.fromJson));
}

/// `NearestCityDto` from `POST /trips/cities/nearest`.
class NearestCity {
  const NearestCity({required this.available, required this.withinGuard, this.city});

  final bool available;
  final bool withinGuard;
  final OutingCity? city;

  bool get found => available && withinGuard && city != null;

  factory NearestCity.fromJson(Map<String, dynamic> j) {
    final c = BuddyJson.mapOrNull(j['city']);
    return NearestCity(
      available: BuddyJson.boolean(j['available']),
      withinGuard: BuddyJson.boolean(j['withinGuard']),
      city: c == null ? null : OutingCity.fromJson(c),
    );
  }
}

class EventCityRef {
  const EventCityRef({required this.key, required this.name});

  final int key;
  final String name;

  static EventCityRef? fromJson(Object? raw) {
    final j = BuddyJson.mapOrNull(raw);
    return j == null ? null : EventCityRef(key: BuddyJson.integer(j['key']), name: BuddyJson.str(j['name']));
  }
}

/// Answer of `PUT /social/me/event-city`. [district] = the own district the server keeps; [inDistrict] = the device point
/// lies in an active district.
class EventCityResult {
  const EventCityResult({
    this.eventCity,
    required this.available,
    required this.withinGuard,
    this.changeAvailableAt,
    this.district,
    this.inDistrict = false,
  });

  final EventCityRef? eventCity;
  final DistrictRef? district;
  final bool inDistrict;
  final bool available;
  final bool withinGuard;
  final DateTime? changeAvailableAt;

  factory EventCityResult.fromJson(Map<String, dynamic> j) => EventCityResult(
        eventCity: EventCityRef.fromJson(j['eventCity']),
        available: BuddyJson.boolean(j['available']),
        withinGuard: BuddyJson.boolean(j['withinGuard']),
        changeAvailableAt: BuddyJson.time(j['changeAvailableAt']),
        district: DistrictRef.fromJson(j['district']),
        inDistrict: BuddyJson.boolean(j['inDistrict']),
      );
}
