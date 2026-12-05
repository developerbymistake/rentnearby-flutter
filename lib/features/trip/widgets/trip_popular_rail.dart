import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../controllers/location_controller.dart';
import '../../../widgets/empty_section_line.dart';
import '../../explore/home/explore_strings.dart';
import '../data/trip_city_catalog.dart';
import '../models/trip_city_model.dart';
import '../trip_navigation.dart';
import '../trip_strings.dart';
import 'auto_scroll_rail.dart';
import 'trip_city_tile.dart';

/// One Explore destination tile of [TripPopularRail.cities].
typedef PopularRailCity = ({TripCityModel city, int? activePlans});

class TripPopularRail extends StatefulWidget {
  const TripPopularRail({super.key, this.revision = 0, this.cities, this.onTileTap, this.trailing, this.title, this.scenic = false, this.empty, this.autoScroll = false});

  /// The search page only: the tiles move by themselves in a loop (see [AutoScrollRail]).
  final bool autoScroll;

  /// Shown when there is no destination; null = the plain line under the heading.
  final Widget? empty;

  /// Home only: tall photo or drawn-mountain cards with a glass name panel.
  final bool scenic;

  /// Bumped by the host after it reloads the catalog, so the rail rebuilds without being recreated.
  final int revision;

  /// Explore: these cities with their "N active plans" instead of the catalog's popular cities (no catalog load then).
  final List<PopularRailCity>? cities;

  /// Null = the plan create flow (today's tap).
  final void Function(TripCityModel city)? onTileTap;

  /// Title trailing (the Explore chevron); with [cities] given and no trailing the title stands alone.
  final Widget? trailing;

  /// Null = "Popular Destinations".
  final String? title;

  @override
  State<TripPopularRail> createState() => _TripPopularRailState();
}

class _TripPopularRailState extends State<TripPopularRail> {
  late final TripCityCatalog _catalog;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _catalog = TripCityCatalog.to;
    if (widget.cities == null) _open();
  }

  @override
  void didUpdateWidget(TripPopularRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cities == null && (oldWidget.cities != null || oldWidget.revision != widget.revision)) _open();
  }

  void _open() {
    _catalog.warmFromDisk();
    _loading = true;
    _load();
  }

  Future<void> _load() async {
    try {
      await _catalog.load();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Object? _memoData;
  String? _memoState;
  List<TripCityModel> _memo = const [];

  // Sorted once per (state, catalog list), not on every build (FX-31).
  List<TripCityModel> _ordered(String? stateName) {
    final data = _catalog.dataKey;
    if (data != null && identical(data, _memoData) && stateName == _memoState) return _memo;
    _memoData = data;
    _memoState = stateName;
    return _memo = _sorted(stateName);
  }

  List<TripCityModel> _sorted(String? stateName) {
    final all = _catalog.popular();
    final state = stateName?.trim().toLowerCase() ?? '';
    if (state.isEmpty) return all;
    final mine = all.where((c) => c.stateName.toLowerCase() == state);
    final others = all.where((c) => c.stateName.toLowerCase() != state);
    return [...mine, ...others];
  }

  @override
  Widget build(BuildContext context) {
    final given = widget.cities;
    if (given != null) return _list([for (final c in given) c.city], [for (final c in given) c.activePlans]);
    if (!Get.isRegistered<LocationController>()) return _rail(null);
    final loc = Get.find<LocationController>();
    return Obx(() => _rail(loc.effectiveDistrict?.stateName));
  }

  Widget _rail(String? stateName) => _list(_ordered(stateName), null);

  void _tap(TripCityModel city) {
    final tap = widget.onTileTap;
    if (tap == null) {
      TripNavigation.openWhereToNext();
    } else {
      tap(city);
    }
  }

  Widget _list(List<TripCityModel> cities, List<int?>? plans) {
    final trailing = widget.trailing;
    final oldAction = trailing == null && widget.cities == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: TitleRow3D(
            title: widget.title ?? TripStrings.popularDestinations,
            action: oldAction ? 'See all' : null,
            onAction: oldAction ? TripNavigation.openWhereToNext : null,
            trailing: trailing,
          ),
        ),
        if (cities.isEmpty)
          _loading
              ? Padding(padding: DS.insets(l: 18, r: 18), child: SkeletonBox(width: double.infinity, height: DS.s(96), borderRadius: DS.circular(22), tone: SkeletonTone.sunrise))
              : widget.empty ?? const EmptySectionLine(ExploreStrings.destinationsEmpty)
        else
          LayoutBuilder(builder: (context, box) {
            final scenic = widget.scenic;
            final width = scenic ? box.maxWidth * TripCityTile.scenicWidthRatio : (box.maxWidth - DS.s(28) - DS.gh(12)) / 2;
            final pad = scenic ? DS.insets(l: 18, t: 2, r: 18, b: 16) : DS.insets(l: 14, t: 4, r: 14, b: 4);
            Widget tile(int i) => TripCityTile(
                  key: ValueKey('popular-${cities[i].cityKey}'),
                  city: cities[i],
                  index: i,
                  width: width,
                  hub: true,
                  scenic: scenic,
                  activePlans: plans?[i],
                  onTap: () => _tap(cities[i]),
                );
            return SizedBox(
              height: (scenic ? TripCityTile.scenicHeightOf(context, width) : TripCityTile.hubHeightOf(context)) + pad.vertical,
              child: widget.autoScroll
                  ? AutoScrollRail(itemCount: cities.length, itemWidth: width, gap: DS.gh(12), padding: pad, itemBuilder: (_, i) => tile(i))
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      clipBehavior: Clip.none,
                      padding: pad,
                      itemCount: cities.length,
                      separatorBuilder: (_, _) => Gap.h(12),
                      itemBuilder: (_, i) => SizedBox(width: width, child: tile(i)),
                    ),
            );
          }),
      ],
    );
  }
}
