import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/create/create_strings.dart';
import '../../outings/list/outing_format.dart';
import '../../outings/outing_look.dart';
import '../../outings/outing_rules.dart';
import '../../outings/outing_strings.dart';
import '../../people/people_strings.dart';
import '../../trip/models/trip_city_model.dart';
import '../../trip/widgets/trip_popular_rail.dart';
import '../explore_nav.dart';
import '../home/destinations_store.dart';
import '../home/explore_strings.dart';
import 'explore_search_controller.dart';
import 'place_search_logic.dart';
import 'search_strings.dart';
import 'search_widgets.dart';

/// The place page and the range calendar of the search journey (S2, S8, S10, S11 all open them the same way).
abstract final class SearchPickers {
  /// The city of the pick; `fromPlace` = a place (spot) was tapped, not a city.
  static Future<({ExploreCityArg city, bool fromPlace})?> pick() async {
    final picked = await ExploreNav.openPlace();
    final city = picked is SpotPick ? picked.city : (picked is TripCityModel ? picked : null);
    return city == null ? null : (city: ExploreCityArg(cityKey: city.cityKey, name: city.name), fromPlace: picked is SpotPick);
  }

  /// The Refine sheets: a place gives its city.
  static Future<ExploreCityArg?> place() async => (await pick())?.city;

  /// S5a-c: months from today to `OutingRules.exactStartAheadDays` stacked; no night cap (366 = the server span cap).
  static RangeCalendarPage calendarPage({DateTime? start, DateTime? end, required DateTime now}) {
    final today = DateTime(now.year, now.month, now.day);
    return RangeCalendarPage(
      tone: OutingLook.plan,
      initialStart: start,
      initialEnd: end,
      first: today,
      last: today.add(const Duration(days: OutingRules.exactStartAheadDays)),
      maxNights: spanCapDays,
      title: CreateStrings.selectRange,
      saveLabel: OutingStrings.save,
      tooLongNote: (_) => '',
      formatRange: (s, e) => s == null ? SearchStrings.startEnd : (e == null ? SearchStrings.startOnly(OutingFormat.day(s)) : OutingFormat.range(s, e)),
      stacked: true,
    );
  }

  static const int spanCapDays = 366;

  static Future<DateTimeRange?> dates(BuildContext context, DateTimeRange? current) =>
      RangeCalendarPage.open(context, calendarPage(start: current?.start, end: current?.end, now: DateTime.now()));
}

/// S2 / S4 / S5d / S6 search page: back, title and line, one card with the place row (opens S3) and the When row (opens the
/// calendar; x clears to Any time), Popular Destinations (title only), the pinned Search button. No text field on this page.
class ExploreSearchScreen extends StatefulWidget {
  const ExploreSearchScreen({super.key, this.controller, this.store});

  final ExploreSearchController? controller;
  final DestinationsStore? store;

  static const Key headerKey = ValueKey('search_header');
  static const Key locationKey = ValueKey('search_location');
  static const Key whenKey = ValueKey('search_when');
  static const Key clearDatesKey = ValueKey('search_clear_dates');
  static const Key searchKey = ValueKey('search_button');
  static const Key railKey = ValueKey('search_destinations');

  @override
  State<ExploreSearchScreen> createState() => _ExploreSearchScreenState();
}

class _ExploreSearchScreenState extends State<ExploreSearchScreen> {
  late final ExploreSearchController _c = widget.controller ?? ExploreSearchController();
  late final DestinationsStore _store = widget.store ?? DestinationsStore.to;

  @override
  void initState() {
    super.initState();
    unawaited(_store.load());
  }

  // A place opens its city's results at once, with the chosen dates.
  Future<void> _place() async {
    final r = await SearchPickers.pick();
    if (r == null) return;
    _c.city.value = r.city;
    if (r.fromPlace && mounted) _search();
  }

  Future<void> _dates() async {
    final r = await SearchPickers.dates(context, _c.range.value);
    if (r != null) _c.setRange(r);
  }

  void _search() {
    if (!_c.submit()) AppToast.error(SearchStrings.selectLocation);
  }

