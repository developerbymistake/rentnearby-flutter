import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../outings/feed/feed_card.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_nav.dart';
import '../explore_nav.dart';
import '../explore_route_names.dart';
import '../widgets/rail_chevron.dart';

/// E-B1 Trending / Upcoming Plans: title + round chevron (opens E-L0 / E-L1), `FeedCard` with cover 168 at 0.778 of the width.
class PlansRail extends StatelessWidget {
  const PlansRail({super.key, required this.title, required this.mode, required this.items});

  final String title;
  final ExplorePlansMode mode;
  final List<Outing> items;

  static const double widthRatio = 0.778;

  static Key railKey(ExplorePlansMode mode) => ValueKey('explore_rail_${mode.wire}');

  static Key cardKey(String tripId) => ValueKey('explore_plan_$tripId');

  static double coverHeight() => DS.s(168);

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      key: railKey(mode),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TitleRow3D(title: title, trailing: RailChevron(title: title, onTap: () => ExploreNav.openPlans(mode))),
        LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth * widthRatio;
          final cover = coverHeight();
          final gap = DS.gh(6.5);
          final side = DS.s(18);
          final pad = EdgeInsets.only(left: side, top: DS.s(2), right: math.max(0, side - gap), bottom: DS.s(8));
          var h = 0.0;
          for (final o in items) {
            h = math.max(h, FeedCard.heightOf(context, o, width: w, coverHeight: cover));
          }
          return SizedBox(
            height: h + pad.vertical,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              clipBehavior: Clip.none,
              padding: pad,
              itemExtent: w + gap,
              itemCount: items.length,
              itemBuilder: (_, i) {
                final o = items[i];
                return Align(
                  alignment: Alignment.topLeft,
                  child: FeedCard(key: cardKey(o.tripId), outing: o, width: w, coverHeight: cover, onTap: () => OutingNav.openPage(o.tripId)),
                );
              },
            ),
          );
        }),
      ],
    );
  }
}
