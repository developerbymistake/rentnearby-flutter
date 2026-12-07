import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../design/design.dart';
import '../../utils/search_fold.dart';
import '../outings/controllers/outing_create_controller.dart';
import '../outings/create/steps/city_step.dart';
import '../outings/outing_look.dart';
import '../outings/outing_strings.dart';
import '../trip/models/trip_city_model.dart';
import 'event_city_logic.dart';

/// Event step "Where is it happening?": the cities of the district the phone is in. Empty search: Near you, then A to Z with
/// a letter strip; typing finds names even with a spelling slip. A tap on a city is the venue and goes to the next step.
class EventCityStep extends StatefulWidget {
  const EventCityStep({super.key, required this.c});

  final OutingCreateController c;

  static const Key searchKey = ValueKey('place_search');
  static const Key stripKey = ValueKey('event_letter_strip');
  static const Key listKey = ValueKey('event_city_list');
  static Key rowKey(int cityKey) => ValueKey('event_city_$cityKey');
  static Key nearKey(int cityKey) => ValueKey('event_near_$cityKey');
  static Key letterKey(String letter) => ValueKey('event_letter_$letter');

  /// The city search of the plan step, on city names only.
  static List<TripCityModel> matches(List<TripCityModel> cities, String query) {
    final q = SearchFold.fold(query);
    return [for (final c in TripCitySearch.filter(cities, query)) if (SearchFold.fold(c.name).contains(q)) c];
  }

  @override
  State<EventCityStep> createState() => _EventCityStepState();
}

