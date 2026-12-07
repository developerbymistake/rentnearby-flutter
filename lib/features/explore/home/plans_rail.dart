import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_nav.dart';
import '../explore_nav.dart';
import '../explore_route_names.dart';
import '../widgets/rail_chevron.dart';
import 'explore_strings.dart';
import 'home_plan_cards.dart';

/// E-B1 Trending / Upcoming Plans: title + round chevron (opens E-L0 / E-L1). Trending = a rail of scene cards,
/// Upcoming = a column of tickets.
class PlansRail extends StatelessWidget {
  const PlansRail({super.key, required this.title, required this.mode, required this.items});

  final String title;
  final ExplorePlansMode mode;
  final List<Outing> items;

  static const double widthRatio = 0.778;

  static Key railKey(ExplorePlansMode mode) => ValueKey('explore_rail_${mode.wire}');

  static Key cardKey(String tripId) => ValueKey('explore_plan_$tripId');

  bool get _trending => mode == ExplorePlansMode.trending;

  @override
  Widget build(BuildContext context) {
    final plans = [for (final o in items) if (!o.isEvent) o];
    return Column(
      key: railKey(mode),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TitleRow3D(title: title, trailing: RailChevron(title: title, onTap: () => ExploreNav.openPlans(mode))),
        if (plans.isEmpty)
          EmptySectionLine(_trending ? ExploreStrings.trendingEmpty : ExploreStrings.upcomingEmpty)
        else if (_trending)
          _cards(plans)
        else
          for (final o in plans)
            Padding(
              padding: DS.insets(l: 18, r: 18, b: 11),
              child: UpcomingTicket(key: cardKey(o.tripId), outing: o, onTap: () => OutingNav.openPage(o.tripId)),
            ),
      ],
    );
  }

  Widget _cards(List<Outing> plans) => LayoutBuilder(builder: (context, box) {
        final side = DS.s(18);
        final width = plans.length == 1 ? box.maxWidth - side * 2 : box.maxWidth * widthRatio;
        final height = box.maxWidth * 232 / 378;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          clipBehavior: Clip.none,
          padding: EdgeInsets.fromLTRB(side, DS.s(2), side, DS.s(16)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < plans.length; i++) ...[
                if (i > 0) Gap.h(12),
                TrendingPlanCard(
                  key: cardKey(plans[i].tripId),
                  outing: plans[i],
                  width: width,
                  minHeight: height,
                  onTap: () => OutingNav.openPage(plans[i].tripId),
                ),
              ],
            ],
          ),
        );
      });
}
