import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/paging_strings.dart';
import '../../../design/design.dart';
import '../../../utils/paged_list_controller.dart';
import '../../../widgets/empty_section_line.dart';
import '../../../widgets/paged_footer.dart';
import '../../outings/controllers/outing_feed_controller.dart';
import '../../outings/feed/feed_card.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_nav.dart';
import '../../outings/outing_strings.dart';
import '../../trip/widgets/hub/hub_tokens.dart';
import 'city_plans_controller.dart';
import 'search_plan_card.dart';
import 'search_strings.dart';
import 'search_widgets.dart';

/// One column of plan and event cards of a city (S7 list, S8 Plans tab): skeleton on the first load, error + Retry, keyset
/// paging 600 dp before the end, pull to refresh. An empty answer says so in a white card. Under the city's last card comes
/// "Near `<City>`".
class PlansResultsTab extends StatefulWidget {
  const PlansResultsTab({super.key, required this.controller, required this.cityName});

  final CityPlansController controller;
  final String cityName;

  static const Key loadingKey = ValueKey('plans_results_loading');
  static const Key errorKey = ValueKey('plans_results_error');
  static const Key emptyKey = ValueKey('plans_results_empty');
  static const Key moreKey = ValueKey('plans_results_more');
  static const Key moreRetryKey = ValueKey('plans_results_more_retry');
  static const Key nearHeadingKey = ValueKey('plans_results_near');
  static const Key nearLoadingKey = ValueKey('plans_results_near_loading');
  static const Key nearErrorKey = ValueKey('plans_results_near_error');
  static const Key nearEmptyKey = ValueKey('plans_results_near_empty');

  static Key cardKey(String tripId) => ValueKey('plans_result_$tripId');

  @override
  State<PlansResultsTab> createState() => _PlansResultsTabState();
}

class _PlansResultsTabState extends State<PlansResultsTab> {
  CityPlansController get _c => widget.controller;

