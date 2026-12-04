import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../config/paging_strings.dart';
import '../../design/design.dart';
import '../../utils/app_toast.dart';
import '../../widgets/paged_footer.dart';
import '../outings/controllers/outing_create_controller.dart';
import '../outings/models/outing_models.dart';
import '../outings/outing_look.dart';
import '../outings/outing_strings.dart';
import 'event_place_search.dart';
import 'event_search_strings.dart';

/// Frame E2 (RC-3): a place inside the user's own city. City spots first (Nearby), Photon only under the search budget;
/// when search is down the local rows stay and one line says so. A pick resolves a signed `placeRef`.
class EventPlaceStep extends StatefulWidget {
  const EventPlaceStep({super.key, required this.c});

  final OutingCreateController c;

  static const Key searchKey = ValueKey('place_search');
  static const Key downKey = ValueKey('place_search_down');
  static const Key outsideKey = ValueKey('place_search_outside');
  static Key rowKey(String id) => ValueKey('place_$id');

  static const int rowsStep = 20;

  @override
  State<EventPlaceStep> createState() => _EventPlaceStepState();
}

enum _SpotLoad { loading, failed, done }

class _EventPlaceStepState extends State<EventPlaceStep> {
  final _search = TextEditingController();
  late final FlowDebounce _debounce = FlowDebounce(EventPlaceSearch.debounce);
  List<EventPlaceCandidate> _spots = const [];
  _SpotLoad _load = _SpotLoad.loading;
  String _query = '';
  String _typed = '';
  PlaceSearchResult _result = const PlaceSearchResult();
  int _shown = EventPlaceStep.rowsStep;

  OutingCreateController get c => widget.c;
  EventPlaceSearch get _engine => c.placeSearch;
  GeoPoint get _center => c.devicePoint ?? const GeoPoint(latitude: 0, longitude: 0);

  @override
  void initState() {
    super.initState();
    _search.addListener(_onText);
    _loadSpots();
  }

  @override
  void dispose() {
    _search.removeListener(_onText);
    _debounce.dispose();
    _engine.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadSpots() async {
    final city = c.city;
    if (city == null) return;
    setState(() => _load = _SpotLoad.loading);
    try {
      final all = await _engine.spots(city.key, onPart: _onPart);
      if (!mounted) return;
      setState(() {
        _spots = EventPlaceSearch.nearest(all, _center);
        _load = _SpotLoad.done;
      });
      if (_query.isNotEmpty) _run(_query);
    } catch (_) {
      if (!mounted) return;
      setState(() => _load = _SpotLoad.failed);
    }
  }

  void _onPart(List<EventPlaceCandidate> part) {
    if (!mounted) return;
    setState(() {
      _spots = EventPlaceSearch.nearest(part, _center);
      // Only the local rows grow here; Photon is asked again once the whole city is in.
      if (_query.isNotEmpty) {
        _result = PlaceSearchResult(local: EventPlaceSearch.filterLocal(_spots, _query), remote: _result.remote, down: _result.down, paused: _result.paused);
      }
    });
  }

  void _showMore() {
    final total = _query.isEmpty ? _spots.length : _result.all.length;
    if (_shown < total) setState(() => _shown += EventPlaceStep.rowsStep);
  }

  void _onText() {
    if (_search.text == _typed) return;
    _typed = _search.text;
    final q = _typed.trim();
    if (q.isEmpty) {
      _engine.cancel();
      setState(() {
        _query = '';
        _shown = EventPlaceStep.rowsStep;
        _result = const PlaceSearchResult();
      });
      return;
    }
    _debounce(() => _run(q));
  }

  Future<void> _run(String q) async {
    final city = c.city;
    if (city == null || !mounted) return;
    setState(() {
      if (_query != q) _shown = EventPlaceStep.rowsStep;
      _query = q;
      _result = PlaceSearchResult(local: EventPlaceSearch.filterLocal(_spots, q));
    });
    final r = await _engine.search(q, local: _spots, cityKey: city.key, center: _center);
    if (!mounted || r.stale || _query != q) return;
    setState(() => _result = r);
  }

  Future<void> _pick(EventPlaceCandidate p) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final f = await c.pickPlace(p);
    if (f != null && mounted) AppToast.error(OutingStrings.failed);
  }

