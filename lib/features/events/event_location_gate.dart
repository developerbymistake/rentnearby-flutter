import 'package:geolocator/geolocator.dart';

import '../../config/error_messages.dart';
import '../outings/data/outing_errors.dart';
import '../outings/data/outing_repository.dart';
import '../outings/models/outing_models.dart';
import '../outings/models/outing_places.dart';

enum LocationAccess { granted, notAsked, denied }

/// Phone location seam (Geolocator in the app, a fake in tests).
abstract class DeviceLocation {
  Future<bool> serviceEnabled();
  Future<LocationAccess> access();
  Future<LocationAccess> requestAccess();
  Future<GeoPoint?> currentPoint(Duration timeLimit);
  Future<void> openAppSettings();
  Future<void> openLocationSettings();
}

class GeolocatorLocation implements DeviceLocation {
  const GeolocatorLocation();

  static const Duration knownMaxAge = Duration(minutes: 5);
  static const double knownMaxAccuracyM = 500;

  static bool usableKnown(Position? p, DateTime now) => p != null && now.difference(p.timestamp).abs() <= knownMaxAge && p.accuracy <= knownMaxAccuracyM;

  static LocationAccess _map(LocationPermission p) => switch (p) {
        LocationPermission.always || LocationPermission.whileInUse => LocationAccess.granted,
        LocationPermission.denied => LocationAccess.notAsked,
        _ => LocationAccess.denied,
      };

  @override
  Future<bool> serviceEnabled() => Geolocator.isLocationServiceEnabled();

  @override
  Future<LocationAccess> access() async => _map(await Geolocator.checkPermission());

  @override
  Future<LocationAccess> requestAccess() async {
    final p = await Geolocator.requestPermission();
    return p == LocationPermission.denied ? LocationAccess.denied : _map(p);
  }

  @override
  Future<GeoPoint?> currentPoint(Duration timeLimit) async {
    try {
      final known = await Geolocator.getLastKnownPosition();
      if (usableKnown(known, DateTime.now())) return GeoPoint(latitude: known!.latitude, longitude: known.longitude);
    } catch (_) {}
    try {
      final pos = await Geolocator.getCurrentPosition(locationSettings: LocationSettings(accuracy: LocationAccuracy.high, timeLimit: timeLimit));
      return GeoPoint(latitude: pos.latitude, longitude: pos.longitude);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}

/// The five states of E1 plus the intro and the answer (J2 step 1).
enum EventGateState { intro, checking, denied, serviceOff, noFix, notOpen, tryAgain, ready }

class EventGateOutcome {
  const EventGateOutcome(this.state, {this.cities, this.point, this.message});

  final EventGateState state;
  final DistrictCities? cities;
  final GeoPoint? point;

  /// Why the district call failed ([EventGateState.tryAgain]).
  final String? message;
}

/// Location gate of the event flow: permission, one fix (10 s), then `POST /trips/cities/district`: the cities of the
/// district the phone is in; the person picks one.
class EventLocationGate {
  EventLocationGate({DeviceLocation? device, Future<OutingResult<DistrictCities>> Function(GeoPoint point)? district})
      : device = device ?? const GeolocatorLocation(),
        _district = district ?? OutingRepository.instance.districtCities;

  static const Duration fixTimeout = Duration(seconds: 10);

  final DeviceLocation device;
  final Future<OutingResult<DistrictCities>> Function(GeoPoint point) _district;

  /// [ask] = the user tapped Allow location (the permission dialog may open); without it a first visit stops at the intro.
  Future<EventGateOutcome> check({required bool ask}) async {
    var access = await device.access();
    if (access == LocationAccess.notAsked) {
      if (!ask) return const EventGateOutcome(EventGateState.intro);
      access = await device.requestAccess();
    }
    if (access != LocationAccess.granted) return const EventGateOutcome(EventGateState.denied);
    if (!await device.serviceEnabled()) return const EventGateOutcome(EventGateState.serviceOff);
    final point = await device.currentPoint(fixTimeout);
    if (point == null) return const EventGateOutcome(EventGateState.noFix);
    final r = await _district(point);
    return switch (r) {
      OutingOk(:final value) when value.found => EventGateOutcome(EventGateState.ready, cities: value, point: point),
      OutingOk() => const EventGateOutcome(EventGateState.notOpen),
      OutingErr(:final failure) => EventGateOutcome(EventGateState.tryAgain, message: ErrorMessages.messageFor(failure)),
    };
  }
}
