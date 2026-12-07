import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../utils/input_formatters.dart';
import '../../../widgets/centered_empty_line.dart';
import '../../../widgets/paged_footer.dart';
import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/outing_strings.dart';
import '../../trip/data/trip_city_catalog.dart';
import '../../trip/models/trip_city_model.dart';
import '../../trip/widgets/hub/hub_tokens.dart';
import '../../trip/widgets/trip_city_tile.dart';
import '../../trip/widgets/trip_popular_rail.dart';
import '../explore_nav.dart';
import 'destinations_store.dart';
import 'explore_strings.dart';

/// E-D1 Popular Destinations: search and a 2-column grid of the Home destination cards; with an empty answer, the catalog's
/// popular cities. The grid pages while it scrolls; the search looks in the whole catalog.
class ExploreDestinationsScreen extends StatefulWidget {
  const ExploreDestinationsScreen({super.key, this.store});

  /// Tests pass a store with a fake repository.
  final DestinationsStore? store;

  static const Key gridKey = ValueKey('explore_dest_grid');
  static const Key loadingKey = ValueKey('explore_dest_loading');
  static const Key errorKey = ValueKey('explore_dest_error');
  static const Key searchKey = ValueKey('explore_dest_search');

  static Key tileKey(int cityKey) => ValueKey('explore_dest_$cityKey');

  /// Tile width of the grid: (width - padding - gap) / 2 (mock `.dgd`, padding 13, gap 9).
  static double tileWidth(double width) => (width - DS.s(26) - DS.gh(9)) / 2;

  @override
  State<ExploreDestinationsScreen> createState() => _ExploreDestinationsScreenState();
}

class _ExploreDestinationsScreenState extends State<ExploreDestinationsScreen> {
  late final DestinationsStore _s;
  List<TripCityModel> _popular = const [];
  bool _popularLoading = true;
  final _search = TextEditingController();
  String _q = '';

  @override
  void initState() {
    super.initState();
    _s = widget.store ?? DestinationsStore.to;
    unawaited(_load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // Any city of the catalog can be found, not only the listed ones.
  Future<void> _onSearch(String value) async {
    setState(() => _q = value.trim());
    final catalog = TripCityCatalog.to;
    if (_q.isEmpty || catalog.hasData) return;
    try {
      catalog.warmFromDisk();
      await catalog.load();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _load({bool force = false}) async {
    await _s.load(force: force);
    if (!mounted || _s.items.isNotEmpty || _s.state.value != FeedLoad.ready) return;
    final catalog = TripCityCatalog.to;
    try {
      catalog.warmFromDisk();
      await catalog.load();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _popular = catalog.popular();
      _popularLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DesignColors.brandTint,
      resizeToAvoidBottomInset: false,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: HubTokens.pageGradient),
        child: KitStatusBar(
        lightIcons: false,
        child: SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth),
              child: Column(
                children: [
                  PageHeader3D(tone: ListingTone.indigo, title: ExploreStrings.destinationsTitle, inlineTitle: true, onBack: () => Navigator.of(context).maybePop()),
                  Gap.v(10),
                  SheetSearchField(
                    key: ExploreDestinationsScreen.searchKey,
                    tone: ListingTone.indigo,
                    controller: _search,
                    hint: OutingStrings.searchCity,
                    leadingArt: ListingArt.search,
                    margin: EdgeInsets.fromLTRB(DS.s(13), 0, DS.s(13), DS.gv(8)),
                    inputFormatters: noEmojiInputFormatters,
                    onChanged: _onSearch,
                  ),
                  Expanded(
                    child: PagedScrollTrigger.custom(
                      onNearEnd: () {
                        if (_q.isEmpty) unawaited(_s.loadMore());
                      },
                      lists: [_s.items],
                      child: RefreshIndicator(
                        color: HubTokens.accent,
                        onRefresh: () => _load(force: true),
                        child: LayoutBuilder(builder: (context, box) => Obx(() => _body(box.maxWidth))),
                      ),
                    ),
                  ),
                  const KeyboardDock(safeArea: false, child: SizedBox.shrink()),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _body(double width) {
    final active = _s.items.toList();
    final st = _s.state.value;
    final listed = {for (final d in active) d.cityKey: d};
    PopularRailCity found(TripCityModel c) {
      final d = listed[c.cityKey];
      if (d == null) return (city: c, activePlans: null);
      return d.activePlans > 0 ? (city: c, activePlans: d.activePlans) : DestinationsStore.tileOf(d);
    }

    final items = <PopularRailCity>[
      if (_q.isNotEmpty)
        for (final c in TripCityCatalog.to.search(_q).take(TripCityCatalog.searchCap)) found(c)
      else ...[
        for (final d in active) DestinationsStore.tileOf(d),
        if (active.isEmpty && st == FeedLoad.ready)
          for (final c in _popular) (city: c, activePlans: null),
      ],
    ];
    final w = ExploreDestinationsScreen.tileWidth(width);
    final h = TripCityTile.scenicHeightOf(context, w);
    final bottom = DS.s(24) + MediaQuery.paddingOf(context).bottom;
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (items.isEmpty && _q.isNotEmpty)
          const SliverToBoxAdapter(child: CenteredEmptyLine(OutingStrings.noCityTitle))
        else if (items.isEmpty)
          SliverToBoxAdapter(child: _state(st == FeedLoad.ready && _popularLoading ? FeedLoad.loading : st, w, h))
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(DS.s(13), DS.s(6), DS.s(13), 0),
            sliver: SliverGrid.builder(
              key: ExploreDestinationsScreen.gridKey,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: DS.gh(9), mainAxisSpacing: DS.gv(9), mainAxisExtent: h),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final (:city, :activePlans) = items[i];
                return RepaintBoundary(
                  child: TripCityTile(
                    key: ExploreDestinationsScreen.tileKey(city.cityKey),
                    city: city,
                    index: i,
                    width: w,
                    hub: true,
                    scenic: true,
                    activePlans: activePlans,
                    onTap: () => ExploreNav.openCityPlans(cityKey: city.cityKey, cityName: city.name),
                  ),
                );
              },
            ),
          ),
        if (_q.isEmpty) SliverToBoxAdapter(child: PagedFooter(controller: _s.pages)),
        SliverToBoxAdapter(child: SizedBox(height: bottom)),
      ],
    );
  }

  Widget _state(FeedLoad st, double w, double h) {
    switch (st) {
      case FeedLoad.loading || FeedLoad.idle:
        return Padding(
          key: ExploreDestinationsScreen.loadingKey,
          padding: EdgeInsets.fromLTRB(DS.s(13), DS.s(6), DS.s(13), 0),
          child: Column(children: [
            for (var r = 0; r < 2; r++) ...[
              if (r > 0) Gap.v(9),
              Row(children: [
                SkeletonBox(width: w, height: h, borderRadius: DS.circular(26)),
                Gap.h(9),
                SkeletonBox(width: w, height: h, borderRadius: DS.circular(26)),
              ]),
            ],
          ]),
        );
      case FeedLoad.failed || FeedLoad.offline:
        return Padding(
          key: ExploreDestinationsScreen.errorKey,
          padding: DS.gapInsets(t: 40),
          child: StateCard.error(
            title: st == FeedLoad.offline ? OutingStrings.offlineAction : OutingStrings.failed,
            actionLabel: OutingStrings.retry,
            onAction: () => _load(force: true),
          ),
        );
      case FeedLoad.ready || FeedLoad.locationRequired:
        return const CenteredEmptyLine(ExploreStrings.destinationsEmpty);
    }
  }
}
