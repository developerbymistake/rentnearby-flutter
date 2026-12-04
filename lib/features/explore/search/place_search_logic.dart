import 'package:flutter/foundation.dart';

import '../../../design/design.dart';
import '../../outings/create/steps/city_picker_logic.dart';
import '../../trip/data/trip_city_catalog.dart';
import '../../trip/models/trip_city_model.dart';
import 'place_index_store.dart';

/// What the place page pops for a tapped place: its city (a tapped city pops the [TripCityModel] itself).
class SpotPick {
  const SpotPick({required this.city, required this.name});

  final TripCityModel city;
  final String name;
}

typedef PlaceHit = ({PlaceName place, TripCityModel city});

/// The place search page: the cities of [CityPickerLogic] (unchanged, it owns the debounce) plus the places of the index
/// for the same text.
class PlaceSearchLogic extends ChangeNotifier {
  PlaceSearchLogic({TripCityCatalog? catalog, PlaceIndexStore? index, Duration? debounce})
      : cities = CityPickerLogic(catalog: catalog, debounce: debounce),
        index = index ?? PlaceIndexStore.instance;

  final CityPickerLogic cities;
  final PlaceIndexStore index;

  List<PlaceHit> _places = const [];
  Object? _readyFor;
  Map<int, TripCityModel> _ready = const {};

  List<PlaceHit> get places => _places;

  void start() {
    cities.addListener(_update);
    index.addListener(_update);
    cities.start();
    index.load();
  }

  // Only Ready cities of the catalog; memoised on the catalog's list.
  Map<int, TripCityModel> _readyCities() {
    final data = cities.catalog.dataKey;
    if (data != null && identical(data, _readyFor)) return _ready;
    _readyFor = data;
    return _ready = {for (final c in cities.catalog.ready('')) c.cityKey: c};
  }

  void _update() {
    if (cities.browsing || index.places.isEmpty) {
      _places = const [];
    } else {
      final ready = _readyCities();
      _places = [for (final p in index.match(cities.query, ready.containsKey)) (place: p, city: ready[p.cityKey]!)];
    }
    notifyListeners();
  }

  /// The typed text is long enough for places to be looked up.
  bool get wantsPlaces => cities.query.trim().length >= PlaceIndexStore.matchMin;

  void retryPlaces() => index.load(force: true);

  /// The 3D art of a spot category; the pin where no art fits.
  static String artOf(String category) => switch (category.trim().toLowerCase()) {
        'temple' => ListingArt.hinduTemple,
        'lake' || 'ghat' => ListingArt.canoe,
        'waterfall' => ListingArt.droplet,
        'viewpoint' => ListingArt.sunriseMountains,
        'mountain' || 'peak' => ListingArt.mountain,
        'wildlife' || 'zoo' => ListingArt.tiger,
        'fort' || 'palace' || 'historic' => ListingArt.castle,
        'museum' => ListingArt.classicalBuilding,
        'bridge' => ListingArt.bridge,
        'cave' => ListingArt.rock,
        'park' => ListingArt.tree,
        'garden' => ListingArt.tulip,
        'beach' => ListingArt.beach,
        _ => ListingArt.roundPushpin,
      };

  @override
  void dispose() {
    index.removeListener(_update);
    cities.removeListener(_update);
    cities.dispose();
    super.dispose();
  }
}
