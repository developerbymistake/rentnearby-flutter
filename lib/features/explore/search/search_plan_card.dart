import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../outings/feed/feed_card.dart';
import '../../outings/list/outing_format.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_look.dart';
import '../../outings/outing_strings.dart';
import '../../outings/page/sections/outing_cover.dart';

/// Plan / event card of the search results (mock `.se-plan`): cover with the kind badge and art, name, place, then
/// when on the left and going on the right, and the limits as one plain line.
class SearchPlanCard extends StatelessWidget {
  const SearchPlanCard({super.key, required this.outing, required this.onTap});

  final Outing outing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = outing;
    final place = FeedCard.placeOf(o);
    final when = OutingFormat.when(o.when);
    final going = OutingFormat.goingLine(o);
    final tags = FeedCard.tagsOf(o);
    final kind = OutingStrings.wordCap(o.kind);
    return Semantics(
      button: true,
      label: '$kind. ${o.title}. $place. $when. $going${tags.map((t) => '. $t').join()}',
      excludeSemantics: true,
      child: Tap3D(
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(24), boxShadow: FlowLook.cardIdle()),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: DS.s(112),
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: OutingCover.gradientOf(OutingLook.tone(o.kind))),
                  child: Stack(
                    children: [
                      Positioned(
                        left: DS.s(12),
                        top: DS.s(12),
                        child: Container(
                          padding: DS.sym(h: 11, v: 4),
                          decoration: BoxDecoration(color: Ink3D.title.withValues(alpha: Alpha.v55), borderRadius: DS.circular(14)),
                          child: Text(kind, style: Ink3D.text(12, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
                        ),
                      ),
                      Positioned(
                        right: DS.s(14),
                        top: DS.s(8),
                        child: Art3D(asset: o.isEvent ? ListingArt.ferrisWheel : ListingArt.mountain, size: 96, shadowOffset: const Offset(4, 6), shadowBlur: 5, shadowAlpha: 0.28),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: DS.insets(l: 16, t: 13, r: 16, b: 15),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: FeedCardFrame.titleStyle),
                    Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
                    Gap.v(9),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: DS.gh(8),
                      runSpacing: DS.gv(2),
                      children: [
                        Text(when, style: Ink3D.text(13, FontWeight.w600, OutingLook.tagInk(o.kind), letterSpacing: 0)),
                        Text(going, style: Ink3D.text(13, FontWeight.w400, Ink3D.title, letterSpacing: 0)),
                      ],
                    ),
                    if (tags.isNotEmpty) ...[
                      Gap.v(3),
                      Text(tags.join(' · '), style: Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