class _EventCityStepState extends State<EventCityStep> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final FlowDebounce _debounce = FlowDebounce();
  final Map<String, GlobalKey> _letterAnchors = {};
  String _typed = '';
  String _query = '';
  List<TripCityModel>? _source;
  late EventCityLogic _logic;
  (EventCityLogic, String, CitySearchResult)? _found;

  OutingCreateController get c => widget.c;
  ListingTone get tone => OutingLook.event;

  @override
  void initState() {
    super.initState();
    _search.addListener(_onText);
  }

  void _onText() {
    if (_search.text == _typed) return;
    _typed = _search.text;
    _debounce(() => _apply(_typed));
  }

  void _apply(String v) {
    if (mounted) setState(() => _query = v);
  }

  @override
  void dispose() {
    _search.removeListener(_onText);
    _debounce.dispose();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  EventCityLogic get _prepared {
    final items = c.area.items;
    if (!identical(items, _source)) {
      _source = items;
      _logic = EventCityLogic(items, from: c.devicePoint);
    }
    return _logic;
  }

  void _pick(TripCityModel city) {
    FocusManager.instance.primaryFocus?.unfocus();
    c.pickVenue(city);
    c.next();
  }

  Widget _row(CityHit h, {required Key key, String? sub}) => Obx(() => CityRow(
        rowKey: key,
        city: h.city,
        tone: tone,
        selected: c.draft.value.city?.key == h.city.cityKey,
        km: h.km == null ? null : EventCityLogic.kmText(h.km!),
        mark: h.hasMark ? (h.markStart, h.markEnd) : null,
        sub: sub,
        onTap: () => _pick(h.city),
      ));

  String get _district => c.area.district ?? '';

  EdgeInsets get _side => DS.gapInsets(l: 20, r: 20);

  Widget _box(Widget child) => SliverPadding(padding: _side, sliver: SliverToBoxAdapter(child: child));

  Widget _lazy(List<CityHit> hits, Widget Function(CityHit h) row) =>
      SliverPadding(padding: _side, sliver: SliverList.builder(itemCount: hits.length, itemBuilder: (_, i) => row(hits[i])));

  List<Widget> _browse() {
    final b = _prepared.browse();
    final sub = OutingStrings.districtLine(_district);
    return [
      if (b.near.isNotEmpty) ...[
        _box(const TipsTitle(OutingStrings.nearYou)),
        for (final h in b.near) _box(_row(h, key: EventCityStep.nearKey(h.city.cityKey), sub: sub)),
      ],
      _box(TipsTitle(OutingStrings.allCitiesIn(_district))),
      for (final g in b.groups) ...[
        _box(Padding(
          key: _anchor(g.letter),
          padding: DS.gapInsets(l: 2, b: 8),
          child: Text(g.letter, style: Ink3D.text(13, FontWeight.w700, ListingTone.indigo.text, letterSpacing: 0)),
        )),
        _lazy(g.hits, (h) => _row(h, key: EventCityStep.rowKey(h.city.cityKey), sub: sub)),
      ],
    ];
  }

  GlobalKey _anchor(String letter) => _letterAnchors.putIfAbsent(letter, GlobalKey.new);

  CitySearchResult _searched(String query) {
    final logic = _prepared;
    final f = _found;
    if (f != null && identical(f.$1, logic) && f.$2 == query) return f.$3;
    final r = logic.search(query);
    _found = (logic, query, r);
    return r;
  }

  List<Widget> _results() {
    final r = _searched(_query);
    if (r.isEmpty) {
      return [
        _box(Gap.v(16)),
        _box(StateCard3D(tone: tone, art: ListingArt.compass, layout: StateLayout.plain, title: OutingStrings.noCityTitle, message: OutingStrings.noCityLine)),
      ];
    }
    String sub(CityHit h) => [OutingStrings.districtLine(_district), if (h.city.stateName.isNotEmpty) h.city.stateName].join(' · ');
    Widget row(CityHit h) => _row(h, key: EventCityStep.rowKey(h.city.cityKey), sub: sub(h));
    final did = r.didYouMean;
    return [
      if (r.matches.isNotEmpty) ...[_box(const TipsTitle(OutingStrings.cities)), _lazy(r.matches, row)],
      if (did != null) ...[_box(const TipsTitle(OutingStrings.didYouMean)), _box(row(did))],
      if (r.others.isNotEmpty) ...[_box(const TipsTitle(OutingStrings.otherMatches)), _lazy(r.others, row)],
    ];
  }

  // The rows on the way are laid out only while scrolling past them, so the target is read again after the glide.
  Future<void> _jump(String letter) async {
    final ctx = _letterAnchors[letter]?.currentContext;
    if (ctx == null) return;
    await Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 180), alignment: 0.02);
    if (ctx.mounted) await Scrollable.ensureVisible(ctx, alignment: 0.02);
  }

  Widget _strip(List<String> letters) => Positioned(
        right: DS.s(4),
        top: DS.s(24),
        bottom: DS.s(16),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              key: EventCityStep.stripKey,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final l in letters)
                  GestureDetector(
                    key: EventCityStep.letterKey(l),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _jump(l),
                    child: Padding(
                      padding: DS.gapInsets(l: 4, r: 2, t: 1, b: 1),
                      child: Text(l, style: Ink3D.text(10, FontWeight.w700, ListingTone.indigo.text, letterSpacing: 0)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final typing = _query.trim().isNotEmpty;
    final browse = typing ? null : _prepared.browse();
    final body = CustomScrollView(
      key: EventCityStep.listKey,
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
      slivers: [
        SliverPadding(
          padding: DS.gapInsets(l: 20, t: 24, r: 20),
          sliver: SliverToBoxAdapter(
            child: BigInputField(
              fieldKey: EventCityStep.searchKey,
              controller: _search,
              tone: tone,
              hint: OutingStrings.searchCity,
              leadingIcon: Icons.search_rounded,
              maxLength: 80,
              action: TextInputAction.search,
              onSubmitted: _apply,
            ),
          ),
        ),
        ...(typing ? _results() : _browse()),
        SliverPadding(padding: DS.gapInsets(b: 16)),
      ],
    );
    final letters = browse == null ? const <String>[] : [for (final g in browse.groups) g.letter];
    return Stack(children: [Positioned.fill(child: body), if (letters.length > 1) _strip(letters)]);
  }
}