  Widget _formRow({required String art, required Widget label, required String value, required bool filled, Widget? trailing}) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: DS.s(80)),
        child: Padding(
          padding: DS.sym(v: 8),
          child: Row(
            children: [
              ExcludeSemantics(child: Art3D(asset: art, size: 40, shadowBlur: 2, shadowOffset: const Offset(2, 3), shadowAlpha: 0.22)),
              Gap.h(12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    label,
                    FitLine3D(text: value, style: Ink3D.text(17, filled ? FontWeight.w600 : FontWeight.w400, filled ? Ink3D.title : Form3D.hint, letterSpacing: 0)),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      );

  static TextStyle get _rowLabel => Ink3D.text(12.5, FontWeight.w500, Ink3D.sub, letterSpacing: 0);

  Widget _location() => Obx(() {
        final city = _c.city.value;
        return Tap3D(
          key: ExploreSearchScreen.locationKey,
          onTap: _place,
          label: city == null ? SearchStrings.enterLocation : '${PeopleStrings.location}, ${city.name}',
          exclude: true,
          child: _formRow(
            art: ListingArt.search,
            label: Text.rich(
              TextSpan(text: PeopleStrings.location, children: [TextSpan(text: ' *', style: TextStyle(color: Form3D.error))]),
              style: _rowLabel,
            ),
            value: city?.name ?? SearchStrings.enterLocation,
            filled: city != null,
          ),
        );
      });

  Widget _when() => Obx(() {
        final r = _c.range.value;
        final value = r == null ? SearchStrings.anyTime : OutingFormat.range(r.start, r.end);
        final clear = DS.s(40);
        final chevron = DS.s(24);
        return Stack(
          children: [
            Tap3D(
              key: ExploreSearchScreen.whenKey,
              onTap: _dates,
              label: '${SearchStrings.when}, $value',
              exclude: true,
              child: _formRow(
                art: ListingArt.calendar,
                label: Text(SearchStrings.when, style: _rowLabel),
                value: value,
                filled: true,
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (r != null) SizedBox(width: clear),
                  Icon(Icons.chevron_right_rounded, size: chevron, color: Ink3D.hint),
                ]),
              ),
            ),
            if (r != null)
              Positioned(
                top: 0,
                bottom: 0,
                right: chevron,
                width: clear,
                child: Tap3D(
                  tapKey: ExploreSearchScreen.clearDatesKey,
                  onTap: _c.clearDates,
                  label: SearchStrings.clearDates,
                  child: Center(child: Icon(Icons.close_rounded, size: DS.s(20), color: Ink3D.sub)),
                ),
              ),
          ],
        );
      });

  Widget _form() => Container(
        padding: DS.sym(h: 16, v: 4),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(26), boxShadow: ApprovedShadows.white),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [_location(), const Divider(height: 1, thickness: 1, color: Ink3D.line), _when()],
        ),
      );

  static void _openCity(TripCityModel c) => ExploreNav.openCityPlans(cityKey: c.cityKey, cityName: c.name);

  /// No destination with plans: the catalog's popular cities, without a plan count.
  Widget _rail() => Obx(() {
        final items = _store.items.take(DestinationsStore.pageSize).toList();
        final st = _store.state.value;
        if (items.isEmpty && (st == FeedLoad.idle || st == FeedLoad.loading)) return const SizedBox.shrink();
        return KeyedSubtree(
          key: ExploreSearchScreen.railKey,
          child: items.isEmpty
              ? TripPopularRail(
                  key: const ValueKey('search_catalog_rail'),
                  empty: Padding(padding: DS.gapInsets(l: 18, r: 18, b: 8), child: const SearchEmptyCard(ExploreStrings.destinationsEmpty)),
                  title: SearchStrings.popularDestinations,
                  trailing: SizedBox.shrink(),
                  onTileTap: _openCity,
                  scenic: true,
                  autoScroll: true,
                )
              : TripPopularRail(
                  key: const ValueKey('search_plan_rail'),
                  title: SearchStrings.popularDestinations,
                  cities: [for (final d in items) (city: d.toTileCity(), activePlans: d.activePlans)],
                  scenic: true,
                  autoScroll: true,
                  onTileTap: _openCity,
                ),
        );
      });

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
                  children: [
                    const SearchHeader(key: ExploreSearchScreen.headerKey, title: SearchStrings.title, subtitle: SearchStrings.sub),
                    Expanded(
                      child: ListView(
                        padding: DS.gapInsets(t: 16, b: 8),
                        children: [
                          Padding(padding: DS.sym(h: 18), child: _form()),
                          _rail(),
                        ],
                      ),
                    ),
                    PinnedBar(
                      children: [GradientPillButton(key: ExploreSearchScreen.searchKey, tone: OutingLook.plan, label: SearchStrings.search, onTap: _search)],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
