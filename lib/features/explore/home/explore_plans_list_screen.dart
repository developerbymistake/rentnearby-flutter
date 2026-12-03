import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/feed/feed_card.dart';
import '../../outings/outing_nav.dart';
import '../../outings/outing_strings.dart';
import '../explore_route_names.dart';
import 'explore_plans_list_controller.dart';
import 'explore_strings.dart';

/// E-L0 Trending Plans / E-L1 Upcoming Plans: back + title, one column of `FeedCard` (cover 190), no chips, no filter.
/// An empty answer shows one line under the header.
class ExplorePlansListScreen extends StatefulWidget {
  const ExplorePlansListScreen({super.key, required this.mode, this.controller});

  final ExplorePlansMode mode;

  /// Tests pass a controller with a fake repository.
  final ExplorePlansListController? controller;

  static const Key loadingKey = ValueKey('explore_list_loading');
  static const Key errorKey = ValueKey('explore_list_error');

  static Key cardKey(String tripId) => ValueKey('explore_list_card_$tripId');

  static String titleOf(ExplorePlansMode mode) => mode == ExplorePlansMode.trending ? ExploreStrings.trendingTitle : ExploreStrings.upcomingTitle;

  @override
  State<ExplorePlansListScreen> createState() => _ExplorePlansListScreenState();
}

class _ExplorePlansListScreenState extends State<ExplorePlansListScreen> {
  late final ExplorePlansListController _c;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _c = widget.controller ?? ExplorePlansListController(widget.mode);
    _scroll.addListener(_onScroll);
    unawaited(_c.open());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final p = _scroll.position;
    if (p.maxScrollExtent > 0 && p.pixels >= p.maxScrollExtent - DS.s(600)) unawaited(_c.loadMore());
  }

  @override
  Widget build(BuildContext context) {
    final page = ListingPalette.sunrise.page;
    return Scaffold(
      backgroundColor: page,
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
                  TopBar3D(tone: ListingTone.indigo, title: ExplorePlansListScreen.titleOf(widget.mode), onBack: () => Navigator.of(context).maybePop()),
                  Gap.v(10),
                  Expanded(
                    child: RefreshIndicator(
                      color: ListingPalette.sunrise.g2,
                      onRefresh: _c.reload,
                      child: CustomScrollView(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          Obx(_list),
                          SliverToBoxAdapter(child: Obx(_tail)),
                          SliverToBoxAdapter(child: SizedBox(height: DS.s(24) + MediaQuery.paddingOf(context).bottom)),
                        ],
                      ),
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

  Widget _list() {
    final items = _c.items.toList();
    final st = _c.state.value;
    if (items.isEmpty) return SliverToBoxAdapter(child: _state(st));
    return SliverPadding(
      padding: DS.insets(l: 17, t: 4, r: 17),
      sliver: SliverList.builder(
        itemCount: items.length,
        addAutomaticKeepAlives: false,
        itemBuilder: (context, i) {
          final o = items[i];
          return Padding(
            padding: DS.gapInsets(b: 17),
            child: FeedCard(key: ExplorePlansListScreen.cardKey(o.tripId), outing: o, coverHeight: DS.s(190), onTap: () => OutingNav.openPage(o.tripId)),
          );
        },
      ),
    );
  }

  Widget _tail() {
    final more = _c.items.isNotEmpty && _c.state.value == FeedLoad.ready && _c.hasMore;
    if (!more) return const SizedBox.shrink();
    return Center(child: TemplatePlaceholder(height: DS.s(8), width: DS.s(60), radius: DS.radius(4)));
  }

  Widget _state(FeedLoad st) {
    switch (st) {
      case FeedLoad.loading || FeedLoad.idle:
        return Padding(
          key: ExplorePlansListScreen.loadingKey,
          padding: DS.gapInsets(l: 20, t: 12, r: 20),
          child: Column(children: [
            for (var i = 0; i < 3; i++) ...[if (i > 0) Gap.v(14), SkeletonBox(height: DS.s(170), borderRadius: DS.circular(22), tone: SkeletonTone.sunrise)],
          ]),
        );
      case FeedLoad.failed || FeedLoad.offline:
        return Padding(
          key: ExplorePlansListScreen.errorKey,
          padding: DS.gapInsets(t: 40),
          child: StateCard.error(
            title: st == FeedLoad.offline ? OutingStrings.offlineAction : OutingStrings.failed,
            actionLabel: OutingStrings.retry,
            onAction: _c.reload,
          ),
        );
      case FeedLoad.ready || FeedLoad.locationRequired:
        return EmptySectionLine(
          widget.mode == ExplorePlansMode.trending ? ExploreStrings.trendingEmpty : ExploreStrings.upcomingEmpty,
          padding: DS.gapInsets(l: 18, t: 8, r: 18),
        );
    }
  }
}
