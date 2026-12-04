import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../utils/input_formatters.dart';
import '../../../widgets/empty_section_line.dart';
import '../../outings/create/steps/city_picker_logic.dart';
import '../../outings/outing_look.dart';
import '../../outings/outing_strings.dart';
import '../../trip/data/trip_city_catalog.dart';
import '../../trip/models/trip_city_model.dart';
import '../../trip/trip_strings.dart';
import 'place_index_store.dart';
import 'place_search_logic.dart';
import 'search_strings.dart';
import 'search_widgets.dart';

/// S3 place search: back, the field "Search for places..." and its X fixed on top, the popular catalog cities while empty;
/// typing gives "Cities" and "Places" (spot names of the on-phone index, no request per key). A city pops with the
/// `TripCityModel`, a place with a [SpotPick]. The page never resizes for the keyboard; only the list rides it
/// ([KeyboardDock]); the field takes the focus once the route has slid in.
class PlaceSearchPage extends StatefulWidget {
  const PlaceSearchPage({super.key, this.catalog, this.index});

  final TripCityCatalog? catalog;
  final PlaceIndexStore? index;

  static const Key headerKey = ValueKey('place_header');
  static const Key fieldKey = ValueKey('place_field');
  static const Key clearKey = ValueKey('place_clear');
  static const Key backKey = ValueKey('place_back');
  static const Key listKey = ValueKey('place_list');
  static const Key loadingKey = ValueKey('place_loading');
  static const Key failedKey = ValueKey('place_failed');
  static const Key noMatchKey = ValueKey('place_no_match');
  static const Key citiesKey = ValueKey('place_cities_heading');
  static const Key placesKey = ValueKey('place_places_heading');
  static const Key placesFailedKey = ValueKey('place_places_failed');
  static const Key noCitiesKey = ValueKey('place_no_cities');
  static const Key noPlacesKey = ValueKey('place_no_places');

  static Key spotKey(int cityKey, String name) => ValueKey('place_spot_${cityKey}_$name');

  static Key rowKey(int cityKey) => ValueKey('place_$cityKey');

  @override
  State<PlaceSearchPage> createState() => _PlaceSearchPageState();
}

