import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../list/outing_format.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';
import '../page/sections/outing_cover.dart';
import 'feed_card.dart';

/// Compact row of the Join a Plan page: photo, title, place and date, going, kind and the limit tags.
class FeedRow extends StatelessWidget {
  const FeedRow({super.key, required this.outing, required this.onTap});

  final Outing outing;
  final VoidCallback onTap;

  static const double thumb = 76;

  @override
  Widget build(BuildContext context) {
    final o = outing;
    final line = '${FeedCard.placeOf(o)} · ${OutingFormat.when(o.when)}';
    final going = OutingStrings.going(o.goingCount);
    final chips = [OutingStrings.wordCap(o.kind), ...FeedCard.tagsOf(o)];
    final ink = OutingLook.tagInk(OutingKind.plan);
    return RepaintBoundary(
      child: Semantics(
        button: true,
        label: '${OutingStrings.wordCap(o.kind)}. ${o.title}. $line. $going${FeedCard.tagsOf(o).map((t) => '. $t').join()}',
        excludeSemantics: true,
        child: Tap3D(
          onTap: onTap,
          child: Container(
            padding: DS.sym(h: 11, v: 11),
            decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(22), boxShadow: FlowLook.cardIdle()),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: DS.circular(18),
                  child: SizedBox(width: DS.s(thumb), child: OutingCover(kind: o.kind, height: DS.s(thumb), cityKey: o.city.key, photoUrl: o.spotPhotoUrl)),
                ),
                Gap.h(12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: FeedCardFrame.titleStyle),
                      Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: FeedCardFrame.lineStyle),
                      Gap.v(6),
                      Wrap(
                        spacing: DS.gh(6),
                        runSpacing: DS.gv(4),
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(going, style: FeedCardFrame.chipStyle(ink)),
                          for (final c in chips)
                            Container(
                              padding: DS.sym(h: 8, v: 2),
                              decoration: BoxDecoration(color: OutingLook.tagFill(OutingKind.plan), borderRadius: DS.circular(9)),
                              child: Text(c, style: FeedCardFrame.chipStyle(ink)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Gap.h(4),
                Icon(Icons.chevron_right_rounded, size: DS.s(22), color: Ink3D.hint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
