import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_places.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;

import '../outings/page/outing_page_test_kit.dart';

export '../outings/page/outing_page_test_kit.dart';

const EventCityRef nainital = EventCityRef(key: 210000001, name: 'Nainital');
const EventCityRef goa = EventCityRef(key: 5, name: 'Goa');

class HapLoc extends LocationController {
  int rechecks = 0;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> refreshOnResume({bool force = false}) async => rechecks++;
}

/// `/social/me` stand-in: limits (nearMe, travelMode) and the stored event city.
class HapMe extends SocialMeController {
  HapMe({bool nearMe = false, bool travelMode = false, EventCityRef? city = nainital}) : super(api: const SocialMeApi()) {
    set(nearMe: nearMe, travelMode: travelMode, city: city);
  }

  void set({bool nearMe = false, bool travelMode = false, EventCityRef? city = nainital}) =>
      me.value = SocialMe(itemLimits: hapLimits(nearMe: nearMe, travelMode: travelMode), eventCity: city);

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> load() async {}

  @override
  Future<void> refreshQuiet() async {}
}

SeekerItemLimits hapLimits({bool nearMe = false, bool travelMode = false}) => SeekerItemLimits(
      plans: const KindLimit(limit: 4, used: 0),
      events: const KindLimit(limit: 2, used: 0),
      joinRequests: const KindLimit(limit: 3, used: 0),
      planStateWire: 'Free',
      nearMe: nearMe,
      travelMode: travelMode,
      canUpgrade: true,
    );

const DistrictRef ownDistrict = DistrictRef(id: 'd-own', name: 'Nainital');

/// `PUT /social/me/event-city` stand-in: [district] null = the point lies in no active district; [fail] = the call fails.
class HapMeApi extends SocialMeApi {
  HapMeApi({this.city = nainital, this.district = ownDistrict, this.fail = false});

  EventCityRef? city;
  DistrictRef? district;
  bool fail;
  int puts = 0;

  @override
  Future<BuddyResult<EventCityResult>> setEventCity(GeoPoint point) async {
    puts++;
    if (fail) return const BuddyFailed<EventCityResult>(message: 'Server error');
    return BuddyOk(EventCityResult(
      eventCity: city,
      available: true,
      withinGuard: city != null,
      district: district,
      inDistrict: district != null,
    ));
  }
}

/// Registers the location stand-in: GPS on with a fix by default.
HapLoc installLoc({bool gps = true, bool permission = true, bool unsupported = false, bool fix = true}) {
  final l = HapLoc();
  l.gpsEnabled.value = gps;
  l.locationPermissionGranted.value = permission;
  l.districtUnavailable.value = unsupported;
  l.locationLoading.value = false;
  if (fix) l.userLocation.value = const LatLng(29.38, 79.45);
  l.selectedDistrict.value = DistrictModel(id: 'd-own', name: 'Nainital', isActive: true);
  return Get.put<LocationController>(l) as HapLoc;
}

Map<String, dynamic> personJson(String id, {String? name}) =>
    {'userId': id, 'name': name ?? 'Person $id', 'initial': 'P', 'activeLine': 'Active today', 'plus': false};

Map<String, dynamic> eventJson(String id, {String title = 'Lake clean-up', String? place = 'Tallital Boat Club', String eventAt = '2030-12-05T12:30:00Z'}) => {
      ...cardJson(id, kind: 'event', title: title, myState: 'none', when: {'mode': 'at', 'eventAt': eventAt}),
      'placeName': place,
    };

Map<String, dynamic> happeningJson({
  String? districtId = 'd-own',
  String districtName = 'Nainital',
  bool own = true,
  String state = 'open',
  int people = 3,
  int locked = 0,
  int events = 2,
  String prefix = 'e',
  String? next,
}) =>
    {
      'district': districtId == null ? null : {'id': districtId, 'name': districtName},
      'own': own,
      'people': {
        'state': state,
        'items': state == 'open' ? [for (var i = 0; i < people; i++) personJson('p$i')] : const [],
        'lockedCount': state == 'open' ? 0 : locked,
        'more': false,
      },
      'events': {
        'items': [for (var i = 0; i < events; i++) eventJson('$prefix$i', title: 'Event $prefix$i')],
        'nextCursor': next,
      },
    };

DioException offlineError(String path) => DioException(requestOptions: RequestOptions(path: path), type: DioExceptionType.connectionError);

/// Own district answer, a teleport answer per city key; [teleportRefused] = 403 travelMode for any city key.
void serveHappening(
  FakeOutingTransport t, {
  Map<String, dynamic>? own,
  Map<int, Map<String, dynamic>> cities = const {},
  bool locationRequired = false,
  bool teleportRefused = false,
  bool failed = false,
  bool offline = false,
}) {
  t.when('GET', OutingPaths.happening, (c) {
    final city = c.params?['cityKey'] as int?;
    if (offline) throw offlineError(OutingPaths.happening);
    if (failed) throw refusal(OutingPaths.happening, 500, 'ServerError');
    if (city == null) {
      if (locationRequired) throw refusal(OutingPaths.happening, 409, 'LocationRequired');
      return envelope(own ?? happeningJson());
    }
    if (teleportRefused) {
      throw refusal(OutingPaths.happening, 403, 'PlusRequired', {'feature': 'travelMode', 'canUpgrade': true, 'planState': 'Free'});
    }
    return envelope(cities[city] ?? happeningJson(districtId: 'd-$city', districtName: 'District $city', own: false, prefix: 'c$city'));
  });
}

/// Event pages of a district: page n has [perPage] events and a cursor until [pages].
void serveEventPages(FakeOutingTransport t, {int perPage = 2, int pages = 3}) {
  t.when('GET', OutingPaths.feed, (c) {
    final cursor = c.params?['cursor'] as String?;
    final n = cursor == null ? 0 : int.parse(cursor);
    return envelope({
      'items': [for (var i = 0; i < perPage; i++) eventJson('pg$n-$i', title: 'Paged $n $i')],
      'nextCursor': n + 1 < pages ? '${n + 1}' : null,
    });
  });
}

int happeningCalls(FakeOutingTransport t) => t.calls.where((c) => c.path == OutingPaths.happening).length;

void useRepo(FakeOutingTransport t) => OutingRepository.instance = repoWith(t);

HapMe installMe({bool nearMe = false, bool travelMode = false, EventCityRef? city = nainital}) =>
    Get.put<SocialMeController>(HapMe(nearMe: nearMe, travelMode: travelMode, city: city)) as HapMe;
