import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../trip/data/trip_city_catalog.dart';
import '../feed/feed_card.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';
import 'outing_cards.dart';
import 'outing_format.dart';

/// Cover of the hub and see-all cards: the city's photo, else a bright colour (events orange).
abstract final class OutingCardCover {
  static const double radius = 24;
  static const double hubHeight = 104;
  static const double listHeight = 150;
  static const double listArt = 104;

  static const List<int> _planPairs = [2, 0, 1];

  static LinearGradient gradientOf(Outing o) {
    if (o.isEvent) return ListingPalette.sunrise.gradient;
    var h = 0;
    for (final c in o.tripId.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return BrightCard.at(_planPairs[h % _planPairs.length]).gradient;
  }

  static String? photoOf(Outing o) {
    final spot = o.spotPhotoUrl;
    if (spot != null) return spot;
    final city = (TripCityCatalog.to..warmFromDisk()).byKey(o.city.key);
    final url = city?.coverUrl?.isNotEmpty == true ? city!.coverUrl : city?.imageUrl;
    return url == null || url.isEmpty ? null : url;
  }

  static Widget fill(Outing o, String? photo) {
    final colour = DecoratedBox(decoration: BoxDecoration(gradient: gradientOf(o)));
    return ExcludeSemantics(
      child: photo == null ? colour : CachedNetworkImage(imageUrl: photo, fit: BoxFit.cover, placeholder: (_, _) => colour, errorWidget: (_, _, _) => colour),
    );
  }

  static Widget badge(Outing o) => Container(
        padding: DS.sym(h: 11, v: 3),
        decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(14)),
        child: Text(OutingStrings.wordCap(o.kind), maxLines: 1, style: Ink3D.text(11, FontWeight.w700, OutingLook.tagInk(OutingKind.plan), letterSpacing: 0)),
      );

  /// Read-only labels, not buttons.
  static Widget tags(List<String> labels) => Wrap(
        spacing: DS.gh(6),
        runSpacing: DS.gv(6),
        children: [
          for (final l in labels)
            Container(
              padding: DS.sym(h: 10, v: 3),
              decoration: BoxDecoration(color: OutingLook.tagFill(OutingKind.plan), borderRadius: DS.circular(12)),
              child: Text(l, style: FeedCardFrame.chipStyle(OutingLook.tagInk(OutingKind.plan))),
            ),
        ],
      );

  static BoxDecoration get box => BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(radius), boxShadow: ApprovedShadows.white);
}

/// Card of the Plans / Events hub: name on the cover; below it the date line, tags and a chevron.
class HubOutingCard extends StatelessWidget {
  const HubOutingCard({super.key, required this.outing});

  final Outing outing;

  /// A rough plan shows its visibility as a tag, so the line keeps only the window.
  static String lineOf(Outing o) => o.when is OutingRough && !o.isCompleted ? OutingFormat.when(o.when) : OutingFormat.cardLine(o);

  @override
  Widget build(BuildContext context) {
    final o = outing;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: OutingCardCover.box,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            fit: StackFit.passthrough,
            children: [
              Positioned.fill(child: OutingCardCover.fill(o, OutingCardCover.photoOf(o))),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: DS.s(OutingCardCover.hubHeight)),
                child: Padding(
                  padding: DS.insets(l: 14, t: 12, r: 14, b: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OutingCardCover.badge(o),
                      Padding(
                        padding: DS.insets(l: 2, t: 16),
                        child: Text(
                          o.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Ink3D.text(18, FontWeight.w700, Colors.white, letterSpacing: 0)
                              .copyWith(shadows: [Shadow(color: Colors.black.withValues(alpha: Alpha.v30), offset: const Offset(0, 2), blurRadius: 8)]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: DS.sym(h: 16, v: 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(lineOf(o), maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.title, letterSpacing: 0)),
                Gap.v(8),
                Row(
                  children: [
                    Expanded(
                      child: OutingCardCover.tags([
                        ...OutingListCard.chipsOf(o).sublist(1),
                        if (o.when is OutingRough && !o.isCompleted) OutingStrings.visibilityTag(o.visibility),
                      ]),
                    ),
                    Gap.h(8),
                    Icon(Icons.chevron_right_rounded, size: DS.s(22), color: Ink3D.hint),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Card of Trending / Upcoming Plans: cover with 3D art, then name, place and tags.
class PlanListCard extends StatelessWidget {
  const PlanListCard({super.key, required this.outing, required this.onTap});

  final Outing outing;
  final VoidCallback onTap;

  static List<String> tagsOf(Outing o) => [OutingFormat.when(o.when), OutingStrings.going(o.goingCount), ...FeedCard.tagsOf(o)];

  @override
  Widget build(BuildContext context) {
    final o = outing;
    final place = FeedCard.placeOf(o);
    final photo = OutingCardCover.photoOf(o);
    return RepaintBoundary(
      child: Semantics(
        button: true,
        label: '${OutingStrings.wordCap(o.kind)}. ${o.title}. $place. ${tagsOf(o).join('. ')}',
        excludeSemantics: true,
        child: Tap3D(
          onTap: onTap,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: OutingCardCover.box,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  fit: StackFit.passthrough,
                  children: [
                    Positioned.fill(child: OutingCardCover.fill(o, photo)),
                    if (photo == null)
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: DS.insets(b: 12),
                            child: ExcludeSemantics(child: Art3D(asset: o.isEvent ? ListingArt.ferrisWheel : ListingArt.mountain, size: OutingCardCover.listArt)),
                          ),
                        ),
                      ),
                    ConstrainedBox(
                      constraints: BoxConstraints(minHeight: DS.s(OutingCardCover.listHeight)),
                      child: Padding(
                        padding: DS.insets(l: 12, t: 12, r: 12),
                        child: Align(alignment: Alignment.topLeft, child: OutingCardCover.badge(o)),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: DS.sym(h: 16, v: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: FeedCardFrame.titleStyle),
                      Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: FeedCardFrame.lineStyle),
                      Gap.v(8),
                      OutingCardCover.tags(tagsOf(o)),
                    ],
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
