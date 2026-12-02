import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/outing_strings.dart';
import '../../trip/widgets/trip_city_tile.dart';
import '../explore_nav.dart';
import 'destinations_store.dart';
import 'explore_strings.dart';

/// E-D1 Popular Destinations: back + title, 2-column grid of the hub city tiles with "N active plans"; no chips, no search.
class ExploreDestinationsScreen extends StatefulWidget {
  const ExploreDestinationsScreen({super.key, this.store});

  /// Tests pass a store with a fake repository.
  final DestinationsStore? store;

  static const Key gridKey = ValueKey('explore_dest_grid');
  static const Key loadingKey = ValueKey('explore_dest_loading');
  static const Key errorKey = ValueKey('explore_dest_error');

  static Key tileKey(int cityKey) => ValueKey('explore_dest_$cityKey');

  /// Tile width of the grid: (width - padding - gap) / 2 (mock `.dgd`, padding 13, gap 9).
  static double tileWidth(double width) => (width - DS.s(26) - DS.gh(9)) / 2;

  @override
  State<ExploreDestinationsScreen> createState() => _ExploreDestinationsScreenState();
}

class _ExploreDestinationsScreenState extends State<ExploreDestinationsScreen> {
  late final DestinationsStore _s;

  @override
  void initState() {
    super.initState();
    _s = widget.store ?? DestinationsStore.to;
    unawaited(_s.load());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ListingPalette.sunrise.page,
      resizeToAvoidBottomInset: false,
      body: KitStatusBar(
        lightIcons: false,
        child: SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth),
              child: Column(
                children: [
                  TopBar3D(tone: ListingTone.indigo, title: ExploreStrings.destinationsTitle, onBack: () => Navigator.of(context).maybePop()),
                  Gap.v(10),
                  Expanded(
                    child: RefreshIndicator(
                      color: ListingPalette.sunrise.g2,
                      onRefresh: () => _s.load(force: true),
                      child: LayoutBuilder(builder: (context, box) => Obx(() => _body(box.maxWidth))),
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

  Widget _body(double width) {
    final items = _s.items.toList();
    final st = _s.state.value;
    final w = ExploreDestinationsScreen.tileWidth(width);
    final h = TripCityTile.hubHeightOf(context);
    final bottom = DS.s(24) + MediaQuery.paddingOf(context).bottom;
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (items.isEmpty)
          SliverToBoxAdapter(child: _state(st, w, h))
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(DS.s(13), DS.s(6), DS.s(13), 0),
            sliver: SliverGrid.builder(
              key: ExploreDestinationsScreen.gridKey,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: DS.gh(9), mainAxisSpacing: DS.gv(9), mainAxisExtent: h),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final d = items[i];
                final city = d.toTileCity();
                return RepaintBoundary(
                  child: TripCityTile(
                    key: ExploreDestinationsScreen.tileKey(d.cityKey),
                    city: city,
                    index: i,
                    width: w,
                    hub: true,
                    activePlans: d.activePlans,
                    onTap: () => ExploreNav.openCityPlans(cityKey: d.cityKey, cityName: d.name),
                  ),
                );
              },
            ),
          ),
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
                SkeletonBox(width: w, height: h, borderRadius: DS.circular(20), tone: SkeletonTone.sunrise),
                Gap.h(9),
                SkeletonBox(width: w, height: h, borderRadius: DS.circular(20), tone: SkeletonTone.sunrise),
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
            onAction: () => _s.load(force: true),
          ),
        );
      case FeedLoad.ready || FeedLoad.locationRequired:
        return const SizedBox.shrink();
    }
  }
}
