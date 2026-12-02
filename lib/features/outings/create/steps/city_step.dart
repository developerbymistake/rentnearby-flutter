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

/// Frame 1: one city of our own list (search, Popular rows). Body of `TripCitySheet` (catalog, Ready cities, loading
/// rows, retry state) in the create step.
class CityStep extends StatefulWidget {
  const CityStep({super.key, required this.c, this.catalog});

  final OutingCreateController c;
  final TripCityCatalog? catalog;

  static const Key searchKey = ValueKey('city_search');
  static Key rowKey(int cityKey) => ValueKey('city_$cityKey');

  /// Rows shown while the search is empty.
  static const int browseMax = 12;

  @override
  State<CityStep> createState() => _CityStepState();
}

enum _Load { loading, failed, done }

class _CityStepState extends State<CityStep> {
  final _search = TextEditingController();
  final _debounce = FlowDebounce();
  late final TripCityCatalog _catalog = widget.catalog ?? TripCityCatalog.to;
  String _query = '';
  List<TripCityModel> _items = const [];
  _Load _load = _Load.loading;

  ListingTone get tone => OutingLook.plan;

  @override
  void initState() {
    super.initState();
    _catalog.warmFromDisk();
    _items = _find('');
    _load = _items.isEmpty ? _Load.loading : _Load.done;
    _search.addListener(_onText);
    _fetch();
  }

  String _typed = '';

  void _onText() {
    if (_search.text == _typed) return;
    _typed = _search.text;
    _onSearch(_typed);
  }

  @override
  void dispose() {
    _debounce.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    try {
      await _catalog.load();
      if (!mounted) return;
      setState(() {
        _items = _find(_query);
        _load = _Load.done;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _items = _find(_query);
        _load = _items.isEmpty ? _Load.failed : _Load.done;
      });
    }
  }

  void _retry() {
    setState(() => _load = _Load.loading);
    _fetch();
  }

  List<TripCityModel> _find(String q) {
    if (q.trim().isNotEmpty) return _catalog.ready(q);
    final all = _catalog.ready('');
    final popular = [for (final c in all) if (c.isPopularDestination) c];
    return (popular.isEmpty ? all : popular).take(CityStep.browseMax).toList();
  }

  void _onSearch(String v) => _debounce(() {
        if (!mounted) return;
        setState(() {
          _query = v;
          _items = _find(v);
        });
      });

  Widget _thumb(TripCityModel city) {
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

  Widget _row(TripCityModel city) => Padding(
        padding: DS.gapInsets(b: 12),
        child: Obx(() {
          final on = widget.c.draft.value.city?.key == city.cityKey;
          return TallRow(
            key: CityStep.rowKey(city.cityKey),
            tone: tone,
            title: city.name,
            sub: city.stateName.isEmpty ? city.placeLine : city.stateName,
            selected: on,
            leading: _thumb(city),
            trailing: Icon(Icons.chevron_right_rounded, size: DS.s(24), color: Ink3D.hint),
            semanticsLabel: city.name,
            onTap: () => widget.c.pickCity(city),
          );
        }),
      );

  List<Widget> _list() {
    if (_items.isEmpty) {
      if (_load == _Load.loading) {
        return [
          Container(
            decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(FlowLook.rowRadius), boxShadow: FlowLook.cardIdle()),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [for (var i = 0; i < 4; i++) const SkeletonListRow()]),
          ),
        ];
      }
      if (_load == _Load.failed) {
        return [
          StateCard3D(
            tone: tone,
            art: ListingArt.worldMap,
            layout: StateLayout.plain,
            title: TripStrings.citiesFailed,
            message: TripStrings.checkConnection,
            actionLabel: OutingStrings.retry,
            onAction: _retry,
          ),
        ];
      }
      return [StateCard3D(tone: tone, art: ListingArt.compass, layout: StateLayout.plain, title: OutingStrings.noCityTitle, message: OutingStrings.noCityLine)];
    }
    return [for (final c in _items) _row(c)];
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
            onSubmitted: _onSearch,
          ),
          if (_query.trim().isEmpty && _items.isNotEmpty) const TipsTitle(OutingStrings.popular) else Gap.v(16),
          ..._list(),
        ],
      );
}