  @override
  Widget build(BuildContext context) => Obx(() {
        final near = _c.near.value;
        return PagedScrollTrigger.custom(
          onNearEnd: () => unawaited(_c.loadMore()),
          lists: [_c.items, if (near != null) near.items],
          child: RefreshIndicator(
            color: HubTokens.accent,
            onRefresh: _c.refresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                Obx(() => _list(near: _c.near.value)),
                SliverToBoxAdapter(child: Obx(_tail)),
                if (near != null) ...[
                  SliverToBoxAdapter(child: _nearHeading()),
                  Obx(() => _nearList(near)),
                  SliverToBoxAdapter(child: PagedFooter(controller: near)),
                ],
                SliverToBoxAdapter(child: SizedBox(height: DS.s(24) + MediaQuery.paddingOf(context).bottom)),
              ],
            ),
          ),
        );
      });

  Widget _list({PagedListController<Outing>? near}) {
    final items = _c.items.toList();
    if (items.isEmpty) {
      final st = _c.state.value;
      final more = _c.hasMore;
      if (st == FeedLoad.idle || st == FeedLoad.loading) return SliverToBoxAdapter(child: _skeleton());
      // More pages to come: never the empty card. A failed one leaves only the retry row under this.
      if (more) return SliverToBoxAdapter(child: _c.moreFailed.value ? const SizedBox.shrink() : _skeleton());
      // With "Near <City>" below, the empty card is not stretched to the middle of the screen.
      if (near != null) {
        // Plans near the city, or "Near" still loading: no "No plans found" box over data (or one that flashes and vanishes).
        final ns = near.state.value;
        if (st == FeedLoad.ready && (near.items.isNotEmpty || ns == PagedState.idle || ns == PagedState.loading)) return const SliverToBoxAdapter(child: SizedBox.shrink());
        return SliverToBoxAdapter(child: Padding(padding: DS.gapInsets(l: 16, t: 12, r: 16, b: 14), child: _state(st)));
      }
      return SearchMidSliver(child: _state(st));
    }
    return _cards(items);
  }

  Widget _cards(List<Outing> items, {bool near = false}) => SliverPadding(
        padding: DS.gapInsets(l: 16, t: near ? 0 : 12, r: 16),
        sliver: SliverList.builder(
          itemCount: items.length,
          addAutomaticKeepAlives: false,
          itemBuilder: (context, i) {
            final o = items[i];
            return Padding(
              key: PlansResultsTab.cardKey(o.tripId),
              padding: DS.gapInsets(b: 14),
              child: RepaintBoundary(
                child: SearchPlanCard(
                  outing: o,
                  placeLine: near ? SearchStrings.placeNearCity(FeedCard.placeOf(o), widget.cityName) : null,
                  onTap: () => OutingNav.openPage(o.tripId),
                ),
              ),
            );
          },
        ),
      );

  Widget _nearHeading() => Padding(
        key: PlansResultsTab.nearHeadingKey,
        padding: DS.gapInsets(l: 18, t: 6, r: 18, b: 11),
        child: Semantics(header: true, child: Text(SearchStrings.nearCity(widget.cityName), style: Ink3D.text(16, FontWeight.w600, Ink3D.title, letterSpacing: 0))),
      );

  Widget _nearList(PagedListController<Outing> near) {
    final items = near.items.toList();
    final st = near.state.value;
    if (items.isNotEmpty) return _cards(items, near: true);
    return SliverToBoxAdapter(
      child: switch (st) {
        PagedState.idle || PagedState.loading => Padding(
            key: PlansResultsTab.nearLoadingKey,
            padding: DS.gapInsets(l: 16, r: 16),
            child: SkeletonBox(height: DS.s(200), borderRadius: DS.circular(24)),
          ),
        PagedState.failed || PagedState.offline => Padding(
            key: PlansResultsTab.nearErrorKey,
            padding: DS.gapInsets(l: 16, r: 16),
            child: SearchErrorCard(
              title: st == PagedState.offline ? OutingStrings.offlineAction : OutingStrings.failed,
              actionLabel: OutingStrings.retry,
              onAction: near.load,
            ),
          ),
        PagedState.ready => EmptySectionLine(SearchStrings.noPlansNear(widget.cityName), key: PlansResultsTab.nearEmptyKey),
      },
    );
  }

  Widget _tail() {
    final failed = _c.moreFailed.value;
    final empty = _c.items.isEmpty;
    if (failed) {
      return Padding(
        key: PlansResultsTab.moreRetryKey,
        padding: DS.gapInsets(t: 4),
        child: Center(child: TextLink(label: PagingStrings.loadMoreFailed, onTap: _c.retryMore)),
      );
    }
    if (empty || !_c.hasMore) return const SizedBox.shrink();
    return Padding(
      key: PlansResultsTab.moreKey,
      padding: DS.gapInsets(t: 4),
      child: Center(child: TemplatePlaceholder(height: DS.s(8), width: DS.s(60), radius: DS.radius(4))),
    );
  }

  Widget _skeleton() => Padding(
        key: PlansResultsTab.loadingKey,
        padding: DS.gapInsets(l: 16, t: 12, r: 16),
        child: Column(children: [
          for (var i = 0; i < 3; i++) ...[if (i > 0) Gap.v(14), SkeletonBox(height: DS.s(200), borderRadius: DS.circular(24))],
        ]),
      );

  Widget _state(FeedLoad st) => st == FeedLoad.ready
      ? const SearchEmptyCard(SearchStrings.noPlans, key: PlansResultsTab.emptyKey)
      : SearchErrorCard(
          key: PlansResultsTab.errorKey,
          title: st == FeedLoad.offline ? OutingStrings.offlineAction : OutingStrings.failed,
          actionLabel: OutingStrings.retry,
          onAction: _c.refresh,
        );
}