  Widget _thumb(EventPlaceCandidate p, ListingTone tone) {
    final size = DS.s(56);
    final url = p.imageUrl;
    if (url != null) return KitPhoto(url: url, width: size, height: size, radius: DS.circular(14), tone: KitTone.brand, asset: TravelIcon.map, iconSize: 20);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tone.tint, borderRadius: DS.circular(14)),
      child: Art3D(asset: ListingArt.roundPushpin, size: 36, shadowOffset: const Offset(2, 3), shadowBlur: 3),
    );
  }

  Widget _row(EventPlaceCandidate p, ListingTone tone) => Padding(
        padding: DS.gapInsets(b: 12),
        child: Obx(() => TallRow(
              key: EventPlaceStep.rowKey(p.id),
              tone: tone,
              title: p.name,
              sub: p.detail.isEmpty ? null : p.detail,
              selected: c.draft.value.place?.id == p.id,
              leading: _thumb(p, tone),
              trailing: Icon(Icons.chevron_right_rounded, size: DS.s(24), color: Ink3D.hint),
              semanticsLabel: p.name,
              onTap: () => _pick(p),
            )),
      );

  List<Widget> _rows(ListingTone tone) {
    if (_load == _SpotLoad.loading && _spots.isEmpty) {
      return [
        Container(
          decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(FlowLook.rowRadius), boxShadow: FlowLook.cardIdle()),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [for (var i = 0; i < 4; i++) const SkeletonListRow()]),
        ),
      ];
    }
    final searching = _query.isNotEmpty;
    final rows = (searching ? _result.all : _spots).take(_shown).toList();
    final out = <Widget>[
      if (_result.down && searching)
        Padding(
          padding: DS.gapInsets(b: 12),
          child: InfoNote(
            key: EventPlaceStep.downKey,
            text: '${OutingStrings.searchDownTitle}. ${_result.paused ? EventSearchStrings.pausedLine : OutingStrings.searchDownLine}',
            tone: tone,
          ),
        ),
      for (final p in rows) _row(p, tone),
    ];
    if (_spots.isNotEmpty && _load != _SpotLoad.done) {
      out.add(Padding(
        padding: DS.gapInsets(t: 4, b: 12),
        child: Center(
          child: _load == _SpotLoad.failed
              ? TextLink(label: PagingStrings.loadMoreFailed, onTap: _loadSpots)
              : TemplatePlaceholder(height: DS.s(8), width: DS.s(60), radius: DS.radius(4)),
        ),
      ));
    }
    if (rows.isEmpty) {
      if (_load == _SpotLoad.failed && !searching && _spots.isEmpty) {
        out.add(StateCard3D(
          tone: tone,
          art: ListingArt.worldMap,
          layout: StateLayout.plain,
          title: OutingStrings.failed,
          actionLabel: OutingStrings.retry,
          onAction: _loadSpots,
        ));
      } else if (searching && _result.outsideOnly) {
        out.add(StateCard3D(
          key: EventPlaceStep.outsideKey,
          tone: tone,
          art: ListingArt.compass,
          layout: StateLayout.plain,
          title: EventSearchStrings.outsideTitle(c.city?.name ?? ''),
          message: EventSearchStrings.outsideLine,
        ));
      } else if (searching && !_result.down && _load != _SpotLoad.loading) {
        out.add(StateCard3D(tone: tone, art: ListingArt.compass, layout: StateLayout.plain, title: OutingStrings.noPlaceTitle, message: OutingStrings.noPlaceLine));
      } else if (!searching) {
        out.add(StateCard3D(tone: tone, art: ListingArt.compass, layout: StateLayout.plain, title: OutingStrings.noSpotsTitle(c.city?.name ?? ''), message: OutingStrings.noPlaceLine));
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.event;
    return PagedScrollTrigger.custom(
      onNearEnd: _showMore,
      child: FlowBody(
      children: [
        BigInputField(
          fieldKey: EventPlaceStep.searchKey,
          controller: _search,
          tone: tone,
          hint: OutingStrings.searchPlace,
          leadingIcon: Icons.search_rounded,
          maxLength: 80,
          action: TextInputAction.search,
          onSubmitted: (v) {
            final q = v.trim();
            if (q.isNotEmpty) _run(q);
          },
        ),
        if (_query.isEmpty) const TipsTitle(OutingStrings.nearby) else Gap.v(16),
        ..._rows(tone),
      ],
      ),
    );
  }
}
