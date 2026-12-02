import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../list/outing_format.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';
import '../page/outing_page_strings.dart';
import '../page/sections/outing_cover.dart';

/// Feed card (mock `.fcard`): cover 104 with the kind badge and the 3D art, then name, place and two chips (when,
/// going and seats). `locked` = the T1 card of another city (grey cover, lock art, "Locked").
class FeedCard extends StatelessWidget {
  const FeedCard({super.key, required this.outing, required this.onTap});

  final Outing outing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = outing;
    final place = o.isEvent ? ((o.placeName ?? '').isEmpty ? o.city.name : o.placeName!) : o.city.name;
    final when = OutingFormat.when(o.when);
    final going = OutingFormat.goingLine(o);
    return RepaintBoundary(
      child: Semantics(
        button: true,
        label: '${OutingStrings.wordCap(o.kind)}. ${o.title}. $place. $when. $going',
        excludeSemantics: true,
        child: Tap3D(
          onTap: onTap,
          child: FeedCardFrame(
            badge: OutingStrings.wordCap(o.kind),
            gradient: OutingCover.gradientOf(OutingLook.tone(o.kind)),
            art: o.isEvent ? ListingArt.ferrisWheel : ListingArt.mountain,
            title: o.title,
            line: place,
            chips: [when, going],
          ),
        ),
      ),
    );
  }
}

/// The T1 teaser of events in other cities for a free user: no data of another city is on the phone, so the card
/// only says they exist and opens Plus.
class FeedLockedCard extends StatelessWidget {
  const FeedLockedCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '${OutingPageStrings.otherCityEvents}. ${OutingPageStrings.locked}',
        excludeSemantics: true,
        child: Tap3D(
          onTap: onTap,
          child: FeedCardFrame(
            badge: OutingStrings.wordCap(OutingKind.event),
            gradient: OutingCover.skeletonGradient,
            art: ListingArt.locked,
            title: OutingPageStrings.otherCityEvents,
            line: OutingPageStrings.travelModeSub,
            chips: const [OutingStrings.tagLocked],
          ),
        ),
      );
}

class FeedCardFrame extends StatelessWidget {
  const FeedCardFrame({super.key, required this.badge, required this.gradient, required this.art, required this.title, required this.line, required this.chips});

  final String badge;
  final Gradient gradient;
  final String art;
  final String title;
  final String line;
  final List<String> chips;

  @override
  Widget build(BuildContext context) {
    final ink = OutingLook.tagInk(OutingKind.plan);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(22), boxShadow: FlowLook.cardIdle()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: DS.s(104),
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: gradient),
              child: Stack(
                children: [
                  Positioned(
                    left: DS.s(12),
                    top: DS.s(12),
                    child: Container(
                      padding: DS.sym(h: 10, v: 3),
                      decoration: BoxDecoration(color: Ink3D.title.withValues(alpha: Alpha.v55), borderRadius: DS.circular(12)),
                      child: Text(badge, style: Ink3D.text(11, FontWeight.w700, Colors.white, letterSpacing: 0)),
                    ),
                  ),
                  Positioned(
                    right: DS.s(14),
                    top: DS.s(8),
                    child: ExcludeSemantics(child: Art3D(asset: art, size: 96, shadowOffset: const Offset(4, 6), shadowBlur: 5, shadowAlpha: 0.28)),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: DS.sym(h: 16, v: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(16.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
                Gap.v(8),
                Wrap(
                  spacing: DS.gh(6),
                  runSpacing: DS.gv(6),
                  children: [
                    for (final c in chips)
                      Container(
                        padding: DS.sym(h: 10, v: 3),
                        decoration: BoxDecoration(color: OutingLook.tagFill(OutingKind.plan), borderRadius: DS.circular(12)),
                        child: Text(c, style: Ink3D.text(11, FontWeight.w600, ink, letterSpacing: 0)),
                      ),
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
