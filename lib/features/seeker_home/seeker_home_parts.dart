import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../owner_core/data/single_flight.dart';
import 'seeker_trip_card.dart';
import 'strings/seeker_home_strings.dart';

/// E-S2: three boxes (170 high, radius 22) under the pinned search pill, first open only.
class SeekerHomeSkeleton extends StatelessWidget {
  const SeekerHomeSkeleton({super.key});

  static const int boxes = 3;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: SeekerHomeStrings.loading,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Padding(
          padding: DS.gapInsets(l: 20, t: 12, r: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < boxes; i++) ...[
                if (i > 0) Gap.v(14),
                SkeletonBox(height: DS.s(170), borderRadius: DS.circular(22), tone: SkeletonTone.sunrise),
              ],
            ],
          ),
        ),
      ),
    );
  }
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
