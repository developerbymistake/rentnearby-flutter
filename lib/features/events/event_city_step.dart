import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../design/design.dart';
import '../../utils/search_fold.dart';
import '../../widgets/empty_section_line.dart';
import '../outings/controllers/outing_create_controller.dart';
import '../outings/create/steps/city_step.dart';
import '../outings/outing_look.dart';
import '../outings/outing_strings.dart';
import '../trip/models/trip_city_model.dart';

/// Event step "Where is it happening?": the catalog cities of the device district (Popular, then More cities). Typing
/// searches their names on the phone; the picked city is the venue.
class EventCityStep extends StatefulWidget {
  const EventCityStep({super.key, required this.c});

  final OutingCreateController c;

  static const Key searchKey = ValueKey('place_search');
  static const Key noPopularKey = ValueKey('event_no_popular');
  static Key rowKey(int cityKey) => ValueKey('event_city_$cityKey');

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
  final FlowDebounce _debounce = FlowDebounce();
  String _typed = '';
  String _query = '';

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
    super.dispose();
  }

  Widget _row(TripCityModel city) => Obx(() => CityRow(
        rowKey: EventCityStep.rowKey(city.cityKey),
        city: city,
        tone: tone,
        selected: c.draft.value.city?.key == city.cityKey,
        onTap: () {
          FocusManager.instance.primaryFocus?.unfocus();
          c.pickVenue(city);
        },
      ));

  List<Widget> _list() {
    final all = c.area.items;
    if (_query.trim().isNotEmpty) {
      final hits = EventCityStep.matches(all, _query);
      if (hits.isEmpty) {
        return [
          Gap.v(16),
          StateCard3D(tone: tone, art: ListingArt.compass, layout: StateLayout.plain, title: OutingStrings.noCityTitle, message: OutingStrings.noCityLine),
        ];
      }
      return [const TipsTitle(OutingStrings.cities), for (final city in hits) _row(city)];
    }
    final popular = [for (final city in all) if (city.isPopularDestination) city];
    return [
      const TipsTitle(OutingStrings.popular),
      if (popular.isEmpty)
        Padding(
          key: EventCityStep.noPopularKey,
          padding: DS.gapInsets(t: 8, b: 8),
          child: DefaultTextStyle.merge(textAlign: TextAlign.center, child: EmptySectionLine(OutingStrings.noPopularPlaces, padding: DS.sym(h: 22))),
        ),
      for (final city in popular) _row(city),
      const TipsTitle(OutingStrings.moreCities),
      for (final city in all)
        if (!city.isPopularDestination) _row(city),
    ];
  }

  @override
  Widget build(BuildContext context) => FlowBody(
        children: [
          BigInputField(
            fieldKey: EventCityStep.searchKey,
            controller: _search,
            tone: tone,
            hint: OutingStrings.searchCity,
            leadingIcon: Icons.search_rounded,
            maxLength: 80,
            action: TextInputAction.search,
            onSubmitted: _apply,
          ),
          ..._list(),
        ],
      );
}
