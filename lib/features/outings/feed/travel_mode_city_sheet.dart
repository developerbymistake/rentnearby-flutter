import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../utils/input_formatters.dart';
import '../../trip/data/trip_city_catalog.dart';
import '../../trip/models/trip_city_model.dart';
import '../models/outing_places.dart';
import '../outing_look.dart';
import '../outing_strings.dart';

/// P12 Travel mode (Plus): pick a city to browse its events. The list is the city catalog already on the phone
/// (search is local, no request per key); the pick is only for this feed, the stored event city stays the GPS city.
class TravelModeCitySheet extends StatefulWidget {
  const TravelModeCitySheet({super.key, required this.homeCity, this.catalog, this.title, this.line, this.info});

  final String? homeCity;
  final TripCityCatalog? catalog;

  /// Words of a caller that shows more than events; null = the events wording.
  final String? title;
  final String? line;
  final String Function(String city)? info;

  static const Key searchKey = ValueKey('travel_mode_search');
  static const Key emptyKey = ValueKey('travel_mode_empty');

  static Key rowKey(int cityKey) => ValueKey('travel_mode_city_$cityKey');

  static Future<EventCityRef?> show(BuildContext context,
          {String? homeCity, TripCityCatalog? catalog, String? title, String? line, String Function(String city)? info}) =>
      Sheet3D.show<EventCityRef>(context,
          builder: (_) => TravelModeCitySheet(homeCity: homeCity, catalog: catalog, title: title, line: line, info: info));

  @override
  State<TravelModeCitySheet> createState() => _TravelModeCitySheetState();
}

class _TravelModeCitySheetState extends State<TravelModeCitySheet> {
  final _search = TextEditingController();
  final _debounce = FlowDebounce();
  late final TripCityCatalog _catalog = widget.catalog ?? TripCityCatalog.to;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _catalog.warmFromDisk();
    if (!_catalog.hasData) {
      _catalog.load().then((_) {
        if (mounted) setState(() {});
      }, onError: (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _debounce.dispose();
    _search.dispose();
    super.dispose();
  }

  List<TripCityModel> get _cities {
    final q = _q.trim();
    if (q.isEmpty) {
      final popular = _catalog.popular();
      return popular.isNotEmpty ? popular : _catalog.search('').take(TripCityCatalog.searchCap).toList();
    }
    return _catalog.search(q).take(TripCityCatalog.searchCap).toList();
  }

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.event;
    final home = widget.homeCity;
    final cities = _cities;
    return Sheet3D(
      tone: tone,
      title: OutingStrings.travelMode,
      size: SheetSize.list,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(header: true, child: Text(widget.title ?? OutingStrings.eventsAnyCity, style: Ink3D.text(22, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
          Gap.v(4),
          Text(widget.line ?? OutingStrings.pickCityEvents, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
          Gap.v(14),
          SheetSearchField(
            key: TravelModeCitySheet.searchKey,
            tone: tone,
            controller: _search,
            hint: OutingStrings.searchCity,
            inputFormatters: noEmojiInputFormatters,
            onChanged: (v) => _debounce(() {
              if (mounted) setState(() => _q = v);
            }),
          ),
          if (home != null && home.isNotEmpty) ...[Gap.v(12), InfoNote(text: (widget.info ?? OutingStrings.travelModeInfo)(home), tone: tone)],
          Gap.v(12),
          if (cities.isEmpty)
            Padding(
              key: TravelModeCitySheet.emptyKey,
              padding: DS.gapInsets(t: 20, b: 20),
              child: Column(
                children: [
                  Text(OutingStrings.noCityTitle, textAlign: TextAlign.center, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                  Gap.v(4),
                  Text(OutingStrings.noCityTravelLine, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
                ],
              ),
            )
          else
            for (final c in cities)
              Padding(
                key: TravelModeCitySheet.rowKey(c.cityKey),
                padding: DS.gapInsets(b: 12),
                child: TallRow(
                  tone: tone,
                  title: c.name,
                  sub: c.stateName,
                  leading: ClipRRect(
                    borderRadius: DS.circular(14),
                    child: KitPhoto(url: c.cover, width: DS.s(56), height: DS.s(56), tone: ListingPalette.sunrise.tone, asset: TravelIcon.map, iconSize: 26),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, size: DS.s(22), color: Ink3D.hint),
                  onTap: () => Navigator.of(context).pop(EventCityRef(key: c.cityKey, name: c.name)),
                ),
              ),
        ],
      ),
    );
  }
}
