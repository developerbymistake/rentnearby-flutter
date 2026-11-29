import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../utils/input_formatters.dart';
import '../../../widgets/location_switch_sheet.dart';
import '../../nearby/widgets/place_search_bar.dart';
import '../../trip/data/trip_city_catalog.dart';
import '../../trip/models/trip_city_model.dart';

class StayCitySearchStrings {
  static const String searchCity = 'Search city';
  static const String sheetTitle = 'Find your city';
  static const String sheetSub = 'Cities with places to visit';
  static const String citiesFailed = 'Could not load cities';
  static const String noCities = 'No cities yet';
  static const String noCitiesHere = 'No cities in your district yet';
  static const String clear = 'Clear city';
  static String noCityMatch(String q) => 'No city matches "$q"';
}

class StayCitySearchBar extends StatelessWidget {
  const StayCitySearchBar({super.key, required this.onTap, this.label, this.onClear});

  final String? label;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => PlaceSearchBarView(
        compact: true,
        label: label,
        hint: StayCitySearchStrings.searchCity,
        clearLabel: StayCitySearchStrings.clear,
        onTap: onTap,
        onClear: onClear,
      );
}

class StayCitySearchSheet extends StatefulWidget {
  const StayCitySearchSheet({super.key, this.catalog, this.allow, this.selectedKey});

  final TripCityCatalog? catalog;
  final bool Function(TripCityModel city)? allow;
  final int? selectedKey;

  static Future<TripCityModel?> pick(BuildContext context, {bool Function(TripCityModel city)? allow, int? selectedKey}) =>
      Sheet3D.show<TripCityModel>(
        context,
        builder: (_) => StayCitySearchSheet(allow: allow, selectedKey: selectedKey),
      );

  @override
  State<StayCitySearchSheet> createState() => _StayCitySearchSheetState();
}

class _StayCitySearchSheetState extends State<StayCitySearchSheet> {
  static final ListingTone _tone = ListingTone.forest;
  final _searchCtrl = TextEditingController();
  late final TripCityCatalog _catalog = widget.catalog ?? TripCityCatalog.to;
  List<TripCityModel> _items = const [];
  String _query = '';
  bool _loading = false;
  bool _failed = false;
  double? _baseHeight;
  double? _baseTopPadding;

  @override
  void initState() {
    super.initState();
    _catalog.warmFromDisk();
    _items = _find('');
    _loading = _items.isEmpty;
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final media = MediaQuery.of(context);
    _baseHeight ??= media.size.height;
    _baseTopPadding ??= media.padding.top;
  }

  @override
  void dispose() {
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
      if (!c.isReady || !_allowed.putIfAbsent(c.cityKey, () => allow(c))) continue;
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
    final media = MediaQuery.of(context);
    final baseHeight = _baseHeight ?? media.size.height;
    final baseTopPadding = _baseTopPadding ?? media.padding.top;
    final maxHeight = (baseHeight - baseTopPadding) * 0.94;
    final sheetHeight = math.max(baseHeight * 0.75, DS.s(615)).clamp(0.0, maxHeight);
    return SizedBox(
      height: sheetHeight + Sheet3D.artRoom,
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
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
      ),
    );
  }

  Widget _body() {
    if (_items.isEmpty) {
      if (_loading) return sheetSkeleton(twoLines: true);
      if (_failed) return sheetStateView(_tone, StayCitySearchStrings.citiesFailed, onRetry: _retry);
      final q = _query.trim();
      final empty = widget.allow != null && _catalog.ready('').isNotEmpty ? StayCitySearchStrings.noCitiesHere : StayCitySearchStrings.noCities;
      return sheetStateView(_tone, q.isEmpty ? empty : StayCitySearchStrings.noCityMatch(q));
    }
    return ListView.builder(
      padding: DS.insets(t: 4, b: 8),
      itemCount: _items.length,
      itemBuilder: (_, i) {
        final c = _items[i];
        final line = c.placeLine;
        return SheetListRow(
          key: ValueKey('stay_city_${c.cityKey}'),
          tone: _tone,
          title: c.name,
          subtitle: line.isEmpty ? null : line,
          selected: c.cityKey == widget.selectedKey,
          divider: i > 0,
          onTap: () => Navigator.pop(context, c),
        );
      },
    );
  }
}
