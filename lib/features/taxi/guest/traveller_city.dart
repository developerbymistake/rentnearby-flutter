import 'package:maplibre_gl/maplibre_gl.dart';
import '../../../controllers/location_controller.dart';
import '../../../models/place_result_model.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/models/outing_places.dart';

typedef TaxiFromPlace = ({PlaceResult place, String districtId, String? cityId});

// GPS city only, never the browsing city.
TaxiFromPlace? travellerCity(LocationController loc) {
  final auto = loc.gpsCityOrNearest;
  if (auto != null && auto.latitude != null && auto.longitude != null) {
    return (
      place: PlaceResult(name: auto.name, subtitle: '', latLng: LatLng(auto.latitude!, auto.longitude!)),
      districtId: auto.districtId,
      cityId: auto.id,
    );
  }
  final gps = loc.userLocation.value;
  final district = loc.selectedDistrict.value;
  if (gps != null && district != null) {
    return (place: PlaceResult(name: district.name, subtitle: '', latLng: gps), districtId: district.id, cityId: null);
  }
  return null;
}

enum NearestCityState { found, miss, unavailable, offline, failed }

typedef NearestCityPin = ({NearestCityState state, int? cityKey, String? name});

// The single nearest city of a pin, from the shared NearestCityDto call (POST /trips/cities/nearest).
Future<NearestCityPin> nearestCityOf(double lat, double lng, {OutingRepository? repo}) async {
  final r = await (repo ?? OutingRepository.instance).nearestCity(GeoPoint(latitude: lat, longitude: lng));
  return switch (r) {
    OutingOk<NearestCity>(:final value) when value.found => (state: NearestCityState.found, cityKey: value.city!.key, name: value.city!.name),
    OutingOk<NearestCity>(:final value) when !value.available => (state: NearestCityState.unavailable, cityKey: null, name: null),
    OutingOk<NearestCity>() => (state: NearestCityState.miss, cityKey: null, name: null),
    OutingErr<NearestCity>(:final failure) => (
        state: switch (failure) {
          OutingUnavailable() => NearestCityState.unavailable,
          OutingOffline() => NearestCityState.offline,
          _ => NearestCityState.failed,
        },
        cityKey: null,
        name: null,
      ),
  };
}
