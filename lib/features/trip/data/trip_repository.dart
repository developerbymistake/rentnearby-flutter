import 'package:get/get.dart';
import '../../../config/app_tabs.dart';
import '../../../controllers/tab_config_controller.dart';
import '../../../services/api_service.dart';
import '../../../utils/network_retry.dart';
import '../models/trip_city_model.dart';
import '../models/trip_spot_model.dart';
import '../trip_constants.dart';
import 'spot_gallery_loader.dart';

class TripErrorTypes {
  static const String tripNotFound = 'TripNotFound';
  static const String spotsUnavailable = 'SpotsUnavailable';
  static const String plannerDisabled = 'TripPlannerDisabled';
  static const String cityNotFound = 'CityNotFound';
  static const String citiesUnavailable = 'TripCitiesUnavailable';
  static const String concurrentUpdate = 'CONCURRENT_UPDATE';
  static const String tripNotEnded = 'TripNotEnded';
  static const String tripNeedsUpdate = 'TripNeedsUpdate';
  static const String tripCompleted = 'TripCompleted';
  static const String travelDateChanged = 'TravelDateChanged';
  static const String journeyInTrip = 'JourneyInTrip';
  static const String journeyNotInPlan = 'JourneyNotInPlan';
  static const String routeMismatch = 'RouteMismatch';
  static const String journeyNotFound = 'JourneyNotFound';
  static const String noStayNight = 'NoStayNight';
  static const String daysAcrossCities = 'DaysAcrossCities';
  static const String tooManySpotsPerDay = 'TooManySpotsPerDay';
  static const String tooManySpotsForDays = 'TooManySpotsForDays';
  static const String nameInvalid = 'TripNameInvalid';
  static const String tripChanged = 'TripChanged';
  static const String tripArchived = 'TripArchived';
}

class TripCitySupply {
  final String? districtId;
  final int listedStays;
  final int listedDrivers;

  const TripCitySupply({this.districtId, int stays = 0, int drivers = 0})
      : listedStays = stays,
        listedDrivers = drivers;

  static bool _tabOn(int index) =>
      !Get.isRegistered<TabConfigController>() || TabConfigController.to.isActiveForIndex(index);

  int get stays => _tabOn(AppTabs.stays) ? listedStays : 0;

  int get drivers => _tabOn(AppTabs.taxi) ? listedDrivers : 0;

  bool get isEmpty => stays == 0 && drivers == 0;

  factory TripCitySupply.fromJson(Map<String, dynamic> json) => TripCitySupply(
        districtId: json['districtId'] as String?,
        stays: (json['stays'] as num?)?.toInt() ?? 0,
        drivers: (json['drivers'] as num?)?.toInt() ?? 0,
      );
}

class TripRepository {
  const TripRepository();

  Map<String, dynamic> _data(Map<String, dynamic> res) {
    final data = res['data'];
    return data is Map<String, dynamic> ? data : const {};
  }

  static String? _versionTag;
  static Map<String, dynamic>? _versionData;

  // Conditional GET: a 304 reuses the last answer of this process.
  static Future<TripCityVersion>? _versionInFlight;

  // Single flight: the map pack service and the city catalog share one call.
  Future<TripCityVersion> citiesVersion({bool once = false}) {
    final pending = _versionInFlight;
    if (pending != null) return pending;
    final f = _citiesVersion(once);
    _versionInFlight = f;
    return f.whenComplete(() {
      if (identical(_versionInFlight, f)) _versionInFlight = null;
    });
  }

  Future<TripCityVersion> _citiesVersion(bool once) async {
    final tag = _versionTag;
    final last = _versionData;
    final res = await withRetry(
        () => ApiService.getRaw('/trips/cities/version', headers: tag != null && last != null ? {'If-None-Match': tag} : null),
        once: once);
    if (res.statusCode == 304 && last != null) return TripCityVersion.fromJson(last);
    final data = _data(_body(res.data));
    final etag = res.headers.value('etag');
    if (etag != null && etag.isNotEmpty && data.isNotEmpty) {
      _versionTag = etag;
      _versionData = data;
    }
    return TripCityVersion.fromJson(data);
  }

  // First page of the unfiltered city list; null page = 304 (the list behind [etag] is unchanged).
  Future<({TripCityPage? page, String? etag})> citiesFirstPage({required String? etag, int pageSize = TripConstants.citiesPageSize}) async {
    final res = await ApiService.getRaw('/trips/cities',
        params: {'page': 1, 'pageSize': pageSize}, headers: etag == null || etag.isEmpty ? null : {'If-None-Match': etag});
    if (res.statusCode == 304) return (page: null, etag: etag);
    return (page: TripCityPage.fromJson(_data(_body(res.data))), etag: res.headers.value('etag'));
  }

  static Map<String, dynamic> _body(Object? data) => data is Map<String, dynamic> ? data : const {};

  Future<TripCityPage> cities({int page = 1, int pageSize = TripConstants.citiesPageSize, String? q, bool once = false}) async =>
      TripCityPage.fromJson(_data(await withRetry(() => ApiService.get('/trips/cities', params: {
            'page': page,
            'pageSize': pageSize,
            'q': ?q,
          }), once: once)));

  Future<TripSpotsPage> spots(int cityKey, {String? cursor, int pageSize = TripConstants.spotsPageSize}) async =>
      TripSpotsPage.fromJson(_data(await withRetry(() => ApiService.get('/trips/cities/$cityKey/spots', params: {
            'cursor': ?cursor,
            'pageSize': pageSize,
          }))));

  Future<SpotDetail> spotDetail(int cityKey, String spotId) async => SpotDetail.fromJson(
      _data(await withRetry(() => ApiService.get('/trips/cities/$cityKey/spots/${Uri.encodeComponent(spotId)}'))));


  Future<TripCitySupply> citySupply(int cityKey) async =>
      TripCitySupply.fromJson(_data(await withRetry(() => ApiService.get('/trips/cities/$cityKey/supply'))));
}
