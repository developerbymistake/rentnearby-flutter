import 'package:geolocator/geolocator.dart';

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
  const EventGateOutcome(this.state, {this.city, this.point});

  final EventGateState state;
  final OutingCity? city;
  final GeoPoint? point;
}

/// Location gate of the event flow: permission, one fix (10 s), then `POST /trips/cities/nearest`; the app never
/// picks the city itself.
class EventLocationGate {
  EventLocationGate({DeviceLocation? device, Future<OutingResult<NearestCity>> Function(GeoPoint point)? nearest})
      : device = device ?? const GeolocatorLocation(),
        _nearest = nearest ?? OutingRepository.instance.nearestCity;

  static const Duration fixTimeout = Duration(seconds: 10);

  final DeviceLocation device;
  final Future<OutingResult<NearestCity>> Function(GeoPoint point) _nearest;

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
    final r = await _nearest(point);
    return switch (r) {
      OutingOk(:final value) when value.found => EventGateOutcome(EventGateState.ready, city: value.city, point: point),
      OutingOk(:final value) when value.available && !value.withinGuard => const EventGateOutcome(EventGateState.notOpen),
      _ => const EventGateOutcome(EventGateState.tryAgain),
    };
  }
}
