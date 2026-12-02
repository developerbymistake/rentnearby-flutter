import 'package:flutter/foundation.dart';

import '../../../../design/design.dart';
import '../../../trip/data/trip_city_catalog.dart';
import '../../../trip/models/trip_city_model.dart';

enum CityPickerLoad { loading, failed, done }

/// The ONE local city search of the app (create frame 1, Explore place search S3): catalog Ready cities, popular rows
/// while the query is empty, debounced typing, loading / failed / retry. No request per key: the catalog is local.
class CityPickerLogic extends ChangeNotifier {
  CityPickerLogic({TripCityCatalog? catalog, this.browseMax = defaultBrowseMax, Duration? debounce})
      : catalog = catalog ?? TripCityCatalog.to,
        _debounce = debounce == null ? FlowDebounce() : FlowDebounce(debounce);

  /// Rows shown while the search is empty.
  static const int defaultBrowseMax = 12;

  final TripCityCatalog catalog;
  final int browseMax;
  final FlowDebounce _debounce;

  String _query = '';
  List<TripCityModel> _items = const [];
  CityPickerLoad _load = CityPickerLoad.loading;
  bool _started = false;
  bool _disposed = false;

  String get query => _query;
  List<TripCityModel> get items => _items;
  CityPickerLoad get load => _load;
  bool get browsing => _query.trim().isEmpty;

  /// Shows the disk copy at once, then revalidates the catalog.
  void start() {
    if (_started) return;
    _started = true;
    catalog.warmFromDisk();
    _items = find('');
    _load = _items.isEmpty ? CityPickerLoad.loading : CityPickerLoad.done;
    _fetch();
  }

  Future<void> _fetch() async {
    try {
      await catalog.load();
      if (_disposed) return;
      _items = find(_query);
      _load = CityPickerLoad.done;
    } catch (_) {
      if (_disposed) return;
      _items = find(_query);
      _load = _items.isEmpty ? CityPickerLoad.failed : CityPickerLoad.done;
    }
    notifyListeners();
  }

  void retry() {
    _load = CityPickerLoad.loading;
    notifyListeners();
    _fetch();
  }

  List<TripCityModel> find(String q) {
    if (q.trim().isNotEmpty) return catalog.ready(q);
    final all = catalog.ready('');
    final popular = [for (final c in all) if (c.isPopularDestination) c];
    return (popular.isEmpty ? all : popular).take(browseMax).toList();
  }

  void search(String v) => _debounce(() {
        if (_disposed) return;
        _query = v;
        _items = find(v);
        notifyListeners();
      });

  @override
  void dispose() {
    _disposed = true;
    _debounce.dispose();
    super.dispose();
  }
}
