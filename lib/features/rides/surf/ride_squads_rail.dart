
import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../explore/home/explore_strings.dart';
import '../../happening/widgets/event_poster_tile.dart';
import '../../outings/models/outing_models.dart';
import '../../trip/widgets/hub/hub_art.dart';

/// Home "Ride Squads Near You" under Latest Events: the same poster rail, no chevron, the heading stays when empty.
class RideSquadsRail extends StatelessWidget {
  const RideSquadsRail({super.key, required this.rides});

  final List<Outing> rides;

  static const Key railKey = ValueKey('explore_ride_squads');

  @override
  Widget build(BuildContext context) => Column(
        key: railKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TitleRow3D(title: ExploreStrings.rideSquadsTitle),
          if (rides.isEmpty) const EmptySectionLine(ExploreStrings.rideSquadsEmpty) else _rail(),
        ],
      );

  Widget _rail() => LayoutBuilder(builder: (context, box) {
        final width = (box.maxWidth - DS.s(36) - DS.gh(12)) / 2;
        final height = EventPosterTile.heightOf(context, width, tagged: rides.any((r) => EventPosterTile.tagOf(r) != null));
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          clipBehavior: Clip.none,
          padding: DS.insets(l: 18, t: 2, r: 18, b: 16),
          child: Row(
            children: [
              for (var i = 0; i < rides.length; i++) ...[
                if (i > 0) SizedBox(width: DS.gh(12)),
                SizedBox(width: width, height: height, child: RidePosterTile(outing: rides[i])),
              ],
            ],
          ),
        );
      });
}

/// Ride poster: the event poster with the bike art and the meeting place (else the city).
class RidePosterTile extends StatelessWidget {
  const RidePosterTile({super.key, required this.outing});

  final Outing outing;

  static Key keyOf(String tripId) => ValueKey('ride_poster_$tripId');
  static const Key artKey = ValueKey('ride_poster_bike');

  static String placeOf(Outing o) {
    final meet = (o.meetName ?? '').trim();
    return meet.isNotEmpty ? meet : o.city.name;
  }

  @override
  Widget build(BuildContext context) => EventPosterTile(
        outing: outing,
        place: placeOf(outing),
        art: HubArt.motorcycle,
        artSize: 96,
        artTop: 34,
        clearChip: true,
        artKey: artKey,
        tapKey: keyOf(outing.tripId),
      );
}
