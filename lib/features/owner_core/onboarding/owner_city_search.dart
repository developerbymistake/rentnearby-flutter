import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../utils/input_formatters.dart';
import '../../../widgets/location_switch_sheet.dart';
import '../../nearby/widgets/place_search_bar.dart';
import '../../trip/data/trip_city_catalog.dart';
import '../../trip/models/trip_city_model.dart';
import '../../explore/search/place_index_store.dart';
import '../../trip/data/spot_gallery_loader.dart';
import '../../trip/data/trip_repository.dart';
import '../../../utils/app_toast.dart';

class StayCitySearchStrings {
  static const String searchCity = 'Search city or place';
  static const String sheetTitle = 'Find your place';
  static const String sheetSub = 'Cities and places in your district';
  static const String citiesFailed = 'Could not load cities';
  static const String noCities = 'No cities yet';
  static const String noCitiesHere = 'No cities in your district yet';
  static const String clear = 'Clear search';
  static String noCityMatch(String q) => 'Nothing matches "$q"';
  static const String placeFailed = 'Could not open this place';
}

typedef CityOrPlace = ({TripCityModel city, PlaceName? place});

class StayCitySearchBar extends StatelessWidget {
  const StayCitySearchBar(
      {super.key,
      required this.onTap,
      this.label,
      this.onClear,
      this.hint = StayCitySearchStrings.searchCity,
      this.clearLabel = StayCitySearchStrings.clear});

  final String hint;
  final String clearLabel;
  final String? label;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => PlaceSearchBarView(
        compact: true,
        label: label,
        hint: hint,
        clearLabel: clearLabel,
        onTap: onTap,
        onClear: onClear,
      );
}

class StayCitySearchSheet extends StatefulWidget {
  const StayCitySearchSheet({super.key, this.catalog, this.allow, this.selectedKey});

  final TripCityCatalog? catalog;
  final bool Function(TripCityModel city)? allow;
  final int? selectedKey;

  static Future<CityOrPlace?> pick(BuildContext context, {bool Function(TripCityModel city)? allow, int? selectedKey}) =>
      Sheet3D.show<CityOrPlace>(
        context,
        builder: (_) => StayCitySearchSheet(allow: allow, selectedKey: selectedKey),
      );

  @visibleForTesting
  static Future<SpotDetail> Function(int cityKey, String spotId) spotDetail = const TripRepository().spotDetail;

  /// The name and map point of the picked city or place; null when nothing was picked or the place would not load.
  static Future<({String name, double latitude, double longitude})?> pickPoint(BuildContext context,
      {bool Function(TripCityModel city)? allow}) async {
    final hit = await pick(context, allow: allow);
    if (hit == null) return null;
    final place = hit.place;
    if (place == null) return (name: hit.city.name, latitude: hit.city.latitude, longitude: hit.city.longitude);
    try {
      final spot = (await spotDetail(hit.city.cityKey, place.spotId!)).spot;
      if (spot != null) return (name: place.name, latitude: spot.latitude, longitude: spot.longitude);
    } catch (_) {}
    AppToast.error(StayCitySearchStrings.placeFailed);
    return null;
  }

  @override
  State<StayCitySearchSheet> createState() => _StayCitySearchSheetState();
}

class _StayCitySearchSheetState extends State<StayCitySearchSheet> {
  static final ListingTone _tone = ListingTone.indigo;
  final _searchCtrl = TextEditingController();
  late final TripCityCatalog _catalog = widget.catalog ?? TripCityCatalog.to;
  late final PlaceIndexStore _index = PlaceIndexStore.instance;
  List<TripCityModel> _items = const [];
  String _query = '';
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _catalog.warmFromDisk();
    _items = _find('');
    _loading = _items.isEmpty;
    _load();
    _index.addListener(_indexChanged);
    _index.load();
  }

  void _indexChanged() {
    if (mounted) setState(() {});
  }

  // Places of the cities this search may list, for the typed text.
  List<CityOrPlace> _places() {
    if (_query.trim().isEmpty || _index.places.isEmpty) return const [];
    final allow = widget.allow;
    final cities = {
      for (final c in _catalog.search(''))
        if (allow == null || _allowed.putIfAbsent(c.cityKey, () => allow(c))) c.cityKey: c,
    };
    return [
      for (final p in _index.match(_query, cities.containsKey))
        if (p.spotId != null) (city: cities[p.cityKey]!, place: p),
    ];
  }

  @override
  void dispose() {
    _index.removeListener(_indexChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  final _allowed = <int, bool>{};

  // District filter runs before the search cap so in-district matches are never cut.
  List<TripCityModel> _find(String q) {
    final allow = widget.allow;
    if (allow == null) return _catalog.ready(q);
    final out = <TripCityModel>[];
    for (final c in _catalog.search(q)) {
      if (!_allowed.putIfAbsent(c.cityKey, () => allow(c))) continue;
      out.add(c);
      if (out.length >= TripCityCatalog.searchCap && q.trim().isNotEmpty) break;
    }
    return out;
  }

  Future<void> _load() async {
    try {
      await _catalog.load();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = false;
        _items = _find(_query);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _items = _find(_query);
        _failed = !_catalog.hasData;
      });
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _failed = false;
    });
    _load();
  }

  void _onSearch(String v) => setState(() {
        _query = v;
        _items = _find(v);
      });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: listSheetHeight(context, DS.s(615)),
      child: Sheet3D(
        tone: _tone,
        art: ListingArt.worldMap,
        centerTitle: false,
        scrollable: false,
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetListHeader(tone: _tone, title: StayCitySearchStrings.sheetTitle, subtitle: StayCitySearchStrings.sheetSub),
            SheetSearchField(
              tone: _tone,
              controller: _searchCtrl,
              hint: StayCitySearchStrings.searchCity,
              leadingArt: ListingArt.search,
              inputFormatters: noEmojiInputFormatters,
              onChanged: _onSearch,
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final places = _places();
    if (_items.isEmpty && places.isEmpty) {
      if (_loading) return sheetSkeleton(twoLines: true);
      if (_failed) return sheetStateView(_tone, StayCitySearchStrings.citiesFailed, onRetry: _retry);
      final q = _query.trim();
      final empty = widget.allow != null && _catalog.ready('').isNotEmpty ? StayCitySearchStrings.noCitiesHere : StayCitySearchStrings.noCities;
      return sheetStateView(_tone, q.isEmpty ? empty : StayCitySearchStrings.noCityMatch(q));
    }
    return ListView.builder(
      padding: DS.insets(t: 4, b: 8),
      itemCount: _items.length + places.length,
      itemBuilder: (_, i) {
        if (i >= _items.length) {
          final hit = places[i - _items.length];
          return SheetListRow(
            key: ValueKey('stay_place_${hit.place!.spotId}'),
            tone: _tone,
            title: hit.place!.name,
            subtitle: hit.city.name,
            selected: false,
            divider: i > 0,
            onTap: () => Navigator.pop<CityOrPlace>(context, hit),
          );
        }
        final c = _items[i];
        final line = c.placeLine;
        return SheetListRow(
          key: ValueKey('stay_city_${c.cityKey}'),
          tone: _tone,
          title: c.name,
          subtitle: line.isEmpty ? null : line,
          selected: c.cityKey == widget.selectedKey,
          divider: i > 0,
          onTap: () => Navigator.pop<CityOrPlace>(context, (city: c, place: null)),
        );
      },
    );
  }
}
