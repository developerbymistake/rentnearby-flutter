import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/feed/feed_card.dart';
import '../../outings/outing_nav.dart';
import '../../outings/outing_strings.dart';
import '../../trip/widgets/hub/hub_tokens.dart';
import 'city_plans_controller.dart';
import 'search_strings.dart';

/// One column of plan and event cards of a city (S7 list, S8 Plans tab): skeleton on the first load, error + Retry, keyset
/// paging 600 dp before the end, pull to refresh. An empty answer says so in one line under the heading.
class PlansResultsTab extends StatefulWidget {
  const PlansResultsTab({super.key, required this.controller});

  final CityPlansController controller;

  static const Key loadingKey = ValueKey('plans_results_loading');
  static const Key errorKey = ValueKey('plans_results_error');
  static const Key emptyKey = ValueKey('plans_results_empty');
  static const Key moreKey = ValueKey('plans_results_more');

  static Key cardKey(String tripId) => ValueKey('plans_result_$tripId');

  @override
  State<PlansResultsTab> createState() => _PlansResultsTabState();
}

class _PlansResultsTabState extends State<PlansResultsTab> {
  final _scroll = ScrollController();

  CityPlansController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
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
  Widget build(BuildContext context) => RefreshIndicator(
        color: HubTokens.accent,
        onRefresh: _c.refresh,
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            Obx(_list),
            SliverToBoxAdapter(child: Obx(_tail)),
            SliverToBoxAdapter(child: SizedBox(height: DS.s(24) + MediaQuery.paddingOf(context).bottom)),
          ],
        ),
      );

  Widget _list() {
    final items = _c.items;
    if (items.isEmpty) return SliverToBoxAdapter(child: _state(_c.state.value));
    return SliverPadding(
      padding: DS.gapInsets(l: 20, t: 12, r: 20),
      sliver: SliverList.builder(
        itemCount: items.length,
        addAutomaticKeepAlives: false,
        itemBuilder: (context, i) {
          final o = items[i];
          return Padding(
            key: PlansResultsTab.cardKey(o.tripId),
            padding: DS.gapInsets(b: 14),
            child: RepaintBoundary(child: FeedCard(outing: o, onTap: () => OutingNav.openPage(o.tripId))),
          );
        },
      ),
    );
  }

  Widget _tail() {
    final more = _c.items.isNotEmpty && _c.hasMore;
    if (!more) return const SizedBox.shrink();
    return Padding(
      key: PlansResultsTab.moreKey,
      padding: DS.gapInsets(t: 4),
      child: Center(child: TemplatePlaceholder(height: DS.s(8), width: DS.s(60), radius: DS.radius(4))),
    );
  }

  Widget _state(FeedLoad st) {
    switch (st) {
      case FeedLoad.idle || FeedLoad.loading:
        return Padding(
          key: PlansResultsTab.loadingKey,
          padding: DS.gapInsets(l: 20, t: 12, r: 20),
          child: Column(children: [
            for (var i = 0; i < 3; i++) ...[if (i > 0) Gap.v(14), SkeletonBox(height: DS.s(170), borderRadius: DS.circular(22))],
          ]),
        );
      case FeedLoad.failed || FeedLoad.offline || FeedLoad.locationRequired:
        return Padding(
          key: PlansResultsTab.errorKey,
          padding: DS.gapInsets(t: 40),
          child: StateCard.error(
            title: st == FeedLoad.offline ? OutingStrings.offlineAction : OutingStrings.failed,
            actionLabel: OutingStrings.retry,
            onAction: _c.refresh,
          ),
        );
      case FeedLoad.ready:
        return EmptySectionLine(SearchStrings.noPlans, key: PlansResultsTab.emptyKey, padding: DS.gapInsets(l: 20, t: 16, r: 20));
    }
  }
}
