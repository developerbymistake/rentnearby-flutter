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
import 'explore_search_controller.dart';
import 'search_strings.dart';

/// The place page and the range calendar of the search journey (S2, S8, S10, S11 all open them the same way).
abstract final class SearchPickers {
  static Future<ExploreCityArg?> place() async {
    final picked = await ExploreNav.openPlace();
    return picked is TripCityModel ? ExploreCityArg(cityKey: picked.cityKey, name: picked.name) : null;
  }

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

/// S2 / S4 / S5d / S6 search page: back, title and line, the place row (opens S3), the When row (opens the calendar; x clears
/// to Any time), Popular Destinations (title only), the pinned Search button. No text field on this page.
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

  Future<void> _place() async {
    final c = await SearchPickers.place();
    if (c != null) _c.city.value = c;
  }

  Future<void> _dates() async {
    final r = await SearchPickers.dates(context, _c.range.value);
    if (r != null) _c.setRange(r);
  }

  void _search() {
    if (!_c.submit()) AppToast.error(SearchStrings.selectLocation);
  }

  Widget _location() => Obx(() {
        final city = _c.city.value;
        return PillPickerField(
          key: ExploreSearchScreen.locationKey,
          tone: OutingLook.plan,
          raised: true,
          leadingArt: ListingArt.search,
          value: city?.name,
          hint: SearchStrings.enterLocation,
          trailing: const SizedBox.shrink(),
          semanticsLabel: city == null ? SearchStrings.enterLocation : '${PeopleStrings.location}, ${city.name}',
          onTap: _place,
        );
      });

  Widget _when() => Obx(() {
        final r = _c.range.value;
        final value = r == null ? SearchStrings.anyTime : OutingFormat.range(r.start, r.end);
        final clear = DS.s(40);
        return Stack(
          children: [
            PillPickerField(
              key: ExploreSearchScreen.whenKey,
              tone: OutingLook.plan,
              raised: true,
              leadingArt: ListingArt.calendar,
              sublabel: SearchStrings.when,
              value: value,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (r != null) SizedBox(width: clear),
                Icon(Icons.chevron_right_rounded, size: DS.s(24), color: Ink3D.grey),
              ]),
              semanticsLabel: '${SearchStrings.when}, $value',
              onTap: _dates,
            ),
            if (r != null)
              Positioned(
                top: 0,
                bottom: 0,
                right: DS.s(14) + DS.s(24),
                width: clear,
                child: Tap3D(
                  tapKey: ExploreSearchScreen.clearDatesKey,
                  onTap: _c.clearDates,
                  label: SearchStrings.clearDates,
                  child: Center(child: Icon(Icons.close_rounded, size: DS.s(20), color: Ink3D.grey)),
                ),
              ),
          ],
        );
      });

  static void _openCity(TripCityModel c) => ExploreNav.openCityPlans(cityKey: c.cityKey, cityName: c.name);

  /// No destination with plans: the catalog's popular cities, without a plan count.
  Widget _rail() => Obx(() {
        final items = _store.items.toList();
        final st = _store.state.value;
        if (items.isEmpty && (st == FeedLoad.idle || st == FeedLoad.loading)) return const SizedBox.shrink();
        return KeyedSubtree(
          key: ExploreSearchScreen.railKey,
          child: items.isEmpty
              ? const TripPopularRail(
                  key: ValueKey('search_catalog_rail'),
                  title: SearchStrings.popularDestinations,
                  trailing: SizedBox.shrink(),
                  onTileTap: _openCity,
                )
              : TripPopularRail(
                  key: const ValueKey('search_plan_rail'),
                  title: SearchStrings.popularDestinations,
                  cities: [for (final d in items) (city: d.toTileCity(), activePlans: d.activePlans)],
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
                    PlainHeader(
                      key: ExploreSearchScreen.headerKey,
                      safeTop: false,
                      tone: OutingLook.plan,
                      title: SearchStrings.title,
                      subtitle: SearchStrings.sub,
                      onBack: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: ListView(
                        padding: DS.gapInsets(t: 18, b: 24),
                        children: [
                          Padding(padding: DS.sym(h: 20), child: _location()),
                          Gap.v(12),
                          Padding(padding: DS.sym(h: 20), child: _when()),
                          Gap.v(8),
                          _rail(),
                        ],
                      ),
                    ),
                    PinnedFooter(
                      child: Padding(
                        padding: DS.gapInsets(l: 20, t: 8, r: 20, b: 14),
                        child: GradientPillButton(key: ExploreSearchScreen.searchKey, tone: OutingLook.plan, label: SearchStrings.search, onTap: _search),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