class _PlaceSearchPageState extends State<PlaceSearchPage> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  late final PlaceSearchLogic _search = PlaceSearchLogic(catalog: widget.catalog, index: widget.index);
  CityPickerLogic get _logic => _search.cities;
  String _typed = '';
  VoidCallback? _cancelFocus;

  ListingTone get _tone => OutingLook.plan;

  @override
  void initState() {
    super.initState();
    _search.addListener(_changed);
    _search.start();
    _text.addListener(_onText);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cancelFocus ??= AppSheet.focusWhenOpen(context, _focus);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _onText() {
    if (_text.text == _typed) return;
    _typed = _text.text;
    _logic.search(_typed);
  }

  @override
  void dispose() {
    _cancelFocus?.call();
    _search.removeListener(_changed);
    _search.dispose();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _back() {
    if (_focus.hasFocus) {
      _focus.unfocus();
      return;
    }
    Navigator.of(context).maybePop();
  }

  void _clear() {
    _text.clear();
    _focus.requestFocus();
  }

  void _pick(Object picked) {
    _focus.unfocus();
    Navigator.of(context).pop(picked);
  }

  Widget _header() => Padding(
        key: PlaceSearchPage.headerKey,
        padding: EdgeInsets.fromLTRB(DS.s(14), DS.gv(10), DS.s(8), DS.gv(10)),
        child: Row(
          children: [
            SearchBackButton(tapKey: PlaceSearchPage.backKey, onTap: _back),
            Gap.h(8),
            Expanded(child: _field()),
            Tap3D(
              tapKey: PlaceSearchPage.clearKey,
              onTap: _clear,
              label: SearchStrings.clearSearch,
              child: SizedBox(
                width: DS.s(44),
                height: DS.s(44),
                child: Icon(Icons.close_rounded, size: DS.s(22), color: Ink3D.hint),
              ),
            ),
          ],
        ),
      );

  Widget _field() => Container(
        constraints: BoxConstraints(minHeight: DS.s(52)),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(26), boxShadow: FlowLook.input()),
        child: TextField(
          key: PlaceSearchPage.fieldKey,
          controller: _text,
          focusNode: _focus,
          textInputAction: TextInputAction.search,
          textCapitalization: TextCapitalization.sentences,
          maxLines: 1,
          maxLength: 60,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          inputFormatters: noEmojiInputFormatters,
          onSubmitted: _logic.search,
          style: Ink3D.text(16, FontWeight.w600, Ink3D.title, letterSpacing: 0),
          decoration: InputDecoration(
            isDense: true,
            filled: false,
            counterText: '',
            hintText: SearchStrings.searchPlaces,
            hintStyle: Ink3D.text(14.5, FontWeight.w400, Form3D.hint, letterSpacing: 0),
            prefixIcon: Padding(
              padding: DS.insets(l: 16, r: 9),
              child: Icon(Icons.search_rounded, size: DS.s(22), color: Ink3D.hint),
            ),
            prefixIconConstraints: BoxConstraints(minWidth: DS.s(40), minHeight: DS.s(40)),
            contentPadding: DS.insets(t: 14, r: 16, b: 14),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
      );

  Widget _row(TripCityModel city) => Padding(
        padding: DS.gapInsets(b: 10),
        child: TallRow(
          key: PlaceSearchPage.rowKey(city.cityKey),
          tone: _tone,
          title: city.name,
          sub: city.stateName.isEmpty ? city.placeLine : city.stateName,
          leading: ExcludeSemantics(child: Art3D(asset: ListingArt.roundPushpin, size: 30, shadowOffset: const Offset(2, 3), shadowBlur: 3)),
          semanticsLabel: city.stateName.isEmpty ? city.name : '${city.name}, ${city.stateName}',
          trailing: Icon(Icons.chevron_right_rounded, size: DS.s(22), color: Ink3D.hint),
          onTap: () => _pick(city),
        ),
      );

  Widget _spotRow(PlaceHit hit) {
    final (:place, :city) = hit;
    final sub = [city.name, city.stateName].where((s) => s.isNotEmpty).join(' · ');
    return Padding(
      padding: DS.gapInsets(b: 10),
      child: TallRow(
        key: PlaceSearchPage.spotKey(city.cityKey, place.name),
        tone: _tone,
        title: place.name,
        sub: sub,
        leading: ExcludeSemantics(child: Art3D(asset: PlaceSearchLogic.artOf(place.category), size: 30, shadowOffset: const Offset(2, 3), shadowBlur: 3)),
        semanticsLabel: '${place.name}, ${city.name}',
        trailing: Icon(Icons.chevron_right_rounded, size: DS.s(22), color: Ink3D.hint),
        onTap: () => _pick(SpotPick(city: city, name: place.name)),
      ),
    );
  }

  Widget _heading(String text, {Key? key}) => Padding(
        key: key,
        padding: DS.gapInsets(l: 2, t: 6, r: 2, b: 11),
        child: Semantics(header: true, child: Text(text, style: Ink3D.text(16, FontWeight.w600, Ink3D.title, letterSpacing: 0))),
      );

  Widget _placesFailed() => Padding(
        key: PlaceSearchPage.placesFailedKey,
        padding: DS.gapInsets(l: 2, r: 2),
        child: Wrap(
          spacing: DS.gh(10),
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(SearchStrings.placesFailed, style: EmptySectionLine.style),
            TextLink(label: OutingStrings.retry, onTap: _search.retryPlaces),
          ],
        ),
      );

  Widget _skeletonRow() => Container(
        margin: DS.gapInsets(b: 10),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(22), boxShadow: FlowLook.cardIdle()),
        child: const SkeletonListRow(),
      );

  Widget _loading() => Column(
        key: PlaceSearchPage.loadingKey,
        children: [for (var i = 0; i < 4; i++) _skeletonRow()],
      );

  Widget _state() {
    switch (_logic.load) {
      case CityPickerLoad.loading:
        return _loading();
      case CityPickerLoad.failed:
        return StateCard3D(
          key: PlaceSearchPage.failedKey,
          tone: _tone,
          art: ListingArt.worldMap,
          layout: StateLayout.plain,
          title: TripStrings.citiesFailed,
          message: TripStrings.checkConnection,
          actionLabel: OutingStrings.retry,
          onAction: _logic.retry,
        );
      case CityPickerLoad.done:
        return StateCard3D(
          key: PlaceSearchPage.noMatchKey,
          tone: _tone,
          art: ListingArt.compass,
          layout: StateLayout.plain,
          title: _logic.browsing ? OutingStrings.noCityTitle : SearchStrings.nothingFoundTitle,
          message: _logic.browsing ? OutingStrings.noCityLine : SearchStrings.nothingFoundLine,
        );
    }
  }

  // Both group headings stay while typing; an empty group says so under its heading. "Places" starts at two letters.
  List<Widget Function()> _rows() {
    final cities = _logic.items;
    if (_logic.browsing) {
      return [
        if (cities.isNotEmpty) () => _heading(OutingStrings.popular),
        for (final c in cities) () => _row(c),
      ];
    }
    final places = _search.places;
    final done = _logic.load == CityPickerLoad.done;
    final state = _search.wantsPlaces ? _search.index.state : null;
    final failed = done && state == PlaceIndexState.failed;
    if (cities.isEmpty && places.isEmpty && !failed) return const [];
    return [
      () => _heading(SearchStrings.cities, key: PlaceSearchPage.citiesKey),
      for (final c in cities) () => _row(c),
      if (cities.isEmpty && done) () => _noneLine(OutingStrings.noCityTitle, PlaceSearchPage.noCitiesKey),
      if (state != null) () => _heading(SearchStrings.places, key: PlaceSearchPage.placesKey),
      for (final p in places) () => _spotRow(p),
      if (failed)
        _placesFailed
      else if (state == PlaceIndexState.loading && places.isEmpty)
        _skeletonRow
      else if (state == PlaceIndexState.ready && places.isEmpty && done)
        () => _noneLine(OutingStrings.noPlaceTitle, PlaceSearchPage.noPlacesKey),
    ];
  }

  Widget _noneLine(String text, Key key) => EmptySectionLine(text, key: key, padding: DS.gapInsets(l: 2, r: 2, b: 10));

  // Nothing to list: cities loading or failed, places still coming, or no match.
  Widget _empty() {
    final waiting = _search.wantsPlaces && _search.index.state == PlaceIndexState.loading;
    return _logic.load == CityPickerLoad.done && waiting ? _loading() : _state();
  }

  Widget _list() {
    final rows = _rows();
    final pad = DS.gapInsets(l: 16, t: 6, r: 16, b: 16);
    if (rows.isEmpty) {
      return ListView(
        key: PlaceSearchPage.listKey,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
        padding: pad,
        children: [_empty()],
      );
    }
    return ListView.builder(
      key: PlaceSearchPage.listKey,
      padding: pad,
      itemCount: rows.length,
      itemBuilder: (_, i) => rows[i](),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: DesignColors.brandTint,
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: OutingLook.pageGradient()),
          child: SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [_header(), Expanded(child: KeyboardDock(child: _list()))],
                ),
              ),
            ),
          ),
        ),
      );
}
