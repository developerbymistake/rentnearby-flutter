import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../trip/data/trip_city_catalog.dart';
import '../../../trip/models/trip_city_model.dart';
import '../../../trip/trip_strings.dart';
import '../../../trip/widgets/trip_city_art.dart';
import '../../../trip/widgets/trip_city_sheet.dart';
import '../../controllers/outing_create_controller.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';
import 'city_picker_logic.dart';

/// Frame 1: one city of our own list (search, Popular rows). Body of `TripCitySheet` (catalog, Ready cities, loading
/// rows, retry state) in the create step.
class CityStep extends StatefulWidget {
  const CityStep({super.key, required this.c, this.catalog});

  final OutingCreateController c;
  final TripCityCatalog? catalog;

  static const Key searchKey = ValueKey('city_search');
  static Key rowKey(int cityKey) => ValueKey('city_$cityKey');

  /// Rows shown while the search is empty.
  static const int browseMax = CityPickerLogic.defaultBrowseMax;

  @override
  State<CityStep> createState() => _CityStepState();
}

class _CityStepState extends State<CityStep> {
  final _search = TextEditingController();
  late final CityPickerLogic _logic = CityPickerLogic(catalog: widget.catalog, browseMax: CityStep.browseMax);

  ListingTone get tone => OutingLook.plan;

  @override
  void initState() {
    super.initState();
    _logic.addListener(_changed);
    _logic.start();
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
    _logic.removeListener(_changed);
    _logic.dispose();
    _search.dispose();
    super.dispose();
  }

  Widget _row(TripCityModel city) => Obx(() => CityRow(
        rowKey: CityStep.rowKey(city.cityKey),
        city: city,
        tone: tone,
        selected: widget.c.draft.value.city?.key == city.cityKey,
        onTap: () => widget.c.pickCity(city),
      ));

  List<Widget> _list() {
    final items = _logic.items;
    if (items.isEmpty) {
      if (_logic.load == CityPickerLoad.loading) {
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
    return [for (final c in items) _row(c)];
  }

  @override
  Widget build(BuildContext context) => FlowBody(
        children: [
          BigInputField(
            fieldKey: CityStep.searchKey,
            controller: _search,
            tone: tone,
            hint: OutingStrings.searchCity,
            leadingIcon: Icons.search_rounded,
            action: TextInputAction.search,
            onSubmitted: _logic.search,
          ),
          if (_logic.browsing && _logic.items.isNotEmpty) const TipsTitle(OutingStrings.popular) else Gap.v(16),
          ..._list(),
        ],
      );
}

/// One city card of a city step: cover or art, name, state, chevron.
class CityRow extends StatelessWidget {
  const CityRow({super.key, required this.rowKey, required this.city, required this.tone, required this.selected, required this.onTap});

  final Key rowKey;
  final TripCityModel city;
  final ListingTone tone;
  final bool selected;
  final VoidCallback onTap;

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
          sub: city.stateName.isEmpty ? city.placeLine : city.stateName,
          selected: selected,
          leading: _thumb(),
          trailing: Icon(Icons.chevron_right_rounded, size: DS.s(24), color: Ink3D.hint),
          semanticsLabel: city.name,
          onTap: onTap,
        ),
      );
}
