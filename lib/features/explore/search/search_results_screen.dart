import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../design/extra/tone_segment_control.dart';
import '../../../widgets/empty_section_line.dart';
import '../../outings/outing_look.dart';
import '../../people/going/people_filters.dart';
import '../../people/going/people_going_controller.dart';
import '../../people/going/people_going_tab.dart';
import '../../people/going/refine_people_sheet.dart';
import '../../people/people_strings.dart';
import '../explore_nav.dart';
import 'city_plans_controller.dart';
import 'explore_search_controller.dart';
import 'explore_search_screen.dart';
import 'plans_results_tab.dart';
import 'refine_plans_sheet.dart';
import 'search_strings.dart';

/// S8 / S9 search results: "Plans for `<City>`" / "People going to `<City>`", Plans | People, the filter icon (S11 on
/// Plans, S10 on People). Both tabs keep the same place and dates; a change in either sheet reaches both.
class SearchResultsScreen extends StatefulWidget {
  const SearchResultsScreen({super.key, this.city, this.range, this.plans, this.peopleTab, this.going});

  /// Tests pass the query, the controllers and a stand-in People tab; the route reads `ExploreNav`.
  final ExploreCityArg? city;
  final DateTimeRange? range;
  final CityPlansController? plans;
  final Widget Function(ExploreCityArg city, DateTimeRange? range, PeopleFilters filters)? peopleTab;
  final PeopleGoingController? going;

  static const Key headerKey = ValueKey('results_header');
  static const Key segmentKey = ValueKey('results_segment');
  static const Key filterKey = ValueKey('results_filter');
  static const Key peopleEmptyKey = ValueKey('results_people_empty');

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

class _SearchResultsScreenState extends State<SearchResultsScreen> {
  ExploreSearchController? _c;
  CityPlansController? _plans;
  PeopleFilters _peopleFilters = PeopleFilters.none;
  bool _peopleBuilt = false;
  PeopleGoingController? _going;
  late final String _goingTag = 'search-going-${identityHashCode(this)}';

  @override
  void initState() {
    super.initState();
    final city = widget.city ?? ExploreNav.cityOf();
    if (city == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
      return;
    }
    final from = widget.city != null ? widget.range?.start : ExploreNav.fromOf();
    final to = widget.city != null ? widget.range?.end : ExploreNav.toOf();
    final range = from != null && to != null && !to.isBefore(from) ? DateTimeRange(start: from, end: to) : null;
    final c = ExploreSearchController(city: city, range: range);
    _c = c;
    final plans = widget.plans ?? CityPlansController(cityKey: city.cityKey, from: c.from, to: c.to);
    _plans = plans;
    unawaited(plans.open());
  }

  @override
  void dispose() {
    if (_going != null && widget.going == null) Get.delete<PeopleGoingController>(tag: _goingTag);
    super.dispose();
  }

  ListingTone get _tone => OutingLook.plan;

  void _syncPlans() {
    final c = _c!;
    unawaited(_plans!.setQuery(cityKey: c.city.value!.cityKey, from: c.from, to: c.to, who: c.who.value.wire));
  }

  void _tab(int i) {
    final t = SearchTab.values[i];
    if (t == SearchTab.people) _peopleBuilt = true;
    _c!.setTab(t);
  }

  Future<void> _filter() async {
    final c = _c!;
    final city = c.city.value!;
    if (c.tab.value == SearchTab.plans) {
      final r = await RefinePlansSheet.show(
        context,
        city: city,
        range: c.range.value,
        who: c.who.value,
        onPickLocation: SearchPickers.place,
        onPickDates: (current) => SearchPickers.dates(context, current),
      );
      if (r == null || !mounted) return;
      c.apply(city: r.city, range: r.range, who: r.who);
    } else {
      final r = await RefinePeopleSheet.show(
        context,
        city: city,
        range: c.range.value,
        filters: _peopleFilters,
        anyTimeLabel: SearchStrings.anyTime,
        onPickLocation: SearchPickers.place,
        onPickDates: (current) => SearchPickers.dates(context, current),
      );
      if (r == null || !mounted) return;
      c.apply(city: r.city, range: r.range);
      setState(() => _peopleFilters = r.filters);
    }
    _syncPlans();
  }

  Widget _filterButton() => Tap3D(
        tapKey: SearchResultsScreen.filterKey,
        onTap: _filter,
        label: SearchStrings.filters,
        child: Container(
          width: HeaderButton3D.size,
          height: HeaderButton3D.size,
          decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow, scaled: false)),
          child: const Icon(Icons.tune_rounded, size: HeaderButton3D.art, color: Ink3D.title),
        ),
      );

  Widget _header() => Obx(() {
        final c = _c!;
        final name = c.city.value!.name;
        final people = c.tab.value == SearchTab.people;
        return Column(
          key: SearchResultsScreen.headerKey,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PlainHeader(
              safeTop: false,
              tone: _tone,
              title: people ? PeopleStrings.goingTo(name) : SearchStrings.plansFor(name),
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(DS.s(18), DS.gv(12), DS.s(14), DS.gv(8)),
              child: Row(
                children: [
                  Expanded(
                    child: ToneSegmentControl(
                      key: SearchResultsScreen.segmentKey,
                      tone: _tone,
                      cellHeight: ControlSizes.chip,
                      labels: const [SearchStrings.plans, SearchStrings.people],
                      selected: c.tab.value.index,
                      onTap: _tab,
                    ),
                  ),
                  Gap.h(10),
                  _filterButton(),
                ],
              ),
            ),
          ],
        );
      });

  Widget _people(ExploreCityArg city, DateTimeRange? range) {
    final given = widget.peopleTab;
    if (given != null) return given(city, range, _peopleFilters);
    final PeopleGoingController going = _going ??= widget.going ?? Get.put<PeopleGoingController>(PeopleGoingController(), tag: _goingTag);
    return Stack(
      fit: StackFit.expand,
      children: [
        PeopleGoingTab(
          cityKey: city.cityKey,
          cityName: city.name,
          range: range,
          filters: _peopleFilters,
          controller: going,
          onFiltersReset: () {
            if (mounted) setState(() => _peopleFilters = PeopleFilters.none);
          },
        ),
        Obx(() => going.isEmpty
            ? Align(
                alignment: Alignment.topCenter,
                child: IgnorePointer(
                  child: EmptySectionLine(SearchStrings.noPeople, key: SearchResultsScreen.peopleEmptyKey, padding: DS.gapInsets(l: 20, t: 16, r: 20)),
                ),
              )
            : const SizedBox.shrink()),
      ],
    );
  }

  Widget _body() => Obx(() {
        final c = _c!;
        final city = c.city.value!;
        final range = c.range.value;
        final tab = c.tab.value;
        return IndexedStack(
          index: tab.index,
          sizing: StackFit.expand,
          children: [
            PlansResultsTab(controller: _plans!),
            if (_peopleBuilt || tab == SearchTab.people) _people(city, range) else const SizedBox.shrink(),
          ],
        );
      });

  @override
  Widget build(BuildContext context) {
    final ready = _c != null && _plans != null;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: DesignColors.brandTint,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: OutingLook.pageGradient()),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth),
            child: !ready
                ? const SizedBox.expand()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SafeArea(bottom: false, child: _header()),
                      Expanded(child: _body()),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
