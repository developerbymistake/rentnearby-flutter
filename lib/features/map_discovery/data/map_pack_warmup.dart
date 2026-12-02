import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../outings/models/outing_models.dart';
import 'map_pack_service.dart';

typedef MapPackWarm = Future<void> Function({double? lat, double? lon, Iterable<int> cityKeys});

// Downloads the user's state pack and the packs of his trip cities after login, so a map opens with spots.
class MapPackWarmup {
  final MapPackWarm _warm;
  final _workers = <Worker>[];
  bool _pointDone = false;
  Set<int> _keysDone = const {};

  MapPackWarmup({MapPackWarm? warm}) : _warm = warm ?? MapPackService.to.warm;

  void start({required Rxn<LatLng> userLocation, required RxList<Outing> trips}) {
    _onPoint(userLocation.value);
    _onTrips(trips);
    if (!_pointDone) _workers.add(ever<LatLng?>(userLocation, _onPoint));
    _workers.add(ever<List<Outing>>(trips, _onTrips));
  }

  void _onPoint(LatLng? p) {
    if (_pointDone || p == null) return;
    _pointDone = true;
    _warm(lat: p.latitude, lon: p.longitude).ignore();
  }

  void _onTrips(List<Outing> trips) {
    final keys = {for (final t in trips) if (t.city.key > 0) t.city.key};
    if (keys.isEmpty || _keysDone.containsAll(keys)) return;
    _keysDone = {..._keysDone, ...keys};
    _warm(cityKeys: keys).ignore();
  }

  void dispose() {
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
  }
}
