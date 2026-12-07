import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../../widgets/empty_section_line.dart';
import '../../../explore/search/place_index_store.dart';
import '../../../explore/search/place_search_logic.dart';
import '../../../explore/search/search_strings.dart';
import '../../../trip/data/trip_city_catalog.dart';
import '../../../trip/models/trip_city_model.dart';
import '../../../trip/trip_strings.dart';
import '../../../trip/widgets/trip_city_art.dart';
import '../../../trip/widgets/trip_city_sheet.dart';
import '../../controllers/outing_create_controller.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';
import '../../../rides/ride_strings.dart';
import 'city_picker_logic.dart';

/// Frame 1 (and the ride destination, ride frame 1): one city of our own list (search, Popular rows). Body of `TripCitySheet` (catalog, Ready cities, loading
/// rows, retry state) in the create step.
class CityStep extends StatefulWidget {
  const CityStep({super.key, required this.c, this.catalog, this.index});

  final OutingCreateController c;
  final TripCityCatalog? catalog;
  final PlaceIndexStore? index;

  static const Key searchKey = ValueKey('city_search');
  static Key rowKey(int cityKey) => ValueKey('city_$cityKey');
  static Key spotKey(String spotId) => ValueKey('city_spot_$spotId');

  /// Rows shown while the search is empty.
  static const int browseMax = CityPickerLogic.defaultBrowseMax;

  @override
  State<CityStep> createState() => _CityStepState();
}

class _CityStepState extends State<CityStep> {
  final _search = TextEditingController();
  late final PlaceSearchLogic _places = PlaceSearchLogic(catalog: widget.catalog, index: widget.index);
  CityPickerLogic get _logic => _places.cities;

  ListingTone get tone => OutingLook.plan;
  bool get _ride => widget.c.kind == OutingKind.ride;

  @override
  void initState() {
    super.initState();
    _places.addListener(_changed);
    _places.start();
    _search.addListener(_onText);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  String _typed = '';

  void _onText() {
    if (_search.text == _typed) return;
    _typed = _search.text;
    _logic.search(_typed);
  }

  @override
  void dispose() {
    _places.removeListener(_changed);
    _places.dispose();
    _search.dispose();
    super.dispose();
  }

  Widget _row(TripCityModel city) => Obx(() => CityRow(
        rowKey: CityStep.rowKey(city.cityKey),
        city: city,
        tone: tone,
        selected: widget.c.isPickedCity(city),
        onTap: () => widget.c.pickCity(city),
      ));

  Widget _spotRow(PlaceHit hit) => Obx(() {
        final (:place, :city) = hit;
        final id = place.spotId!;
        return SpotRow(
          rowKey: CityStep.spotKey(id),
          place: place,
          city: city,
          tone: tone,
          selected: widget.c.draft.value.spot?.spotId == id,
          onTap: () => widget.c.pickSpot(city, OutingSpot(spotId: id, name: place.name)),
        );
      });

  Widget _heading(String text) => Padding(
        padding: DS.gapInsets(l: 2, t: 20, r: 2, b: 11),
        child: Semantics(header: true, child: Text(text, style: Ink3D.text(16, FontWeight.w600, Ink3D.title, letterSpacing: 0))),
      );

  Widget _noneLine(String text) => EmptySectionLine(text, padding: DS.gapInsets(l: 2, r: 2, b: 12));

  bool get _found => _logic.items.isNotEmpty || _places.places.any((h) => h.place.spotId != null);

  List<Widget> _list() {
    final items = _logic.items;
    // Only a spot with an id can be planned on; an older index has none.
    final spots = [for (final h in _places.places) if (h.place.spotId != null) h];
    final index = _places.index;
    final lookingUp = !_logic.browsing && _places.wantsPlaces;
    final failed = lookingUp && index.state == PlaceIndexState.failed && _logic.load == CityPickerLoad.done;
    final searching = lookingUp && index.state == PlaceIndexState.loading;
    if (items.isEmpty && spots.isEmpty && !failed) {
      if (_logic.load == CityPickerLoad.loading || (searching && _logic.load == CityPickerLoad.done)) {
        return [
          Container(
            decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(FlowLook.rowRadius), boxShadow: FlowLook.cardIdle()),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [for (var i = 0; i < 4; i++) const SkeletonListRow()]),
          ),
        ];
      }
      if (_logic.load == CityPickerLoad.failed) {
        return [
          StateCard3D(
            tone: tone,
            art: ListingArt.worldMap,
            layout: StateLayout.plain,
            title: TripStrings.citiesFailed,
            message: TripStrings.checkConnection,
            actionLabel: OutingStrings.retry,
            onAction: _logic.retry,
          ),
        ];
      }
      return [StateCard3D(tone: tone, art: ListingArt.compass, layout: StateLayout.plain, title: OutingStrings.noCityTitle, message: OutingStrings.noCityLine)];
    }
    if (_logic.browsing) return [for (final c in items) _row(c)];
    final canSpot = lookingUp && index.places.any((p) => p.spotId != null);
    return [
      _heading(SearchStrings.cities),
      for (final c in items) _row(c),
      if (items.isEmpty && _logic.load == CityPickerLoad.done) _noneLine(OutingStrings.noCityTitle),
      if (failed) ...[
        _heading(SearchStrings.places),
        Wrap(
          spacing: DS.gh(10),
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [Text(SearchStrings.placesFailed, style: EmptySectionLine.style), TextLink(label: OutingStrings.retry, onTap: _places.retryPlaces)],
        ),
      ] else if (canSpot) ...[
        _heading(SearchStrings.places),
        for (final h in spots) _spotRow(h),
        if (spots.isEmpty) _noneLine(OutingStrings.noPlaceTitle),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final popular = _logic.browsing && _logic.items.isNotEmpty;
    return FlowBody(
      children: [
        BigInputField(
          fieldKey: CityStep.searchKey,
          controller: _search,
          tone: tone,
          hint: _ride ? RideStrings.searchDestination : OutingStrings.searchCityOrPlace,
          leadingIcon: Icons.search_rounded,
          action: TextInputAction.search,
          onSubmitted: _logic.search,
        ),
        if (popular) TipsTitle(_ride ? RideStrings.popularDestinations : OutingStrings.popular) else if (_logic.browsing || !_found) Gap.v(16),
        ..._list(),
      ],
    );
  }
}

/// One city card of a city step: cover or art, name, state, chevron.
class CityRow extends StatelessWidget {
  const CityRow({super.key, required this.rowKey, required this.city, required this.tone, required this.selected, required this.onTap, this.km, this.mark, this.sub});

