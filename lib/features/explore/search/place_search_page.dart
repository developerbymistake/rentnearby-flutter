import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../utils/input_formatters.dart';
import '../../outings/create/steps/city_picker_logic.dart';
import '../../outings/outing_look.dart';
import '../../outings/outing_strings.dart';
import '../../trip/data/trip_city_catalog.dart';
import '../../trip/models/trip_city_model.dart';
import '../../trip/trip_strings.dart';
import 'search_strings.dart';
import 'search_widgets.dart';

/// S3 place search: back, the field "Search for places..." and its X fixed on top, the catalog cities under it (popular
/// first while empty). A place is a catalog CITY (it has a `cityKey`). A tap pops with the city. The page never resizes
/// for the keyboard; only the list rides it ([KeyboardDock]); the field takes the focus once the route has slid in.
class PlaceSearchPage extends StatefulWidget {
  const PlaceSearchPage({super.key, this.catalog});

  final TripCityCatalog? catalog;

  static const Key headerKey = ValueKey('place_header');
  static const Key fieldKey = ValueKey('place_field');
  static const Key clearKey = ValueKey('place_clear');
  static const Key backKey = ValueKey('place_back');
  static const Key listKey = ValueKey('place_list');
  static const Key loadingKey = ValueKey('place_loading');
  static const Key failedKey = ValueKey('place_failed');
  static const Key noMatchKey = ValueKey('place_no_match');

  static Key rowKey(int cityKey) => ValueKey('place_$cityKey');

  @override
  State<PlaceSearchPage> createState() => _PlaceSearchPageState();
}

class _PlaceSearchPageState extends State<PlaceSearchPage> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  late final CityPickerLogic _logic = CityPickerLogic(catalog: widget.catalog);
  String _typed = '';
  VoidCallback? _cancelFocus;

  ListingTone get _tone => OutingLook.plan;

  @override
  void initState() {
    super.initState();
    _logic.addListener(_changed);
    _logic.start();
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
    _logic.removeListener(_changed);
    _logic.dispose();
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

  void _pick(TripCityModel city) {
    _focus.unfocus();
    Navigator.of(context).pop(city);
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

  Widget _state() {
    switch (_logic.load) {
      case CityPickerLoad.loading:
        return Column(
          key: PlaceSearchPage.loadingKey,
          children: [
            for (var i = 0; i < 4; i++)
              Container(
                margin: DS.gapInsets(b: 10),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(22), boxShadow: FlowLook.cardIdle()),
                child: const SkeletonListRow(),
              ),
          ],
        );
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
          title: OutingStrings.noCityTitle,
          message: OutingStrings.noCityLine,
        );
    }
  }

  Widget _list() {
    final items = _logic.items;
    final pad = DS.gapInsets(l: 16, t: 6, r: 16, b: 16);
    if (items.isEmpty) {
      return ListView(
        key: PlaceSearchPage.listKey,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
        padding: pad,
        children: [_state()],
      );
    }
    return ListView.builder(
      key: PlaceSearchPage.listKey,
      padding: pad,
      itemCount: items.length + (_logic.browsing ? 1 : 0),
      itemBuilder: (_, i) {
        if (_logic.browsing) {
          if (i == 0) {
            return Padding(
              padding: DS.gapInsets(l: 2, t: 6, r: 2, b: 11),
              child: Semantics(header: true, child: Text(OutingStrings.popular, style: Ink3D.text(16, FontWeight.w600, Ink3D.title, letterSpacing: 0))),
            );
          }
          return _row(items[i - 1]);
        }
        return _row(items[i]);
      },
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
