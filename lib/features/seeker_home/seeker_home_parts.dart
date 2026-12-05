import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../explore/home/plans_rail.dart';
import '../explore/home/recommended_rail.dart';
import '../owner_core/data/single_flight.dart';
import '../people/widgets/person_portrait_card.dart';
import '../trip/widgets/trip_city_tile.dart';
import 'seeker_trip_card.dart';
import 'strings/seeker_home_strings.dart';

/// E-S2: the shape of the Explore rails (people, destinations, trending plans), first open without a saved copy only.
class SeekerHomeSkeleton extends StatelessWidget {
  const SeekerHomeSkeleton({super.key});

  static const Key peopleKey = ValueKey('home_skeleton_people');
  static const Key destinationsKey = ValueKey('home_skeleton_destinations');
  static const Key plansKey = ValueKey('home_skeleton_plans');

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: SeekerHomeStrings.loading,
      liveRegion: true,
      child: ExcludeSemantics(
        child: LayoutBuilder(builder: (context, box) {
          final person = box.maxWidth * RecommendedRail.widthRatio;
          final city = box.maxWidth * TripCityTile.scenicWidthRatio;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _section(peopleKey, 3, person, PersonPortraitCard.heightOf(context, person), 13, 22),
              _section(destinationsKey, 3, city, TripCityTile.scenicHeightOf(context, city), 12, 26),
              _section(plansKey, 2, box.maxWidth * PlansRail.widthRatio, box.maxWidth * 232 / 378, 12, 28),
            ],
          );
        }),
      ),
    );
  }

  static Widget _section(Key key, int count, double width, double height, double gap, double radius) => Column(
        key: key,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(DS.s(18), DS.gv(28), DS.s(18), DS.gv(10)),
            child: SkeletonBox(width: DS.s(180), height: DS.s(18)),
          ),
          SizedBox(
            height: height,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              padding: DS.insets(l: 18),
              itemCount: count,
              separatorBuilder: (_, _) => SizedBox(width: DS.gh(gap)),
              itemBuilder: (_, _) => SkeletonBox(width: width, height: height, borderRadius: DS.circular(radius)),
            ),
          ),
        ],
      );
}

class SeekerRailsErrorCard extends StatelessWidget {
  const SeekerRailsErrorCard({super.key, required this.onRetry});

  static const double retryHeight = 44;
  static const double retryFont = 14;

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: DS.insets(l: 18, t: 20, r: 18),
      child: Semantics(
        container: true,
        label: '${SeekerHomeStrings.railsErrorTitle}. ${SeekerHomeStrings.railsErrorBody}',
        child: DecoratedBox(
          decoration: BoxDecoration(color: DesignColors.onPrimary, borderRadius: DS.br(SeekerTripCardView.radius), boxShadow: DS.shadows(Ink3D.softShadow)),
          child: Padding(
            padding: DS.insets(l: 22, t: 24, r: 22, b: 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: ExcludeSemantics(child: Art3D(asset: ListingArt.warning, size: 84, shadowBlur: 5, shadowOffset: Offset(4, 6), shadowAlpha: 0.22))),
                Gap.v(6),
                ExcludeSemantics(
                  child: Text(SeekerHomeStrings.railsErrorTitle, textAlign: TextAlign.center, style: Ink3D.text(19, FontWeight.w700, Ink3D.title)),
                ),
                Gap.v(4),
                ExcludeSemantics(
                  child: Text(SeekerHomeStrings.railsErrorBody, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w400, Ink3D.copy)),
                ),
                Gap.v(14),
                Center(
                  child: SingleFlightButton(
                    onPressed: onRetry,
                    builder: (context, tap, busy) => GradientPillButton(
                      tone: ListingTone.cB,
                      label: SeekerHomeStrings.retry,
                      onTap: tap,
                      loading: busy,
                      expand: false,
                      height: retryHeight,
                      fontSize: retryFont,
                      semanticsLabel: SeekerHomeStrings.retry,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