  final Key rowKey;
  final TripCityModel city;
  final ListingTone tone;
  final bool selected;
  final VoidCallback onTap;

  /// Event list: distance text in place of the chevron, letters of the name to colour, own sub line.
  final String? km;
  final (int, int)? mark;
  final String? sub;

  Widget _thumb() {
    final cover = city.cover;
    final size = DS.s(56);
    if (cover != null) {
      return KitPhoto(url: cover, width: size, height: size, radius: DS.circular(14), tone: TripCityArt.toneOf(city.cityKey), asset: TravelIcon.map, iconSize: 20);
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tone.tint, borderRadius: DS.circular(14)),
      child: Art3D(asset: TripCitySheet.artOf(city), size: 40, shadowOffset: const Offset(2, 3), shadowBlur: 3),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(b: 12),
        child: TallRow(
          key: rowKey,
          tone: tone,
          title: city.name,
          titleMark: mark,
          sub: sub ?? (city.stateName.isEmpty ? city.placeLine : city.stateName),
          selected: selected,
          leading: _thumb(),
          trailing: km != null
              ? Text(km!, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, letterSpacing: 0))
              : Icon(Icons.chevron_right_rounded, size: DS.s(24), color: Ink3D.hint),
          semanticsLabel: city.name,
          onTap: onTap,
        ),
      );
}

class SpotRow extends StatelessWidget {
  const SpotRow({super.key, required this.rowKey, required this.place, required this.city, required this.tone, required this.selected, required this.onTap});

  final Key rowKey;
  final PlaceName place;
  final TripCityModel city;
  final ListingTone tone;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(b: 12),
        child: TallRow(
          key: rowKey,
          tone: tone,
          title: place.name,
          sub: [city.name, city.stateName].where((s) => s.isNotEmpty).join(' · '),
          selected: selected,
          leading: Container(
            width: DS.s(56),
            height: DS.s(56),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: tone.tint, borderRadius: DS.circular(14)),
            child: Art3D(asset: PlaceSearchLogic.artOf(place.category), size: 40, shadowOffset: const Offset(2, 3), shadowBlur: 3),
          ),
          trailing: Icon(Icons.chevron_right_rounded, size: DS.s(24), color: Ink3D.hint),
          semanticsLabel: '${place.name}, ${city.name}',
          onTap: onTap,
        ),
      );
}
