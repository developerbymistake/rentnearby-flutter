import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../happening/widgets/event_poster_tile.dart';
import '../../outings/models/outing_models.dart';
import 'explore_strings.dart';

class LatestEventsRail extends StatelessWidget {
  const LatestEventsRail({super.key, required this.events});

  final List<Outing> events;

  static const Key railKey = ValueKey('explore_latest_events');

  @override
  Widget build(BuildContext context) {
    return Column(
      key: railKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TitleRow3D(title: ExploreStrings.latestEventsTitle),
        if (events.isEmpty) const EmptySectionLine(ExploreStrings.latestEventsEmpty) else _cards(),
      ],
    );
  }

  Widget _cards() => LayoutBuilder(builder: (context, box) {
        final width = (box.maxWidth - DS.s(36) - DS.gh(12)) / 2;
        final height = EventPosterTile.heightOf(context, width);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          clipBehavior: Clip.none,
          padding: DS.insets(l: 18, t: 2, r: 18, b: 16),
          child: Row(
            children: [
              for (var i = 0; i < events.length; i++) ...[
                if (i > 0) SizedBox(width: DS.gh(12)),
                SizedBox(width: width, height: height, child: EventPosterTile(outing: events[i], showCity: true)),
              ],
            ],
          ),
        );
      });
}
