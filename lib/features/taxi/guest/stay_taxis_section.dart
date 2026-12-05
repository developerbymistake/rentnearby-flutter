import 'package:flutter/material.dart';
import '../../../design/design.dart';
import '../../../design/extra/ext_details.dart';
import '../../../controllers/tab_config_controller.dart';
import '../../../utils/dio_error_mapper.dart';
import '../../trip/travel_find.dart';
import '../../trip/trip_strings_steps_a3.dart';
import '../../trip/trip_strings_city.dart';
import '../models/taxi_browse_item.dart';
import 'taxi_browse_repository.dart';
import 'taxi_card.dart';
import 'taxi_navigation.dart';
import 'traveller_city.dart';
import 'v2/taxi_journey_date.dart';

enum _Phase { hidden, loading, list, citiesLoading, noCity, offline, error }

class StayTaxisSection extends StatefulWidget {
  final double toLat;
  final double toLng;
  final TaxiBrowseRepository repo;

  const StayTaxisSection({
    super.key,
    required this.toLat,
    required this.toLng,
    this.repo = const TaxiBrowseRepository(),
  });

  @override
  State<StayTaxisSection> createState() => _StayTaxisSectionState();
}

class _StayTaxisSectionState extends State<StayTaxisSection> with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  _Phase? _playedPhase;
  static const _previewCount = 3;

  NearestCityPin? _city;
  List<TaxiBrowseItem> _items = const [];
  _Phase _phase = _Phase.loading;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(duration: const Duration(milliseconds: 600), vsync: this);
    _load();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!TabConfigController.to.isTaxiActive) {
      if (mounted) setState(() => _phase = _Phase.hidden);
      return;
    }
    final myGen = ++_gen;
    setState(() => _phase = _Phase.loading);
    try {
      final city = _city ?? await nearestCityOf(widget.toLat, widget.toLng);
      if (!mounted || myGen != _gen) return;
      if (city.state != NearestCityState.found) {
        setState(() => _phase = switch (city.state) {
              NearestCityState.miss => _Phase.noCity,
              NearestCityState.unavailable => _Phase.citiesLoading,
              NearestCityState.offline => _Phase.offline,
              _ => _Phase.error,
            });
        return;
      }
      _city = city;
      final page = await widget.repo.browseLocal(date: TaxiJourneyDate.today(), cityKey: city.cityKey, pageSize: _previewCount);
      if (!mounted || myGen != _gen) return;
      setState(() {
        _items = page.items.take(_previewCount).toList();
        _phase = _Phase.list;
      });
    } catch (e) {
      if (!mounted || myGen != _gen) return;
      setState(() => _phase = DioErrorMapper.errorType(e) == 'TripCitiesUnavailable'
          ? _Phase.citiesLoading
          : DioErrorMapper.isNetworkError(e)
              ? _Phase.offline
              : _Phase.error);
    }
  }

  void _seeAll(String cityName) => TravelFind.taxi(cityName: cityName, lat: widget.toLat, lng: widget.toLng);

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.hidden) return const SizedBox.shrink();
    final city = _city?.name;

    if (_phase != _playedPhase) {
      _playedPhase = _phase;
      if (_phase != _Phase.loading) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (MediaQuery.disableAnimationsOf(context)) {
            _anim.value = 1;
          } else {
            _anim.forward(from: 0);
          }
        });
      }
    }
    final body = switch (_phase) {
      _Phase.hidden => const <Widget>[],
      _Phase.loading => [
          for (var i = 0; i < _previewCount; i++) const TaxiCardSkeleton(),
        ],
      _Phase.list => [
          for (final t in _items)
            TaxiCard(
              key: ValueKey(t.id),
              item: t,
              tone: DetailLook.chipCoral,
              inLabel: 'In $city',
              onOpen: () =>
                  TaxiNavigation.openDetail(t.id, matchedFare: t.matchedFare, matchedToName: t.matchedToName),
            ),
        ],
      _Phase.error => [_note(ListingArt.taxi, "Couldn't load taxis", action: TripStringsStepsA3.retry, onTap: _load)],
      _Phase.citiesLoading => [
          _note(ListingArt.worldMap, '${TripStringsCity.citiesLoadingTitle}. ${TripStringsCity.citiesLoadingBody}',
              action: TripStringsStepsA3.retry, onTap: _load),
        ],
      _Phase.noCity => [_note(ListingArt.mountain, '${TripStringsCity.noTaxisTitle('')}. ${TripStringsCity.noSupplyBody}')],
      _Phase.offline => [
          _note(ListingArt.worldMap, TripStringsStepsA3.waysOffline, action: TripStringsStepsA3.retry, onTap: _load),
        ],
    };
    final head = city == null ? 0 : 1;
    final animate = _phase != _Phase.loading;
    final count = (head + body.length).clamp(1, 4);
    Widget wrap(int i, Widget child) => animate
        ? TemplateEntrance(
            animation: templateInterval(_anim, i.clamp(0, count - 1), count),
            animationController: _anim,
            child: child,
          )
        : child;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (city != null)
        wrap(
          0,
          GettingThereHeader(
            tone: ListingTone.indigo,
            label: TripStringsStepsA3.localTaxisIn(city),
            onSeeAll: () => _seeAll(city),
          ),
        ),
      for (var i = 0; i < body.length; i++) wrap(i + head, body[i]),
    ]);
  }

  Widget _note(String art, String text, {String? action, VoidCallback? onTap}) =>
      GettingThereNote(tone: ListingTone.indigo, art: art, text: text, actionLabel: action, onAction: onTap);
}
